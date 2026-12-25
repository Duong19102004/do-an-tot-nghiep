#include "modbus_config.h"
#include "formula_engine.h"
#include "common.h"
#include "config_loader.h"
#include "linkage_engine.h"
#include <ArduinoJson.h>

// ============================================================================
// BIẾN TOÀN CỤC
// ============================================================================
QueueHandle_t     modbusWriteQueue   = nullptr;
static QueueHandle_t modbusRawQueue  = nullptr;
QueueHandle_t     mqttFeedbackQueue  = nullptr;
AppConfig*        g_appCfg           = nullptr;
SemaphoreHandle_t g_cfg_mutex        = nullptr;
volatile bool     g_reload_flag      = false;
extern volatile bool g_wifi_scanning;
extern volatile bool g_mqtt_trigger_publish;
extern volatile bool g_mqtt_trigger_config_publish;
bool g_slave_connected[MAX_PORTS][MAX_SLAVES_PER_PORT]                 = {false};
volatile bool g_slave_sync_pending[MAX_PORTS][MAX_SLAVES_PER_PORT]     = {false};
volatile bool g_slave_sync_due[MAX_PORTS][MAX_SLAVES_PER_PORT]         = {false};
static uint32_t g_slave_last_fail_time[MAX_PORTS][MAX_SLAVES_PER_PORT] = {0};
static uint8_t  g_slave_consecutive_errors[MAX_PORTS][MAX_SLAVES_PER_PORT] = {0};
static uint32_t g_read_count [MAX_PORTS][MAX_SLAVES_PER_PORT] = {0};
static uint32_t g_error_count[MAX_PORTS][MAX_SLAVES_PER_PORT] = {0};

// ============================================================================
// CRC16 MODBUS
// ============================================================================
static uint16_t crc16_modbus(const uint8_t* buf, uint16_t len) {
    uint16_t crc = 0xFFFF;
    for (uint16_t i = 0; i < len; i++) {
        crc ^= buf[i];
        for (uint8_t j = 0; j < 8; j++) {
            if (crc & 0x0001) { crc >>= 1; crc ^= 0xA001; }
            else                 crc >>= 1;
        }
    }
    return crc;
}

// ============================================================================
// GỬI / NHẬN RAW MODBUS RTU QUA SERIAL2
// Không dùng silence detection — chờ đủ bytes hoặc timeout tuyệt đối
// ============================================================================
static int rtu_send_receive(const uint8_t* req, uint8_t req_len,
                             uint8_t* resp, uint8_t resp_max,
                             uint32_t timeout_ms) {
    // Flush buffer TRƯỚC khi gửi
    while (Serial2.available()) Serial2.read();
    vTaskDelay(pdMS_TO_TICKS(10)); // nhỏ thôi

    Serial.print("[TX --> SLAVE] ");
    for (int i = 0; i < req_len; i++) Serial.printf("%02X ", req[i]);
    Serial.println();

    Serial2.write(req, req_len);
    // Serial2.flush(); // bỏ flush — có thể block

    // Chờ LoRa deliver request + slave xử lý + response bay về
    vTaskDelay(pdMS_TO_TICKS(500));

    Serial.printf("[RTU] After delay, available=%d\n", Serial2.available());

    // Chờ byte đầu tiên với timeout tuyệt đối
    uint32_t t0 = millis();
    while (!Serial2.available()) {
        if (millis() - t0 > timeout_ms) {
            return -1; // Timeout
        }
        vTaskDelay(pdMS_TO_TICKS(1));
    }

    // Đọc bytes — tiếp tục đọc cho đến khi không còn byte mới trong 200ms
    uint8_t  n   = 0;
    uint32_t t1  = millis();
    while (millis() - t1 < 200 && n < resp_max) {
        if (Serial2.available()) {
            resp[n++] = Serial2.read();
            t1 = millis();
        }
        vTaskDelay(pdMS_TO_TICKS(1));
    }

    Serial.printf("[RTU] Recv %d bytes:", n);
    for (int i = 0; i < n; i++) Serial.printf(" %02X", resp[i]);
    Serial.println();

    if (n < 4) return -1;

    // Kiểm tra CRC
    uint16_t crc_calc = crc16_modbus(resp, n - 2);
    uint16_t crc_recv = (uint16_t)resp[n-2] | ((uint16_t)resp[n-1] << 8);
    if (crc_calc != crc_recv) {
        Serial.printf("[RTU] CRC err: calc=%04X recv=%04X\n", crc_calc, crc_recv);
        return -1;
    }

    if (resp[1] & 0x80) {
        Serial.printf("[RTU] Slave exception: %02X\n", resp[2]);
        return -1;
    }

    return n;
}

