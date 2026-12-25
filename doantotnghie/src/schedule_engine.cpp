#include "schedule_engine.h"
#include "modbus_config.h"
#include "rtc_manager.h"
#include <ArduinoJson.h>
#include <LittleFS.h>

volatile bool   g_schedule_reload_flag = false;
ScheduleConfig  g_scheduleCfg;

bool schedule_load(ScheduleConfig& cfg) {
    memset(&cfg, 0, sizeof(cfg));
    
    if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
    File f = LittleFS.open("/schedule.json", "r");
    if (!f) { 
        if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
        Serial.println("[SCHED] No schedule.json, starting empty"); 
        return true; 
    }
    
    String content = "";
    while (f.available()) {
        content += (char)f.read();
    }
    f.close();
    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

    if (content.length() == 0) {
        Serial.println("[SCHED] schedule.json is empty");
        return true;
    }

    DynamicJsonDocument doc(4096);
    DeserializationError err = deserializeJson(doc, content);
    if (err) { 
        Serial.printf("[SCHED] Parse error: %s\n", err.c_str()); 
        Serial.printf("[SCHED] Raw content: '%s'\n", content.c_str());
        return false; 
    }

    JsonArray arr = doc["schedules"].as<JsonArray>();
    if (arr.isNull()) arr = doc.as<JsonArray>();

    cfg.rule_count = 0;
    for (JsonObject obj : arr) {
        if (cfg.rule_count >= MAX_SCHEDULES) break;
        ScheduleRule& r = cfg.rules[cfg.rule_count];
        r.id     = obj["id"]     | (cfg.rule_count + 1);
        r.enable = obj["enable"] | true;
        strlcpy(r.name, obj["name"] | "", sizeof(r.name));

        // Days bitmask: từ JSON array [1,2,3,4,5] → bitmask
        r.days = 0;
        JsonArray daysArr = obj["days"];
        if (daysArr) {
            for (int d : daysArr) {
                if (d >= 1 && d <= 7) r.days |= (1 << (d - 1));
            }
        } else {
            r.days = obj["days"] | 0x7F; // mặc định tất cả các ngày
        }

        // Parse on_time "HH:MM"
        const char* onTime = obj["on_time"] | "00:00";
        sscanf(onTime, "%hhu:%hhu", &r.on_hour, &r.on_min);

        // Giờ Tắt (OFF) là bắt buộc, nếu thiếu tự động gán "00:00"
        r.has_off = true;
        const char* offTime = obj["off_time"] | "00:00";
        if (strlen(offTime) == 0) offTime = "00:00";
        sscanf(offTime, "%hhu:%hhu", &r.off_hour, &r.off_min);

        // Actions
        r.action_count = 0;
        JsonArray acts = obj["actions"];
        if (acts) {
            for (JsonObject a : acts) {
                if (r.action_count >= MAX_SCHED_ACTIONS) break;
                SchedAction& sa = r.actions[r.action_count];
                sa.slave_id = a["slave_id"] | 0;
                strlcpy(sa.node_name, a["node_name"] | "", sizeof(sa.node_name));
                sa.value = a["value"] | 0.0f;
                r.action_count++;
            }
        }

        // Reset fire state
        r.on_fired = false;
        r.off_fired = false;
        r.last_fire_day = 0;

        cfg.rule_count++;
    }
    Serial.printf("[SCHED] Loaded %d schedules\n", cfg.rule_count);
    return true;
}

