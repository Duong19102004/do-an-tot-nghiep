#include <Arduino.h>
#include <LittleFS.h>
#include "common.h"
#include "wifi_manager.h"
#include "config_loader.h"
#include "modbus_config.h"
#include "mqtt_server.h"
#include "web_server.h"
#include "linkage_engine.h"
#include "schedule_engine.h"
#include "rtc_manager.h"
#include "display_manager.h"

void setup() {
    Serial.begin(115200);
    delay(500);
    Serial.println("\n========== ESP32 MODBUS GATEWAY ==========");

    // 1. NVS (Khởi tạo NVS đầu tiên để RTC, WiFi, Slave Config có thể truy xuất bộ nhớ Flash)
    if (init_nvs() != 0) { Serial.println("[BOOT] NVS init failed!"); return; }
    Serial.println("[BOOT] NVS OK");

    // 2. Khởi tạo RTC và Màn hình trước để báo trạng thái boot
    rtc_init();
    display_init();

    // 2. WiFi: STA + AP
    init_wifi();
    Serial.printf("[BOOT] AP:  http://%s\n", WiFi.softAPIP().toString().c_str());
    if (WiFi.status() == WL_CONNECTED)
        Serial.printf("[BOOT] STA: http://%s\n", WiFi.localIP().toString().c_str());

    // 3. LittleFS
    if (!LittleFS.begin(true)) { Serial.println("[BOOT] LittleFS mount failed!"); return; }
    Serial.println("[BOOT] LittleFS OK");

    // 4. Load slave config
    g_appCfg = (AppConfig*)malloc(sizeof(AppConfig));
    if (!g_appCfg) { Serial.println("[BOOT] malloc AppConfig failed!"); return; }
    memset(g_appCfg, 0, sizeof(AppConfig));
    if (!config_load(*g_appCfg)) {
        Serial.println("[BOOT] No slave config yet (will configure via web)");
    } else {
        config_build_blocks(*g_appCfg);
        config_print(*g_appCfg);
    }

    // 4b. Load linkage rules
    memset(&g_linkageCfg, 0, sizeof(g_linkageCfg));
    linkage_load(g_linkageCfg);
    linkage_print(g_linkageCfg);

    // 4c. Load schedule rules
    memset(&g_scheduleCfg, 0, sizeof(g_scheduleCfg));
    schedule_load(g_scheduleCfg);
    schedule_print(g_scheduleCfg);

    // 5. Web server
    init_web_server();
    Serial.println("[BOOT] Web server started");

    // 6. MQTT task (core 0)
    init_mqtt_server();

    // 7. Modbus task (core 1)
    if (init_modbus(g_appCfg) != 0) { Serial.println("[BOOT] Modbus init failed!"); return; }

    // Đồng bộ ngưỡng cấu hình Linkage ban đầu sang các Slaves qua Modbus FC16 (Lưu Flash NVS)
    linkage_sync_thresholds_to_slaves(g_linkageCfg, g_appCfg);

    Serial.println("========== SYSTEM READY ==========");
    Serial.printf("  AP SSID : %s\n", WiFi.softAPSSID().c_str());
    Serial.printf("  AP IP   : http://%s\n", WiFi.softAPIP().toString().c_str());
    Serial.printf("  Interval: %u ms\n", get_report_interval());
    Serial.println("  3 tasks: Web | MQTT (core 0) | Modbus (core 1)");
    Serial.println("==================================");
}

void loop() {
    // ── 0. RTC Flash backup (sao lưu mốc an toàn định kỳ mỗi 10 phút offline) ──
    rtc_loop();

    // ── 1. Linkage rules check, pending threshold sync & reload ──
    if (g_linkage_reload_flag) {
        g_linkage_reload_flag = false;
        linkage_load(g_linkageCfg);
        linkage_print(g_linkageCfg);
        linkage_sync_thresholds_to_slaves(g_linkageCfg, g_appCfg);
    }
    linkage_process_pending_updates(g_linkageCfg);
    linkage_sync_pending_slaves(g_linkageCfg, g_appCfg);
    linkage_run(g_linkageCfg, g_appCfg);

    // ── 1b. Schedule rules check & reload ──
    if (g_schedule_reload_flag) {
        g_schedule_reload_flag = false;
        schedule_load(g_scheduleCfg);
        schedule_print(g_scheduleCfg);
    }
    schedule_run(g_scheduleCfg, g_appCfg);

    // ── 2. Serial commands ──
    if (Serial.available()) {
        String input = Serial.readStringUntil('\n');
        input.trim();

        if (input.startsWith("write:")) {
            String cmd = input.substring(6);
            int comma = cmd.indexOf(',');
            if (comma > 0) {
                String nodeName = cmd.substring(0, comma);
                float  value    = cmd.substring(comma + 1).toFloat();
                if (g_appCfg) {
                    for (int pi = 0; pi < g_appCfg->port_count; pi++) {
                        PortCfg& port = g_appCfg->ports[pi];
                        for (int si = 0; si < port.slave_count; si++) {
                            SlaveCfg& slave = port.slaves[si];
                            for (int ni = 0; ni < slave.node_count; ni++) {
                                if (strcmp(slave.nodes[ni].name, nodeName.c_str()) == 0) {
                                    WriteCmd cmdStruct = {(uint8_t)pi,(uint8_t)si,(uint8_t)ni,value,true};
                                    if (modbusWriteQueue) xQueueSend(modbusWriteQueue, &cmdStruct, 0);
                                    Serial.printf("[MAIN] Queued: %s = %.3f\n", nodeName.c_str(), value);
                                    goto done;
                                }
                            }
                        }
                    }
                    Serial.printf("[MAIN] Node '%s' not found!\n", nodeName.c_str());
                    done:;
                }
            }
        } else if (input == "reload") {
            g_reload_flag = true;
            Serial.println("[MAIN] Reload flag set");
        } else if (input == "status") {
            Serial.printf("[STATUS] MQTT: %s | Free heap: %u KB\n",
                is_mqtt_connected() ? "connected" : "disconnected",
                ESP.getFreeHeap() / 1024);
        } else if (input.startsWith("time:")) {
            String arg = input.substring(5);
            arg.trim();
            if (arg == "reset" || arg == "compile") {
                DateTime dt(F(__DATE__), F(__TIME__));
                rtc_set_datetime(dt);
                Serial.printf("[MAIN] Đã đặt lại giờ DS3231 theo compile time: %s\n", rtc_get_time_string().c_str());
            } else if (arg.length() >= 19) {
                int y, mo, d, h, mi, s;
                if (sscanf(arg.c_str(), "%d-%d-%d %d:%d:%d", &y, &mo, &d, &h, &mi, &s) == 6) {
                    DateTime dt(y, mo, d, h, mi, s);
                    rtc_set_datetime(dt);
                    Serial.printf("[MAIN] Đã đặt giờ DS3231: %s\n", rtc_get_time_string().c_str());
                } else {
                    Serial.println("[MAIN] Sai định dạng! Cú pháp: time:YYYY-MM-DD HH:MM:SS");
                }
            } else {
                Serial.printf("[MAIN] Giờ hiện tại (DS3231): %s\n", rtc_get_time_string().c_str());
                Serial.println("[MAIN] Lệnh hỗ trợ: time:YYYY-MM-DD HH:MM:SS | time:reset");
            }
        }
    }
    delay(100);
}