// ============================================================================
// HÀM TIỆN ÍCH BYTE ORDER
// ============================================================================
static inline uint16_t swap_bytes(uint16_t v) { return (v << 8) | (v >> 8); }

static float regs_to_float(uint16_t r0, uint16_t r1, NodeDataType t) {
    union { float f; uint16_t w[2]; } c;
    switch (t) {
        case NTYPE_FLOAT_ABCD: c.w[1]=r0; c.w[0]=r1; break;
        case NTYPE_FLOAT_CDAB: c.w[1]=r1; c.w[0]=r0; break;
        case NTYPE_FLOAT_BADC: c.w[1]=swap_bytes(r0); c.w[0]=swap_bytes(r1); break;
        case NTYPE_FLOAT_DCBA: c.w[1]=swap_bytes(r1); c.w[0]=swap_bytes(r0); break;
        default:               c.w[1]=r0; c.w[0]=r1; break;
    }
    return c.f;
}

static int32_t regs_to_int32(uint16_t r0, uint16_t r1, NodeDataType t) {
    union { int32_t i; uint16_t w[2]; } c;
    switch (t) {
        case NTYPE_LONG_ABCD: c.w[1]=r0; c.w[0]=r1; break;
        case NTYPE_LONG_CDAB: c.w[1]=r1; c.w[0]=r0; break;
        case NTYPE_LONG_BADC: c.w[1]=swap_bytes(r0); c.w[0]=swap_bytes(r1); break;
        case NTYPE_LONG_DCBA: c.w[1]=swap_bytes(r1); c.w[0]=swap_bytes(r0); break;
        default:              c.w[1]=r0; c.w[0]=r1; break;
    }
    return c.i;
}

static void float_to_regs(float val, NodeDataType t, uint16_t out[2]) {
    union { float f; uint16_t w[2]; } c; c.f=val;
    switch (t) {
        case NTYPE_FLOAT_ABCD: out[0]=c.w[1]; out[1]=c.w[0]; break;
        case NTYPE_FLOAT_CDAB: out[0]=c.w[0]; out[1]=c.w[1]; break;
        case NTYPE_FLOAT_BADC: out[0]=swap_bytes(c.w[1]); out[1]=swap_bytes(c.w[0]); break;
        case NTYPE_FLOAT_DCBA: out[0]=swap_bytes(c.w[0]); out[1]=swap_bytes(c.w[1]); break;
        default:               out[0]=c.w[1]; out[1]=c.w[0]; break;
    }
}

static void int32_to_regs(int32_t val, NodeDataType t, uint16_t out[2]) {
    union { int32_t i; uint16_t w[2]; } c; c.i=val;
    switch (t) {
        case NTYPE_LONG_ABCD: out[0]=c.w[1]; out[1]=c.w[0]; break;
        case NTYPE_LONG_CDAB: out[0]=c.w[0]; out[1]=c.w[1]; break;
        case NTYPE_LONG_BADC: out[0]=swap_bytes(c.w[1]); out[1]=swap_bytes(c.w[0]); break;
        case NTYPE_LONG_DCBA: out[0]=swap_bytes(c.w[0]); out[1]=swap_bytes(c.w[1]); break;
        default:              out[0]=c.w[1]; out[1]=c.w[0]; break;
    }
}