// Gửi lệnh write xuống Modbus slave
static void sched_execute(ScheduleRule& rule, AppConfig* appCfg, float valueOverride, bool useOverride) {
    for (int ai = 0; ai < rule.action_count; ai++) {
        SchedAction& sa = rule.actions[ai];
        float val = useOverride ? valueOverride : sa.value;
        for (int pi = 0; pi < appCfg->port_count; pi++) {
            for (int si = 0; si < appCfg->ports[pi].slave_count; si++) {
                SlaveCfg& slave = appCfg->ports[pi].slaves[si];
                if (slave.id != sa.slave_id) continue;
                for (int ni = 0; ni < slave.node_count; ni++) {
                    NodeCfg& node = slave.nodes[ni];
                    if (strcmp(node.name, sa.node_name) != 0) continue;
                    if (!node.rw) { Serial.printf("[SCHED] Node '%s' read-only\n", sa.node_name); break; }
                    WriteCmd cmd = {(uint8_t)pi, (uint8_t)si, (uint8_t)ni, val, false};
                    if (modbusWriteQueue) xQueueSend(modbusWriteQueue, &cmd, 0);
                    Serial.printf("[SCHED] Write: %s = %.1f\n", sa.node_name, val);
                    goto next_action;
                }
            }
        }
        next_action:;
    }
}

void schedule_run(ScheduleConfig& cfg, AppConfig* appCfg) {
    if (!appCfg || cfg.rule_count == 0) return;

    static uint32_t last_check_ms = 0;
    uint32_t now_ms = millis();
    if (now_ms - last_check_ms < 1000) return; // Chỉ kiểm tra mỗi 1 giây để bảo vệ bus I2C
    last_check_ms = now_ms;

    DateTime now = rtc_get_datetime();
    uint8_t curHour = now.hour();
    uint8_t curMin  = now.minute();
    uint8_t curDay  = now.day();

    // dayOfTheWeek(): 0=Sunday → cần map sang bitmask (bit0=Mon..bit6=Sun)
    uint8_t dow = now.dayOfTheWeek(); // 0=Sun, 1=Mon, ... 6=Sat
    uint8_t dayBit;
    if (dow == 0) dayBit = (1 << 6);       // Sunday → bit6
    else          dayBit = (1 << (dow - 1)); // Mon=bit0, Tue=bit1, ...

    for (int ri = 0; ri < cfg.rule_count; ri++) {
        ScheduleRule& r = cfg.rules[ri];
        if (!r.enable) continue;

        // Reset fire flags khi sang ngày mới
        if (r.last_fire_day != curDay) {
            r.on_fired  = false;
            r.off_fired = false;
            r.last_fire_day = curDay;
        }

        // Kiểm tra ngày trong tuần
        if (!(r.days & dayBit)) continue;

        // ── ON TIME ──
        if (!r.on_fired && curHour == r.on_hour && curMin == r.on_min) {
            r.on_fired = true;
            Serial.printf("[SCHED] ⏰ ON '%s' at %02d:%02d\n", r.name, curHour, curMin);
            if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
            sched_execute(r, appCfg, 0, false); // dùng giá trị trong action
            if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
        }

        // ── OFF TIME ──
        if (r.has_off && !r.off_fired && curHour == r.off_hour && curMin == r.off_min) {
            r.off_fired = true;
            Serial.printf("[SCHED] ⏰ OFF '%s' at %02d:%02d\n", r.name, curHour, curMin);
            if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
            sched_execute(r, appCfg, 0.0f, true); // OFF → gửi value = 0
            if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
        }
    }
}

void schedule_print(const ScheduleConfig& cfg) {
    Serial.printf("[SCHED] %d schedules:\n", cfg.rule_count);
    for (int i = 0; i < cfg.rule_count; i++) {
        const ScheduleRule& r = cfg.rules[i];
        char dayStr[32] = "";
        const char* dayNames[] = {"T2","T3","T4","T5","T6","T7","CN"};
        for (int d = 0; d < 7; d++) {
            if (r.days & (1 << d)) {
                if (strlen(dayStr) > 0) strcat(dayStr, ",");
                strcat(dayStr, dayNames[d]);
            }
        }
        Serial.printf("  [%d] %s | %s | Days=%s | ON=%02d:%02d", r.id, r.name, r.enable ? "ON" : "OFF", dayStr[0] ? dayStr : "All", r.on_hour, r.on_min);
        if (r.has_off) Serial.printf(" OFF=%02d:%02d", r.off_hour, r.off_min);
        Serial.printf(" | %d actions\n", r.action_count);
    }
}
