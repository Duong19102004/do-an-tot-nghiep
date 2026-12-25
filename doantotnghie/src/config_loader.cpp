#include "config_loader.h"
#include <ArduinoJson.h>
#include <LittleFS.h>

// ── Đọc JSON ────────────────────────────────────────────────────────────────
static bool read_json(const char* path, JsonDocument& doc) {
    File f = LittleFS.open(path, "r");
    if (!f) { Serial.printf("[CFG] Cannot open: %s\n", path); return false; }
    DeserializationError err = deserializeJson(doc, f);
    f.close();
    if (err) { Serial.printf("[CFG] Parse error %s: %s\n", path, err.c_str()); return false; }
    return true;
}

// ── Parse nodes ──────────────────────────────────────────────────────────────
static bool parse_slave_nodes(SlaveCfg& slave, const char* path) {
    DynamicJsonDocument doc(4096);
    if (!read_json(path, doc)) return false;
    JsonArray arr = doc.as<JsonArray>();
    slave.node_count = 0;
    for (JsonObject obj : arr) {
        if (slave.node_count >= MAX_NODES_PER_SLAVE) break;
        NodeCfg& n = slave.nodes[slave.node_count];
        n.id       = obj["id"]    | 0;
        n.fc       = obj["addr1"] | 3;
        n.reg_addr = obj["addr2"] | 0;
        n.bit_pos  = obj["addr3"] | 0;
        n.reg_size = obj.containsKey("addr4") ? (uint8_t)(obj["addr4"] | 0) : 1;
        n.type     = (NodeDataType)(obj["type"] | 0);
        n.deci     = obj["deci"]     | 0;
        n.rw       = obj["rw"]       | 0;
        n.deadband = obj["deadband"] | 0.0f;
        n.value    = 0;
        n.last_pub_value = NAN;
        n.valid    = false;
        n.is_long  = (n.type >= NTYPE_LONG_ABCD && n.type <= NTYPE_LONG_DCBA);
        strlcpy(n.name,    obj["name"]    | "", sizeof(n.name));
        strlcpy(n.desc,    obj["desc"]    | "", sizeof(n.desc));
        strlcpy(n.form,    obj["form"]    | "", sizeof(n.form));
        strlcpy(n.in_form, obj["in_form"] | "", sizeof(n.in_form));
        if (n.is_long || (n.type >= NTYPE_FLOAT_ABCD && n.type <= NTYPE_FLOAT_DCBA)) {
            if (n.reg_size == 1) n.reg_size = 2;
        }
        slave.node_count++;
    }
    return true;
}

// ── Parse slaves ─────────────────────────────────────────────────────────────
static bool parse_slaves(AppConfig& cfg) {
    DynamicJsonDocument doc(4096);
    if (!read_json("/slaves.json", doc)) return false;
    JsonArray arr = doc.as<JsonArray>();
    
    cfg.port_count = 1;
    PortCfg& port = cfg.ports[0];
    port.id = 1;
    port.enable = true;
    port.protocol = PROTO_MB_TCP;
    port.slave_count = 0;
    strlcpy(port.ip, "0.0.0.0", sizeof(port.ip));
    port.tcp_port = 502;
    strlcpy(port.name, "Modbus_TCP_Port", sizeof(port.name));

    for (JsonObject obj : arr) {
        if (port.slave_count >= MAX_SLAVES_PER_PORT) { Serial.println("[CFG] MAX_SLAVES reached"); continue; }
        const char* proto = obj["protocol"] | "";
        if (strcmp(proto, "MB_TCP") != 0 && strcmp(proto, "MB_RTU") != 0) {
            Serial.printf("[CFG] Unknown protocol: %s\n", proto);
            continue;
        }

        bool enable = obj["enable"] | 1;
        SlaveCfg& slave = port.slaves[port.slave_count++];
        slave.id       = obj["id"]    | 1;
        slave.enable   = enable;
        strlcpy(slave.name, obj["name"] | "", sizeof(slave.name));
        strlcpy(slave.desc, obj["desc"] | "", sizeof(slave.desc));

        if (strcmp(proto, "MB_RTU") == 0) {
            port.protocol    = PROTO_MB_RTU;
            slave.slave_id   = obj["port2"] | 1;
            slave.baudrate   = obj["port3"] | 9600;
            strlcpy(slave.serial_config, obj["port6"] | "8N1", sizeof(slave.serial_config));
            slave.ip[0]      = 0;
            slave.tcp_port   = 0;
        } else {
            port.protocol    = PROTO_MB_TCP;
            slave.slave_id   = obj["port3"] | 1;
            const char* ip   = obj["port1"] | "0.0.0.0";
            uint16_t tcp_port = obj["port2"] | 502;
            strlcpy(slave.ip, ip, sizeof(slave.ip));
            slave.tcp_port   = tcp_port;
            slave.baudrate   = 0;
            strlcpy(slave.serial_config, "", sizeof(slave.serial_config));
        }
        
        slave.response_timeout   = obj["response_timeout"]   | 2000;
        slave.delay_between_poll = obj["delay_between_poll"] | 20;
        slave.max_block          = obj["max_block"]          | 60;
        slave.preco_time         = obj["preco_time"]         | 500;
        
        char path[32];
        snprintf(path, sizeof(path), "/slave_%d.json", slave.id);
        if (!parse_slave_nodes(slave, path)) { Serial.printf("[CFG] Failed: %s\n", path); slave.node_count = 0; }
    }
    return port.slave_count > 0;
}