// ============================================================================
// BUILD REQUEST FRAME
// ============================================================================
static uint8_t build_read_request(uint8_t slave_id, uint8_t fc,
                                   uint16_t start_addr, uint16_t count,
                                   uint8_t* buf) {
    buf[0] = slave_id;
    buf[1] = fc;
    buf[2] = (start_addr >> 8) & 0xFF;
    buf[3] = start_addr & 0xFF;
    buf[4] = (count >> 8) & 0xFF;
    buf[5] = count & 0xFF;
    uint16_t crc = crc16_modbus(buf, 6);
    buf[6] = crc & 0xFF;
    buf[7] = (crc >> 8) & 0xFF;
    return 8;
}

// ============================================================================
// PARSE RESPONSE & ÁP DỤNG GIÁ TRỊ
// ============================================================================
static bool parse_block_response(SlaveCfg& slave, const BlockCfg& block,
                                  uint8_t port_idx, uint8_t slave_idx,
                                  const uint8_t* resp, int resp_len) {
    bool is_coil_fc = (block.fc == 1 || block.fc == 2);

    g_slave_consecutive_errors[port_idx][slave_idx] = 0;
    g_slave_last_fail_time[port_idx][slave_idx] = 0;
    g_read_count[port_idx][slave_idx]++;

    for (uint8_t ni = 0; ni < block.node_count; ni++) {
        NodeCfg& node = slave.nodes[block.node_idx[ni]];
        uint16_t offset = node.reg_addr - block.start_addr;
        float raw_val = 0.0f;

        if (is_coil_fc) {
            uint8_t byte_val = resp[3 + (offset / 8)];
            raw_val = (float)((byte_val >> (offset % 8)) & 0x01);
            node.value = (strlen(node.form)>0) ? formula_apply(node.form, raw_val) : raw_val;
            node.is_long = false; node.valid = true;
        } else {
            uint16_t bi = 3 + offset * 2;
            switch (node.type) {
                case NTYPE_BIT: {
                    uint16_t reg = ((uint16_t)resp[bi]<<8)|resp[bi+1];
                    raw_val = (float)((reg >> node.bit_pos) & 0x01);
                    node.value = (strlen(node.form)>0) ? formula_apply(node.form,raw_val):raw_val;
                    node.is_long=false; node.valid=true; break;
                }
                case NTYPE_SIGNED: {
                    uint16_t reg = ((uint16_t)resp[bi]<<8)|resp[bi+1];
                    raw_val = (float)(int16_t)reg;
                    node.value = (strlen(node.form)>0) ? formula_apply(node.form,raw_val):raw_val;
                    node.is_long=false; node.valid=true; break;
                }
                case NTYPE_UNSIGNED: {
                    uint16_t reg = ((uint16_t)resp[bi]<<8)|resp[bi+1];
                    raw_val = (float)reg;
                    node.value = (strlen(node.form)>0) ? formula_apply(node.form,raw_val):raw_val;
                    node.is_long=false; node.valid=true; break;
                }
                case NTYPE_FLOAT_ABCD: case NTYPE_FLOAT_BADC:
                case NTYPE_FLOAT_CDAB: case NTYPE_FLOAT_DCBA: {
                    if (offset+1 < block.reg_count) {
                        uint16_t r0=((uint16_t)resp[bi]<<8)|resp[bi+1];
                        uint16_t r1=((uint16_t)resp[bi+2]<<8)|resp[bi+3];
                        raw_val = regs_to_float(r0,r1,node.type);
                        node.value = (strlen(node.form)>0) ? formula_apply(node.form,raw_val):raw_val;
                        node.is_long=false; node.valid=true;
                    }
                    break;
                }
                case NTYPE_LONG_ABCD: case NTYPE_LONG_BADC:
                case NTYPE_LONG_CDAB: case NTYPE_LONG_DCBA: {
                    if (offset+1 < block.reg_count) {
                        uint16_t r0=((uint16_t)resp[bi]<<8)|resp[bi+1];
                        uint16_t r1=((uint16_t)resp[bi+2]<<8)|resp[bi+3];
                        node.value_int32 = regs_to_int32(r0,r1,node.type);
                        node.is_long=true;
                        raw_val = (float)node.value_int32;
                        node.value = (strlen(node.form)>0) ? formula_apply(node.form,raw_val):raw_val;
                        node.valid=true;
                    }
                    break;
                }
                case NTYPE_TEXT: {
                    int tl=0;
                    for (int i=0; i<node.reg_size && tl<63; i++) {
                        uint16_t reg=((uint16_t)resp[bi+i*2]<<8)|resp[bi+i*2+1];
                        char h=(reg>>8)&0xFF, l=reg&0xFF;
                        if (h>=32&&h<127) node.text[tl++]=h;
                        if (l>=32&&l<127) node.text[tl++]=l;
                    }
                    node.text[tl]='\0';
                    node.is_long=false; node.valid=true; break;
                }
                default: break;
            }
        }

        if (node.valid) {
            bool isBit = (node.type==NTYPE_BIT || node.fc==1 || node.fc==2);
            if (isBit) { node.last_pub_value=node.value; }
            else {
                if (isnan(node.last_pub_value)) node.last_pub_value=node.value;
                else if (node.deadband<=0.0f) node.last_pub_value=node.value;
                else if (fabsf(node.value-node.last_pub_value)>=node.deadband)
                    node.last_pub_value=node.value;
            }
        }
    }
    return true;
}

