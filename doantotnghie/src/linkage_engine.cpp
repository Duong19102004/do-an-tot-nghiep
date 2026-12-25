#include "linkage_engine.h"
#include "modbus_config.h"
#include "mqtt_server.h"
#include <ArduinoJson.h>
#include <LittleFS.h>
#include <math.h>

volatile bool g_linkage_reload_flag = false;
LinkageConfig g_linkageCfg;
static QueueHandle_t s_thresholdSyncQueue = nullptr;

struct LinkageThresholdUpdate {
    uint8_t slave_id;
    char    node_name[24];
    float   value;
};

bool linkage_load(LinkageConfig& cfg) {
    if (!s_thresholdSyncQueue) {
        s_thresholdSyncQueue = xQueueCreate(8, sizeof(LinkageThresholdUpdate));
    }
    memset(&cfg, 0, sizeof(cfg));
    File f = LittleFS.open("/linkage.json", "r");
    if (!f) { Serial.println("[LNK] No linkage.json, starting empty"); return true; }
    DynamicJsonDocument doc(16384);
    DeserializationError err = deserializeJson(doc, f);
    f.close();
    if (err) { Serial.printf("[LNK] Parse error: %s\n", err.c_str()); return false; }

    JsonArray arr = doc["rules"].as<JsonArray>();
    if (arr.isNull()) arr = doc.as<JsonArray>();

    if (doc.containsKey("report_interval")) {
        uint32_t ri = doc["report_interval"] | 2000;
        if (ri >= 500 && ri <= 60000) {
            cfg.report_interval = ri;
            Serial.printf("[LNK] report_interval = %u ms\n", ri);
        }
    } else {
        cfg.report_interval = 2000;
    }

    cfg.rule_count = 0;
    for (JsonObject obj : arr) {
        if (cfg.rule_count >= MAX_LINKAGE_RULES) break;
        LinkageRule& r = cfg.rules[cfg.rule_count];
        r.id              = obj["id"]     | (cfg.rule_count + 1);
        r.enable          = obj["enable"] | true;
        strlcpy(r.name,      obj["name"]      | "", sizeof(r.name));
        strlcpy(r.cond_node, obj["cond_node"] | "", sizeof(r.cond_node));
        strlcpy(r.cond_op,   obj["cond_op"]   | ">", sizeof(r.cond_op));
        r.cond_value      = obj["cond_value"]  | 0.0f;
        r.periodic_enable = obj["periodic_enable"] | false;
        r.interval_ms     = obj["interval_ms"]     | 10000;
        r.last_trigger    = 0;
        r.action_count    = 0;
        JsonArray acts = obj["actions"];
        if (acts) {
            for (JsonObject a : acts) {
                if (r.action_count >= MAX_LINKAGE_ACTIONS) break;
                LinkageWriteAction& wa = r.actions[r.action_count];
                wa.slave_id = a["slave_id"] | 0;
                strlcpy(wa.node_name, a["node_name"] | "", sizeof(wa.node_name));
                wa.value  = a["value"]  | 0.0f;
                wa.enable = a["enable"] | true;
                r.action_count++;
            }
        }
        r.alert_enable = obj["alert_enable"] | false;
        strlcpy(r.alert_topic,   obj["alert_topic"]   | "modbus/alert", sizeof(r.alert_topic));
        strlcpy(r.alert_payload, obj["alert_payload"] | "{}", sizeof(r.alert_payload));
        cfg.rule_count++;
    }
    Serial.printf("[LNK] Loaded %d rules\n", cfg.rule_count);
    return true;
}

struct CondNodeInfo {
    bool    valid;
    float   value;
    uint8_t deci;
    char    slave_name[32];
};