// ── Sort & build blocks ───────────────────────────────────────────────────────
static int cmp_node(const void* a, const void* b) {
    const NodeCfg* na = (const NodeCfg*)a;
    const NodeCfg* nb = (const NodeCfg*)b;
    if (na->fc != nb->fc) return na->fc - nb->fc;
    return na->reg_addr - nb->reg_addr;
}

void config_build_blocks(AppConfig& cfg) {
    for (int pi = 0; pi < cfg.port_count; pi++) {
        PortCfg& port = cfg.ports[pi];
        for (int si = 0; si < port.slave_count; si++) {
            SlaveCfg& slave = port.slaves[si];
            if (!slave.enable || slave.node_count == 0) continue;
            qsort(slave.nodes, slave.node_count, sizeof(NodeCfg), cmp_node);
            slave.block_count = 0;
            for (int ni = 0; ni < slave.node_count; ni++) {
                NodeCfg& node = slave.nodes[ni];
                uint16_t node_end = node.reg_addr + node.reg_size;
                bool new_block = true;
                if (slave.block_count > 0) {
                    BlockCfg& cur = slave.blocks[slave.block_count - 1];
                    uint16_t cur_end = cur.start_addr + cur.reg_count;
                    int gap = node.reg_addr - cur_end;
                    if (node.fc == cur.fc && gap >= 0 && gap <= slave.max_block && cur.node_count < MAX_NODES_PER_BLOCK)
                        new_block = false;
                }
                if (new_block) {
                    if (slave.block_count >= MAX_BLOCKS_PER_SLAVE) break;
                    BlockCfg& cur = slave.blocks[slave.block_count++];
                    cur.fc = node.fc; cur.start_addr = node.reg_addr;
                    cur.reg_count = node.reg_size; cur.node_count = 0;
                } else {
                    BlockCfg& cur = slave.blocks[slave.block_count - 1];
                    uint16_t cur_end = cur.start_addr + cur.reg_count;
                    if (node_end > cur_end) cur.reg_count = node_end - cur.start_addr;
                }
                slave.blocks[slave.block_count - 1].node_idx[slave.blocks[slave.block_count - 1].node_count++] = ni;
            }
        }
    }
}

bool config_load(AppConfig& cfg) {
    memset(&cfg, 0, sizeof(cfg));
    if (!parse_slaves(cfg)) { Serial.println("[CFG] Load slaves.json failed!"); return false; }
    Serial.println("[CFG] Load config OK");
    return true;
}

static const char* type_str(uint8_t t) {
    switch(t) {
        case NTYPE_BIT:        return "BIT";
        case NTYPE_SIGNED:     return "SIGNED";
        case NTYPE_UNSIGNED:   return "UNSIGNED";
        case NTYPE_FLOAT_ABCD: return "FLOAT_ABCD";
        case NTYPE_FLOAT_BADC: return "FLOAT_BADC";
        case NTYPE_FLOAT_CDAB: return "FLOAT_CDAB";
        case NTYPE_FLOAT_DCBA: return "FLOAT_DCBA";
        case NTYPE_LONG_ABCD:  return "LONG_ABCD";
        case NTYPE_LONG_BADC:  return "LONG_BADC";
        case NTYPE_LONG_CDAB:  return "LONG_CDAB";
        case NTYPE_LONG_DCBA:  return "LONG_DCBA";
        case NTYPE_TEXT:       return "TEXT";
        default:               return "???";
    }
}

void config_print(const AppConfig& cfg) {
    Serial.println("╔══════════════════════════════════════╗");
    Serial.println("║         CONFIG STRUCTURE DUMP        ║");
    Serial.println("╚══════════════════════════════════════╝");
    for (int pi = 0; pi < cfg.port_count; pi++) {
        const PortCfg& port = cfg.ports[pi];
        Serial.printf("\n[PORT %d] %s | MB_TCP\n", port.id, port.name);
        Serial.printf("  IP=%s  Port=%d\n", port.ip, port.tcp_port);
        for (int si = 0; si < port.slave_count; si++) {
            const SlaveCfg& s = port.slaves[si];
            Serial.printf("  ├─ SLAVE [%d] %s  slave_id=%d\n", s.id, s.name, s.slave_id);
            Serial.printf("  │   Nodes: %d  Blocks: %d\n", s.node_count, s.block_count);
            for (int bi = 0; bi < s.block_count; bi++) {
                const BlockCfg& b = s.blocks[bi];
                Serial.printf("  │   ├─ BLOCK[%d] FC=%d addr=%d..%d regs=%d nodes=%d\n",
                    bi, b.fc, b.start_addr, b.start_addr+b.reg_count-1, b.reg_count, b.node_count);
                for (int ni = 0; ni < b.node_count; ni++) {
                    const NodeCfg& n = s.nodes[b.node_idx[ni]];
                    Serial.printf("  │   │   ├─ NODE[%d] %-20s FC%d @%d type=%-10s rw=%d",
                        n.id, n.name, n.fc, n.reg_addr, type_str(n.type), n.rw);
                    if (strlen(n.form) > 0) Serial.printf(" form='%s'", n.form);
                    Serial.println();
                }
            }
        }
    }
    Serial.println("\n[CFG] Done.");
}