// ============================================================================
// GHI 1 NODE
// ============================================================================
static bool write_node_rtu(uint8_t slave_id, uint16_t timeout_ms,
                            const NodeCfg& node, float value) {
    float raw = (strlen(node.in_form)>0) ? formula_apply_inverse(node.in_form,value):value;
    if (node.fc==2||node.fc==4) return false;

    uint8_t req[16], resp[16];
    uint8_t req_len=0;

    if (node.type==NTYPE_BIT) {
        uint16_t cv=(raw!=0)?0xFF00:0x0000;
        req[0]=slave_id; req[1]=WRITE_SINGLE_COIL;
        req[2]=(node.reg_addr>>8)&0xFF; req[3]=node.reg_addr&0xFF;
        req[4]=(cv>>8)&0xFF; req[5]=cv&0xFF; req_len=6;
    } else if (node.type==NTYPE_SIGNED||node.type==NTYPE_UNSIGNED) {
        uint16_t rv=(uint16_t)(int32_t)raw;
        req[0]=slave_id; req[1]=WRITE_HOLD_REGISTER;
        req[2]=(node.reg_addr>>8)&0xFF; req[3]=node.reg_addr&0xFF;
        req[4]=(rv>>8)&0xFF; req[5]=rv&0xFF; req_len=6;
    } else if (node.type>=NTYPE_FLOAT_ABCD&&node.type<=NTYPE_FLOAT_DCBA) {
        uint16_t regs[2]; float_to_regs(raw,node.type,regs);
        req[0]=slave_id; req[1]=WRITE_MULT_REGISTERS;
        req[2]=(node.reg_addr>>8)&0xFF; req[3]=node.reg_addr&0xFF;
        req[4]=0; req[5]=2; req[6]=4;
        req[7]=(regs[0]>>8)&0xFF; req[8]=regs[0]&0xFF;
        req[9]=(regs[1]>>8)&0xFF; req[10]=regs[1]&0xFF; req_len=11;
    } else if (node.type>=NTYPE_LONG_ABCD&&node.type<=NTYPE_LONG_DCBA) {
        uint16_t regs[2]; int32_to_regs((int32_t)raw,node.type,regs);
        req[0]=slave_id; req[1]=WRITE_MULT_REGISTERS;
        req[2]=(node.reg_addr>>8)&0xFF; req[3]=node.reg_addr&0xFF;
        req[4]=0; req[5]=2; req[6]=4;
        req[7]=(regs[0]>>8)&0xFF; req[8]=regs[0]&0xFF;
        req[9]=(regs[1]>>8)&0xFF; req[10]=regs[1]&0xFF; req_len=11;
    } else return false;

    uint16_t crc=crc16_modbus(req,req_len);
    req[req_len++]=crc&0xFF; req[req_len++]=(crc>>8)&0xFF;

    int r=rtu_send_receive(req,req_len,resp,sizeof(resp),timeout_ms);
    if (r>0) { Serial.println("[RTU] ✅ Write OK"); return true; }
    Serial.println("[RTU] ❌ Write failed"); return false;
}