static CondNodeInfo read_cond_node(const LinkageRule& rule, AppConfig* appCfg) {
    CondNodeInfo info = {false, NAN, 1, {0}};
    if (!appCfg) return info;
    for (int pi = 0; pi < appCfg->port_count; pi++) {
        for (int si = 0; si < appCfg->ports[pi].slave_count; si++) {
            SlaveCfg& slave = appCfg->ports[pi].slaves[si];
            for (int ni = 0; ni < slave.node_count; ni++) {
                NodeCfg& node = slave.nodes[ni];
                if (strcmp(node.name, rule.cond_node) == 0 && node.valid) {
                    info.valid = true;
                    info.value = node.is_long ? (float)node.value_int32 : node.value;
                    info.deci  = node.deci;
                    strlcpy(info.slave_name, slave.name, sizeof(info.slave_name));
                    return info;
                }
            }
        }
    }
    return info;
}

static bool eval_condition_info(const LinkageRule& rule, const CondNodeInfo& info) {
    if (!info.valid || isnan(info.value)) return false;
    float node_val = info.value;
    const char* op = rule.cond_op;
    float t = rule.cond_value;
    if (strcmp(op, ">")  == 0) return node_val >  t;
    if (strcmp(op, "<")  == 0) return node_val <  t;
    if (strcmp(op, ">=") == 0) return node_val >= t;
    if (strcmp(op, "<=") == 0) return node_val <= t;
    if (strcmp(op, "==") == 0) return fabsf(node_val - t) < 0.0001f;
    if (strcmp(op, "!=") == 0) return fabsf(node_val - t) >= 0.0001f;
    return false;
}

static void assign_json_number(JsonObject obj, const char* key, float val, uint8_t deci) {
    if (isnan(val) || isinf(val)) return;
    if (deci == 0) {
        obj[key] = (long)llroundf(val);
        return;
    }
    double scale = (deci == 1) ? 10.0 : 100.0;
    obj[key] = round((double)val * scale) / scale;
}

static void enqueue_rule_alert(const LinkageRule& rule, const CondNodeInfo& info) {
    if (!rule.alert_enable || !rule.alert_topic[0] || !mqttAlertQueue) return;

    StaticJsonDocument<512> doc;
    DeserializationError err = deserializeJson(doc, rule.alert_payload);
    JsonObject obj = (!err && doc.is<JsonObject>()) ? doc.as<JsonObject>() : doc.to<JsonObject>();

    if (!obj.containsKey("alarm") && rule.name[0]) {
        obj["alarm"] = rule.name;
    }
    if (info.slave_name[0] && !obj.containsKey("slave")) {
        obj["slave"] = info.slave_name;
    }
    if (rule.cond_node[0]) {
        obj["node"] = rule.cond_node;
    }
    if (info.valid && !isnan(info.value)) {
        assign_json_number(obj, "value", info.value, info.deci);
    }
    uint8_t thresh_deci = (fabsf(rule.cond_value - roundf(rule.cond_value)) < 0.001f && info.deci == 0)
                              ? 0
                              : (info.deci > 2 ? 2 : (info.deci == 0 ? 1 : info.deci));
    assign_json_number(obj, "threshold", rule.cond_value, thresh_deci);

    AlertMsg am;
    memset(&am, 0, sizeof(am));
    strlcpy(am.topic, rule.alert_topic, sizeof(am.topic));
    serializeJson(obj, am.payload, sizeof(am.payload));
    xQueueSend(mqttAlertQueue, &am, 0);
    Serial.printf("[LNK] Alert → %s: %s\n", am.topic, am.payload);
}