// ============================================================================
// XỬ LÝ LỆNH GHI TỪ MQTT
// ============================================================================
static void process_raw_write(char* json_str) {
    if (!json_str) return;
    char safe[512]; strncpy(safe,json_str,511); safe[511]='\0'; free(json_str);
    StaticJsonDocument<512> doc;
    if (deserializeJson(doc,safe)) return;
    const char* type=doc["type"];
    if (!type||strcmp(type,"WriteModbus")!=0) return;
    const char* target_slave = doc["slave"] | "";

    for (JsonPair kv : doc.as<JsonObject>()) {
        const char* key=kv.key().c_str();
        if (strcmp(key,"type")==0 || strcmp(key,"slave")==0) continue;
        if (!kv.value().is<float>()&&!kv.value().is<int>()) continue;
        float value=kv.value().as<float>();
        if (!g_appCfg) continue;
        bool found=false;
        for (int pi=0; pi<g_appCfg->port_count&&!found; pi++) {
            for (int si=0; si<g_appCfg->ports[pi].slave_count&&!found; si++) {
                SlaveCfg& slave=g_appCfg->ports[pi].slaves[si];
                if (!slave.enable) continue;
                if (target_slave[0]!='\0' && strcmp(slave.name,target_slave)!=0) continue;
                for (int ni=0; ni<slave.node_count; ni++) {
                    NodeCfg& node=slave.nodes[ni];
                    if (strcmp(node.name,key)!=0) continue;
                    found=true;
                    if (!node.rw||node.fc==2||node.fc==4) {
                        char fb[128];
                        if (target_slave[0]!='\0')
                            snprintf(fb,sizeof(fb),"{\"slave\":\"%s\",\"node\":\"%s\",\"status\":\"fail\",\"reason\":\"read-only\"}",slave.name,key);
                        else
                            snprintf(fb,sizeof(fb),"{\"node\":\"%s\",\"status\":\"fail\",\"reason\":\"read-only\"}",key);
                        if (mqttFeedbackQueue) xQueueSend(mqttFeedbackQueue,fb,0); break;
                    }
                    WriteCmd cmd={(uint8_t)pi,(uint8_t)si,(uint8_t)ni,value,true};
                    if (modbusWriteQueue) xQueueSend(modbusWriteQueue,&cmd,0);
                    break;
                }
            }
        }
        if (!found) {
            char fb[128];
            if (target_slave[0]!='\0')
                snprintf(fb,sizeof(fb),"{\"slave\":\"%s\",\"node\":\"%s\",\"status\":\"fail\",\"reason\":\"not-found\"}",target_slave,key);
            else
                snprintf(fb,sizeof(fb),"{\"node\":\"%s\",\"status\":\"fail\",\"reason\":\"not-found\"}",key);
            if (mqttFeedbackQueue) xQueueSend(mqttFeedbackQueue,fb,0);
        }
    }
}

void prepare_data_write_modbus(byte* payload, unsigned int length) {
    if (!payload||length==0||length>500) return;
    if (!modbusRawQueue) { modbusRawQueue=xQueueCreate(5,512); if (!modbusRawQueue) return; }
    char* js=(char*)malloc(length+1); if (!js) return;
    memcpy(js,payload,length); js[length]='\0';
    if (xQueueSend(modbusRawQueue,&js,0)!=pdPASS) free(js);
}

// ============================================================================
// RELOAD CONFIG
// ============================================================================
static void do_reload_config() {
    if (g_appCfg) {
        for (int pi=0; pi<g_appCfg->port_count; pi++)
            for (int si=0; si<g_appCfg->ports[pi].slave_count; si++)
                for (int ni=0; ni<g_appCfg->ports[pi].slaves[si].node_count; ni++)
                    g_appCfg->ports[pi].slaves[si].nodes[ni].valid=false;
    }
    memset(g_slave_connected,0,sizeof(g_slave_connected));
    memset((void*)g_slave_sync_pending,0,sizeof(g_slave_sync_pending));
    memset((void*)g_slave_sync_due,0,sizeof(g_slave_sync_due));
    memset(g_slave_last_fail_time,0,sizeof(g_slave_last_fail_time));
    memset(g_slave_consecutive_errors,0,sizeof(g_slave_consecutive_errors));
    if (!g_appCfg) return;
    memset(g_appCfg,0,sizeof(AppConfig));
    if (config_load(*g_appCfg)) {
        config_build_blocks(*g_appCfg); config_print(*g_appCfg);
        g_mqtt_trigger_publish=true;
        g_linkage_reload_flag=true;
    }
}

// ============================================================================
// XỬ LÝ NGAY CÁC LỆNH GHI ĐANG CHỜ (ƯU TIÊN ĐIỀU KHIỂN GIỮA CÁC BLOCK POLL)
// ============================================================================
static void process_pending_writes() {
    char* rj=nullptr;
    while (modbusRawQueue&&xQueueReceive(modbusRawQueue,&rj,0)==pdPASS) {
        xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
        process_raw_write(rj);
        xSemaphoreGive(g_cfg_mutex);
    }

    WriteCmd cmd;
    while (modbusWriteQueue&&xQueueReceive(modbusWriteQueue,&cmd,0)==pdPASS) {
        uint8_t sid=1; uint16_t to=RTU_TIMEOUT_MS; NodeCfg tn; char sname[32]=""; bool found=false;
        xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
        if (g_appCfg&&cmd.port_idx<g_appCfg->port_count&&
            cmd.slave_idx<g_appCfg->ports[cmd.port_idx].slave_count&&
            cmd.node_idx<g_appCfg->ports[cmd.port_idx].slaves[cmd.slave_idx].node_count) {
            SlaveCfg& s=g_appCfg->ports[cmd.port_idx].slaves[cmd.slave_idx];
            tn=s.nodes[cmd.node_idx]; sid=s.slave_id;
            strlcpy(sname,s.name,sizeof(sname));
            to=s.response_timeout>0?s.response_timeout:RTU_TIMEOUT_MS; found=true;
        }
        xSemaphoreGive(g_cfg_mutex);

        if (found&&tn.rw) {
            bool ok=write_node_rtu(sid,to,tn,cmd.value);
            xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
            if (ok&&g_appCfg&&cmd.port_idx<g_appCfg->port_count) {
                NodeCfg& n=g_appCfg->ports[cmd.port_idx].slaves[cmd.slave_idx].nodes[cmd.node_idx];
                n.value=cmd.value; if(n.is_long) n.value_int32=(int32_t)cmd.value;
                n.last_pub_value=cmd.value; n.valid=true;
                g_mqtt_trigger_publish=true;
            }
            xSemaphoreGive(g_cfg_mutex);
            if (ok && cmd.sync_to_linkage) {
                linkage_queue_threshold_update(sid, tn.name, cmd.value);
            }
            if (mqttFeedbackQueue) {
                char fb[128];
                if (ok) { char vs[24];
                    if (tn.deci==0) snprintf(vs,sizeof(vs),"%ld",(long)roundf(cmd.value));
                    else snprintf(vs,sizeof(vs),"%.*f",(int)tn.deci,(double)cmd.value);
                    snprintf(fb,sizeof(fb),"{\"slave\":\"%s\",\"node\":\"%s\",\"status\":\"success\",\"value\":%s}",sname,tn.name,vs);
                } else snprintf(fb,sizeof(fb),"{\"slave\":\"%s\",\"node\":\"%s\",\"status\":\"fail\",\"reason\":\"modbus-error\"}",sname,tn.name);
                xQueueSend(mqttFeedbackQueue,fb,0);
            }
        }
        vTaskDelay(pdMS_TO_TICKS(50));
    }
}