static void execute_actions(LinkageRule& rule, AppConfig* appCfg) {
    for (int ai = 0; ai < rule.action_count; ai++) {
        LinkageWriteAction& wa = rule.actions[ai];
        if (!wa.enable) continue;
        for (int pi = 0; pi < appCfg->port_count; pi++)
            for (int si = 0; si < appCfg->ports[pi].slave_count; si++) {
                SlaveCfg& slave = appCfg->ports[pi].slaves[si];
                if (slave.id != wa.slave_id) continue;
                for (int ni = 0; ni < slave.node_count; ni++) {
                    NodeCfg& node = slave.nodes[ni];
                    if (strcmp(node.name, wa.node_name) != 0) continue;
                    if (!node.rw) { Serial.printf("[LNK] Node '%s' read-only\n", wa.node_name); break; }
                    WriteCmd cmd = {(uint8_t)pi,(uint8_t)si,(uint8_t)ni,wa.value,false};
                    if (modbusWriteQueue) xQueueSend(modbusWriteQueue, &cmd, 0);
                    Serial.printf("[LNK] Write: %s = %.3f\n", wa.node_name, wa.value);
                    goto next_action;
                }
            }
        next_action:;
    }
}

void linkage_run(LinkageConfig& cfg, AppConfig* appCfg) {
    if (!appCfg) return;
    uint32_t now = millis();
    for (int ri = 0; ri < cfg.rule_count; ri++) {
        LinkageRule& rule = cfg.rules[ri];
        if (!rule.enable || !rule.cond_node[0]) continue;
        if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
        CondNodeInfo info = read_cond_node(rule, appCfg);
        if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
        bool current_cond = eval_condition_info(rule, info);
        if (rule.periodic_enable && rule.interval_ms > 0) {
            bool should_alert = current_cond && (now - rule.last_trigger >= rule.interval_ms);
            bool should_write = current_cond && !rule.last_condition;
            rule.last_condition = current_cond;
            if (should_alert || should_write) {
                rule.last_trigger = now; // Reset timer on transition as well
                if (should_write) {
                    if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
                    execute_actions(rule, appCfg);
                    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                }
                enqueue_rule_alert(rule, info);
            }
        } else {
            bool should_trigger = current_cond && !rule.last_condition;
            rule.last_condition = current_cond;
            if (should_trigger) {
                rule.last_trigger = now;
                if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
                execute_actions(rule, appCfg);
                if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                enqueue_rule_alert(rule, info);
            }
        }
    }
}

void linkage_print(const LinkageConfig& cfg) {
    Serial.printf("[LNK] %d rules:\n", cfg.rule_count);
    for (int i = 0; i < cfg.rule_count; i++) {
        const LinkageRule& r = cfg.rules[i];
        Serial.printf("  [%d] %s | %s %s %.2f | interval=%dms\n",
            r.id, r.name, r.cond_node, r.cond_op, r.cond_value, r.interval_ms);
        for (int ai = 0; ai < r.action_count; ai++) {
            const LinkageWriteAction& a = r.actions[ai];
            Serial.printf("    Write: slave%d.%s = %.3f\n", a.slave_id, a.node_name, a.value);
        }
        if (r.alert_enable)
            Serial.printf("    Alert: %s → %s\n", r.alert_topic, r.alert_payload);
    }
}