// ============================================================================
// MODBUS TASK
// ============================================================================
static void modbus_task(void* pv) {
    Serial.println("[RTU] Task started on core 1");
    for (;;) {
        if (g_reload_flag) {
            g_reload_flag=false;
            xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
            do_reload_config();
            xSemaphoreGive(g_cfg_mutex);
        }

        process_pending_writes();

        if (g_wifi_scanning) { vTaskDelay(pdMS_TO_TICKS(500)); continue; }

        int pc=0;
        { xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
          if (g_appCfg) pc=g_appCfg->port_count;
          xSemaphoreGive(g_cfg_mutex); }

        for (int pi=0; pi<pc; pi++) {
            bool pen=false; int sc=0;
            { xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
              if (g_appCfg&&pi<g_appCfg->port_count) { pen=g_appCfg->ports[pi].enable; sc=g_appCfg->ports[pi].slave_count; }
              xSemaphoreGive(g_cfg_mutex); }
            if (!pen) continue;

            for (int si=0; si<sc; si++) {
                bool sen=false; int bc=0; uint16_t dp=20,preco=500;
                { xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
                  if (g_appCfg&&pi<g_appCfg->port_count&&si<g_appCfg->ports[pi].slave_count) {
                      SlaveCfg& s=g_appCfg->ports[pi].slaves[si];
                      sen=s.enable; bc=s.block_count; dp=s.delay_between_poll; preco=s.preco_time;
                  }
                  xSemaphoreGive(g_cfg_mutex); }
                if (!sen) continue;

                bool was_conn=false;
                { xSemaphoreTake(g_cfg_mutex,portMAX_DELAY); was_conn=g_slave_connected[pi][si]; xSemaphoreGive(g_cfg_mutex);
                  if (!was_conn) { uint32_t lf=g_slave_last_fail_time[pi][si];
                      if (lf>0&&millis()-lf<8000) continue; }
                }

                bool skip=false;
                for (int bi=0; bi<bc; bi++) {
                    if (skip||g_reload_flag) break;
                    // Ưu tiên xử lý lệnh điều khiển từ App/Linkage ngay trước mỗi block
                    process_pending_writes();

                    uint8_t ssid=1,sfc=3; uint16_t sto=RTU_TIMEOUT_MS,ss=0,src=1; bool vs=false;
                    { xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
                      if (g_appCfg&&pi<g_appCfg->port_count&&si<g_appCfg->ports[pi].slave_count&&bi<g_appCfg->ports[pi].slaves[si].block_count) {
                          SlaveCfg& s=g_appCfg->ports[pi].slaves[si]; BlockCfg& b=s.blocks[bi];
                          ssid=s.slave_id; sto=s.response_timeout>0?s.response_timeout:RTU_TIMEOUT_MS;
                          sfc=b.fc; ss=b.start_addr; src=b.reg_count; vs=true;
                      }
                      xSemaphoreGive(g_cfg_mutex); }
                    if (!vs) continue;

                    uint8_t req[8]; uint8_t resp[256];
                    uint8_t rl=build_read_request(ssid,sfc,ss,src,req);
                    int rlen=rtu_send_receive(req,rl,resp,255,sto);

                    xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
                    if (g_appCfg&&pi<g_appCfg->port_count&&si<g_appCfg->ports[pi].slave_count&&bi<g_appCfg->ports[pi].slaves[si].block_count) {
                        SlaveCfg& slave=g_appCfg->ports[pi].slaves[si]; BlockCfg& block=slave.blocks[bi];
                        if (rlen<0) {
                            static uint32_t lel[MAX_PORTS][MAX_SLAVES_PER_PORT]={0};
                            uint32_t now=millis();
                            if (now-lel[pi][si]>10000) { lel[pi][si]=now; Serial.printf("[RTU] ❌ FC%d @%d err\n",block.fc,block.start_addr); }
                            g_error_count[pi][si]++; g_slave_last_fail_time[pi][si]=millis();
                            g_slave_consecutive_errors[pi][si]++;
                            skip=true; // Bỏ qua block còn lại trong chu kỳ này để không kéo nghẽn bus LoRa
                            if (g_slave_consecutive_errors[pi][si]>=3) {
                                if (g_slave_connected[pi][si]) {
                                    g_slave_connected[pi][si]=false;
                                    g_slave_sync_pending[pi][si]=true;
                                    Serial.printf("[RTU] ✗ Slave %d OFFLINE\n",slave.slave_id);
                                    g_mqtt_trigger_publish=true;
                                }
                                for (int ni=0; ni<slave.node_count; ni++) slave.nodes[ni].valid=false;
                            }
                        } else {
                            parse_block_response(slave,block,pi,si,resp,rlen);
                        }
                    }
                    xSemaphoreGive(g_cfg_mutex);
                    if (dp>0) vTaskDelay(pdMS_TO_TICKS(dp));
                }

                // Chỉ đánh dấu ONLINE & kích hoạt publish MQTT khi đã đọc đủ toàn bộ các block của Slave
                if (!skip && bc>0 && !was_conn) {
                    uint8_t conn_sid=0;
                    xSemaphoreTake(g_cfg_mutex,portMAX_DELAY);
                    if (g_appCfg&&pi<g_appCfg->port_count&&si<g_appCfg->ports[pi].slave_count) {
                        g_slave_connected[pi][si]=true;
                        conn_sid=g_appCfg->ports[pi].slaves[si].slave_id;
                        g_mqtt_trigger_publish=true;
                        if (g_slave_sync_pending[pi][si]) {
                            g_slave_sync_pending[pi][si]=false;
                            g_slave_sync_due[pi][si]=true;
                        }
                    }
                    xSemaphoreGive(g_cfg_mutex);
                    Serial.printf("[RTU] ✓ Connected slave %d\n", conn_sid);
                }

                if (preco>0) vTaskDelay(pdMS_TO_TICKS(preco));
            }
        }
        vTaskDelay(pdMS_TO_TICKS(10));
    }
}

// ============================================================================
// KHỞI TẠO
// ============================================================================
int init_modbus(AppConfig* cfg) {
    g_appCfg=cfg;
    if (!g_cfg_mutex) { g_cfg_mutex=xSemaphoreCreateMutex(); if (!g_cfg_mutex) return -1; }
    modbusWriteQueue=xQueueCreate(10,sizeof(WriteCmd));
    modbusRawQueue=xQueueCreate(5,512);
    mqttFeedbackQueue=xQueueCreate(8,128);
    if (!modbusWriteQueue||!modbusRawQueue||!mqttFeedbackQueue) return -1;

    uint32_t baud=9600;
    if (cfg&&cfg->port_count>0&&cfg->ports[0].slave_count>0) {
        uint32_t b=cfg->ports[0].slaves[0].baudrate; if (b>0) baud=b;
    }
    Serial2.begin(baud,SERIAL_8N1,RTU_RX_PIN,RTU_TX_PIN);
    Serial2.setTimeout(RTU_TIMEOUT_MS);
    Serial.printf("[RTU] Serial2: %u baud RX=%d TX=%d\n",baud,RTU_RX_PIN,RTU_TX_PIN);

    xTaskCreatePinnedToCore(modbus_task,"TaskModbus",16384,nullptr,4,nullptr,1);
    Serial.println("[RTU] Task started on core 1");
    return 0;
}

uint32_t get_slave_error_count(uint8_t pi, uint8_t si) { if (pi>=MAX_PORTS||si>=MAX_SLAVES_PER_PORT) return 0; return g_error_count[pi][si]; }
uint32_t get_slave_read_count(uint8_t pi, uint8_t si)  { if (pi>=MAX_PORTS||si>=MAX_SLAVES_PER_PORT) return 0; return g_read_count[pi][si]; }