static void sync_thresholds_internal(const LinkageConfig& cfg, AppConfig* appCfg, int target_slave_id) {
    if (!appCfg || !modbusWriteQueue) return;

    auto send_limit_write = [&](uint8_t slave_id, const char* node_name, float value) {
        if (target_slave_id > 0 && (int)slave_id != target_slave_id) return;
        if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
        for (int pi = 0; pi < appCfg->port_count; pi++) {
            PortCfg& port = appCfg->ports[pi];
            for (int si = 0; si < port.slave_count; si++) {
                SlaveCfg& slave = port.slaves[si];
                if (slave.slave_id != slave_id) continue;
                if (!g_slave_connected[pi][si]) {
                    g_slave_sync_pending[pi][si] = true;
                    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                    return;
                }
                for (int ni = 0; ni < slave.node_count; ni++) {
                    NodeCfg& node = slave.nodes[ni];
                    if (strcmp(node.name, node_name) == 0 && node.rw) {
                        if (node.valid && fabsf(node.value - value) < 0.05f) {
                            if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                            return;
                        }
                        WriteCmd cmd = {(uint8_t)pi, (uint8_t)si, (uint8_t)ni, value, false};
                        if (xQueueSend(modbusWriteQueue, &cmd, 0) == pdPASS) {
                            Serial.printf("[LNK-SYNC] Queued sync: Slave %d.%s = %.2f\n",
                                          slave_id, node_name, value);
                        } else {
                            Serial.printf("[LNK-SYNC] Queue full: Slave %d.%s failed\n",
                                          slave_id, node_name);
                        }
                        if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                        return;
                    }
                }
            }
        }
        if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
    };

    for (int ri = 0; ri < cfg.rule_count; ri++) {
        const LinkageRule& r = cfg.rules[ri];
        if (!r.enable) continue;

        // Slave 1: Tủ điện P1
        if (strcmp(r.cond_node, "Current") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(1, "Current_Limit", r.cond_value);
        } else if (strcmp(r.cond_node, "Gas_0") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(1, "Gas_Limit", r.cond_value);
        } else if (strcmp(r.cond_node, "Temperature") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(1, "Temp_Limit", r.cond_value);
        }
        // Slave 2: Phân xưởng P2
        else if (strcmp(r.cond_node, "Temperature1") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(2, "Temp_Limit", r.cond_value);
        } else if (strcmp(r.cond_node, "Gas_1") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(2, "Gas_Limit", r.cond_value);
        }
        // Slave 3: Kho hàng P3
        else if (strcmp(r.cond_node, "Humidity2") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(3, "Hum_Limit", r.cond_value);
        } else if (strcmp(r.cond_node, "Gas_2") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(3, "Gas_Limit", r.cond_value);
        } else if (strcmp(r.cond_node, "Temperature2") == 0 && (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
            send_limit_write(3, "Temp_Limit", r.cond_value);
        }
    }
}

void linkage_sync_thresholds_to_slaves(const LinkageConfig& cfg, AppConfig* appCfg) {
    Serial.println("[LNK-SYNC] Kiểm tra đồng bộ ngưỡng Linkage xuống các Slave...");
    sync_thresholds_internal(cfg, appCfg, -1);
}

void linkage_sync_pending_slaves(const LinkageConfig& cfg, AppConfig* appCfg) {
    if (!appCfg) return;
    uint8_t due_sids[MAX_PORTS * MAX_SLAVES_PER_PORT];
    uint8_t due_count = 0;

    if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
    for (int pi = 0; pi < appCfg->port_count; pi++) {
        for (int si = 0; si < appCfg->ports[pi].slave_count; si++) {
            if (g_slave_sync_due[pi][si]) {
                g_slave_sync_due[pi][si] = false;
                if (due_count < (MAX_PORTS * MAX_SLAVES_PER_PORT)) {
                    due_sids[due_count++] = appCfg->ports[pi].slaves[si].slave_id;
                }
            }
        }
    }
    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

    for (uint8_t i = 0; i < due_count; i++) {
        Serial.printf("[LNK-SYNC] Slave %d vừa ONLINE → đồng bộ ngưỡng Linkage\n", due_sids[i]);
        sync_thresholds_internal(cfg, appCfg, (int)due_sids[i]);
    }
}

static const char* map_limit_to_cond_node(uint8_t slave_id, const char* limit_node_name) {
    if (!limit_node_name) return nullptr;
    if (slave_id == 1) {
        if (strcmp(limit_node_name, "Current_Limit") == 0) return "Current";
        if (strcmp(limit_node_name, "Gas_Limit") == 0)     return "Gas_0";
        if (strcmp(limit_node_name, "Temp_Limit") == 0)    return "Temperature";
    } else if (slave_id == 2) {
        if (strcmp(limit_node_name, "Temp_Limit") == 0)    return "Temperature1";
        if (strcmp(limit_node_name, "Gas_Limit") == 0)     return "Gas_1";
    } else if (slave_id == 3) {
        if (strcmp(limit_node_name, "Hum_Limit") == 0)     return "Humidity2";
        if (strcmp(limit_node_name, "Gas_Limit") == 0)     return "Gas_2";
        if (strcmp(limit_node_name, "Temp_Limit") == 0)    return "Temperature2";
    }
    return nullptr;
}

void linkage_queue_threshold_update(uint8_t slave_id, const char* node_name, float value) {
    if (!map_limit_to_cond_node(slave_id, node_name)) return;
    if (!s_thresholdSyncQueue) {
        s_thresholdSyncQueue = xQueueCreate(8, sizeof(LinkageThresholdUpdate));
        if (!s_thresholdSyncQueue) return;
    }
    LinkageThresholdUpdate upd;
    upd.slave_id = slave_id;
    strlcpy(upd.node_name, node_name, sizeof(upd.node_name));
    upd.value = value;
    xQueueSend(s_thresholdSyncQueue, &upd, 0);
}

void linkage_process_pending_updates(LinkageConfig& cfg) {
    if (!s_thresholdSyncQueue) return;

    LinkageThresholdUpdate updates[8];
    uint8_t count = 0;
    while (count < 8 && xQueueReceive(s_thresholdSyncQueue, &updates[count], 0) == pdPASS) {
        count++;
    }
    if (count == 0) return;

    bool changed_any = false;
    for (uint8_t ui = 0; ui < count; ui++) {
        const char* target_cond = map_limit_to_cond_node(updates[ui].slave_id, updates[ui].node_name);
        if (!target_cond) continue;

        for (int ri = 0; ri < cfg.rule_count; ri++) {
            LinkageRule& r = cfg.rules[ri];
            if (!r.enable) continue;
            if (strcmp(r.cond_node, target_cond) == 0 &&
                (strcmp(r.cond_op, ">") == 0 || strcmp(r.cond_op, ">=") == 0)) {
                r.cond_value = updates[ui].value;
                changed_any = true;
                Serial.printf("[LNK-SYNC] Updated RAM rule '%s' (%s %s %.2f)\n",
                              r.name, r.cond_node, r.cond_op, r.cond_value);
            }
        }
    }

    if (!changed_any) return;

    // Read-modify-write /linkage.json to preserve all existing fields
    File rf = LittleFS.open("/linkage.json", "r");
    if (!rf) {
        Serial.println("[LNK-SYNC] Cannot open /linkage.json for read");
        return;
    }
    DynamicJsonDocument doc(16384);
    DeserializationError err = deserializeJson(doc, rf);
    rf.close();
    if (err) {
        Serial.printf("[LNK-SYNC] Parse /linkage.json error: %s\n", err.c_str());
        return;
    }

    JsonArray arr = doc["rules"].as<JsonArray>();
    if (arr.isNull()) arr = doc.as<JsonArray>();

    for (JsonObject obj : arr) {
        bool en = obj["enable"] | true;
        if (!en) continue;
        const char* cnode = obj["cond_node"] | "";
        const char* cop   = obj["cond_op"]   | ">";
        if (strcmp(cop, ">") != 0 && strcmp(cop, ">=") != 0) continue;

        for (uint8_t ui = 0; ui < count; ui++) {
            const char* target_cond = map_limit_to_cond_node(updates[ui].slave_id, updates[ui].node_name);
            if (target_cond && strcmp(cnode, target_cond) == 0) {
                obj["cond_value"] = updates[ui].value;
            }
        }
    }

    File wf = LittleFS.open("/linkage.json", "w");
    if (!wf) {
        Serial.println("[LNK-SYNC] Cannot open /linkage.json for write");
        return;
    }
    serializeJsonPretty(doc, wf);
    wf.close();
    Serial.println("[LNK-SYNC] Saved updated thresholds to /linkage.json");
}
