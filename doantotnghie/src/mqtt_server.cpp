#include "mqtt_server.h"
#include "common.h"
#include "modbus_config.h"
#include "linkage_engine.h"
#include "wifi_manager.h"
#include <ArduinoJson.h>
#include <PubSubClient.h>
#include <WiFiClient.h>
#include <WiFiClientSecure.h>
#include <LittleFS.h>
#include <math.h>


extern volatile bool g_wifi_scanning;

// ============================================================================
// BIẾN INTERNAL
// ============================================================================
static WiFiClientSecure* secureClient       = nullptr;
static WiFiClient        espClient;
static PubSubClient      mqttClient(espClient);
static char     mqtt_broker[128] = {0};
static uint16_t mqtt_port        = 1883;
static bool     mqtt_enabled     = true;

// Certificate PEM — lưu global để con trỏ c_str() luôn hợp lệ
static String g_certificate_pem = "";

// Queue alert: linkage engine push {topic, payload} → mqtt task publish đúng topic
QueueHandle_t mqttAlertQueue = nullptr;
volatile bool g_mqtt_trigger_publish = false;
volatile bool g_mqtt_trigger_sched_publish = false;
volatile bool g_mqtt_trigger_config_publish = false;
extern volatile bool g_schedule_reload_flag;


// ============================================================================
// LOAD CERTIFICATE TỪ NVS
// ============================================================================
static bool load_certificate_from_nvs() {
    g_certificate_pem = get_mqtt_ca_cert_pem();
    if (g_certificate_pem.length() == 0) {
        Serial.println("[MQTT] No certificate in NVS");
        return false;
    }
    if (g_certificate_pem.indexOf("-----BEGIN CERTIFICATE-----") == -1) {
        Serial.println("[MQTT] ❌ Certificate format invalid");
        g_certificate_pem = "";
        return false;
    }
    Serial.println("[MQTT] ✅ Certificate loaded from NVS");
    return true;
}

// ============================================================================
// MQTT CALLBACK — nhận lệnh ghi từ broker
// ============================================================================
static void mqtt_callback(char* topic, byte* payload, unsigned int length) {
    Serial.printf("[MQTT] Received on %s: ", topic);
    for (unsigned int i = 0; i < length; i++) Serial.print((char)payload[i]);
    Serial.println();

    String topicStr(topic);
    String schedSubTopic = get_topic_sub() + "/schedule";
    String configSubTopic = get_topic_sub() + "/config";

    if (topicStr == schedSubTopic) {
        if (payload && length > 0) {
            String jsonStr = "";
            jsonStr.reserve(length + 1);
            for (unsigned int i = 0; i < length; i++) {
                jsonStr += (char)payload[i];
            }

            DynamicJsonDocument doc(4096);
            DeserializationError err = deserializeJson(doc, jsonStr);
            if (err) {
                Serial.printf("[MQTT] ❌ Failed to parse incoming schedule JSON: %s\n", err.c_str());
                return;
            }

            if (doc.containsKey("cmd") && doc["cmd"] == "get") {
                Serial.println("[MQTT] Schedule request received → publishing current schedule");
                g_mqtt_trigger_sched_publish = true;
                return;
            }

            if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
            File f = LittleFS.open("/schedule.json", "w");
            if (f) {
                f.write(payload, length);
                f.close();
                Serial.println("[MQTT] ✅ Received and wrote new schedule to LittleFS");
                g_schedule_reload_flag = true;
                g_mqtt_trigger_sched_publish = true;
            } else {
                Serial.println("[MQTT] ❌ Failed to open schedule.json for writing");
            }
            if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
        }
    } else if (topicStr == configSubTopic) {
        // ── Xử lý config Slave/Node từ App ──
        if (payload && length > 0) {
            String jsonStr = "";
            jsonStr.reserve(length + 1);
            for (unsigned int i = 0; i < length; i++) {
                jsonStr += (char)payload[i];
            }

            DynamicJsonDocument doc(8192);
            DeserializationError err = deserializeJson(doc, jsonStr);
            if (err) {
                Serial.printf("[MQTT] ❌ Failed to parse incoming config JSON: %s\n", err.c_str());
                return;
            }

            // Nếu là lệnh yêu cầu lấy config → chỉ publish lại
            if (doc.containsKey("cmd") && doc["cmd"] == "get") {
                Serial.println("[MQTT] Config request received → publishing current config");
                g_mqtt_trigger_config_publish = true;
                return;
            }

            // App gửi config mới → ghi vào LittleFS (2 chiều)
            if (doc.containsKey("slaves")) {
                if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);

                JsonArray slaves = doc["slaves"].as<JsonArray>();
                // Ghi slaves.json (danh sách slave không có nodes)
                DynamicJsonDocument slavesDoc(4096);
                JsonArray slavesArr = slavesDoc.to<JsonArray>();

                for (JsonObject s : slaves) {
                    JsonObject newS = slavesArr.createNestedObject();
                    newS["id"]       = s["id"] | 0;
                    newS["name"]     = s["name"] | "";
                    newS["desc"]     = s["desc"] | "";
                    newS["enable"]   = s["enable"] | 1;
                    newS["protocol"] = s["protocol"] | "MB_RTU";
                    newS["port1"]    = s["port1"] | "Serial2";
                    newS["port2"]    = s["port2"] | 0;
                    newS["port3"]    = s["port3"] | 9600;
                    newS["port4"]    = "";
                    newS["port5"]    = "-";
                    newS["port6"]    = s["port6"] | "8N1";
                    newS["response_timeout"]   = 2000;
                    newS["delay_between_poll"] = 20;
                    newS["max_block"]          = 60;
                    newS["preco_time"]         = 500;

                    // Ghi nodes cho từng slave
                    int slaveId = s["id"] | 0;
                    if (s.containsKey("nodes")) {
                        char nodePath[32];
                        snprintf(nodePath, sizeof(nodePath), "/slave_%d.json", slaveId);
                        DynamicJsonDocument nodesDoc(4096);
                        JsonArray nodesArr = nodesDoc.to<JsonArray>();
                        for (JsonObject n : s["nodes"].as<JsonArray>()) {
                            JsonObject newN = nodesArr.createNestedObject();
                            newN["id"]      = n["id"] | 0;
                            newN["name"]    = n["name"] | "";
                            newN["desc"]    = n["desc"] | "";
                            newN["addr1"]   = n["addr1"] | 0;
                            newN["addr2"]   = n["addr2"] | 0;
                            newN["addr3"]   = n["addr3"] | 0;
                            newN["addr4"]   = n["addr4"] | 0;
                            newN["type"]    = n["type"] | 0;
                            newN["deci"]    = n["deci"] | 0;
                            newN["rw"]      = n["rw"] | 0;
                            newN["form"]    = n["form"] | "";
                            newN["in_form"] = n["in_form"] | "";
                            newN["deadband"]= n["deadband"] | 0.0;
                        }
                        File nf = LittleFS.open(nodePath, "w");
                        if (nf) { serializeJson(nodesArr, nf); nf.close(); }
                    }
                }

                File sf = LittleFS.open("/slaves.json", "w");
                if (sf) { serializeJson(slavesArr, sf); sf.close(); }

                if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

                Serial.println("[MQTT] ✅ Received config from App → saved to LittleFS");
                g_reload_flag = true; // Reload Modbus config
                g_mqtt_trigger_config_publish = true; // Publish ngược để xác nhận
            }
        }
    } else {
        prepare_data_write_modbus(payload, length);
    }
}


// ============================================================================
// KẾT NỐI MQTT (gọi từ task)
// ============================================================================
static void connect_mqtt() {
    if (!mqtt_enabled) return;
    // Không kết nối MQTT nếu WiFi chưa sẵn sàng — tránh block radio
    if (!is_wifi_connected()) return;

    // Reset sạch sẽ TLS socket trước khi connect lại để tránh lỗi mbedTLS invalid record (-29184) gây Crash Core 0
    if (mqtt_port == 8883) {
        if (secureClient) {
            secureClient->stop();
            delete secureClient;
            secureClient = nullptr;
        }
        secureClient = new WiFiClientSecure();
        secureClient->setTimeout(10000);
        if (g_certificate_pem.length() > 0) {
            secureClient->setCACert(g_certificate_pem.c_str());
        }
        mqttClient.setClient(*secureClient);
    } else {
        espClient.stop();
        mqttClient.setClient(espClient);
    }

    char deviceId[64], user[64], pass[64], subTopic[128];
    strlcpy(deviceId, get_device_id().c_str(),    sizeof(deviceId));
    strlcpy(user,     get_mqtt_username().c_str(), sizeof(user));
    strlcpy(pass,     get_mqtt_password().c_str(), sizeof(pass));
    strlcpy(subTopic, get_topic_sub().c_str(),     sizeof(subTopic));

    Serial.printf("[MQTT] Connecting as '%s' to %s:%d...\n",
                  deviceId, mqtt_broker, mqtt_port);

    bool ok = mqttClient.connect(deviceId,
                                  user[0] ? user : nullptr,
                                  pass[0] ? pass : nullptr);
    if (ok) {
        Serial.println("[MQTT] ✅ Connected!");
        if (subTopic[0]) {
            if (mqttClient.subscribe(subTopic))
                Serial.printf("[MQTT] Subscribed: %s\n", subTopic);
            else
                Serial.printf("[MQTT] ❌ Subscribe failed: %s\n", subTopic);

            // Đăng ký nhận cấu hình hẹn giờ từ App
            String schedSub = String(subTopic) + "/schedule";
            if (mqttClient.subscribe(schedSub.c_str()))
                Serial.printf("[MQTT] Subscribed to schedule: %s\n", schedSub.c_str());
            else
                Serial.printf("[MQTT] ❌ Subscribe to schedule failed: %s\n", schedSub.c_str());

            // Đăng ký nhận cấu hình Slave/Node từ App
            String configSub = String(subTopic) + "/config";
            if (mqttClient.subscribe(configSub.c_str()))
                Serial.printf("[MQTT] Subscribed to config: %s\n", configSub.c_str());
            else
                Serial.printf("[MQTT] ❌ Subscribe to config failed: %s\n", configSub.c_str());
        }
        // Kích hoạt gửi lịch + config lên MQTT ngay khi kết nối
        g_mqtt_trigger_sched_publish = true;
        g_mqtt_trigger_config_publish = true;
    } else {
        int state = mqttClient.state();
        Serial.printf("[MQTT] ❌ Connect failed, state=%d\n", state);
        if (mqtt_port == 8883 && secureClient) {
            secureClient->stop();
        } else {
            espClient.stop();
        }
        switch (state) {
            case -4: Serial.println("[MQTT]  → TIMEOUT");           break;
            case -3: Serial.println("[MQTT]  → CONNECTION_LOST");   break;
            case -2: Serial.println("[MQTT]  → CONNECT_FAILED (check cert)"); break;
            case  4: Serial.println("[MQTT]  → BAD_CREDENTIALS");   break;
            case  5: Serial.println("[MQTT]  → UNAUTHORIZED");      break;
            default: break;
        }
    }
}

// ============================================================================
// BUILD JSON PAYLOAD TỪ g_appCfg
// Format: {"SlaveName":{"status":"connected","Node1":val,...}, "Slave2":{"status":"disconnected"}}
// ============================================================================
static bool build_publish_payload(char* buf, size_t buf_size) {
    size_t pos = 0;

    auto append = [&](const char* s) {
        size_t len = strlen(s);
        if (pos + len + 1 < buf_size) {
            memcpy(buf + pos, s, len);
            pos += len;
        }
    };

    buf[pos++] = '{';
    bool first_slave = true;

    if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);

    if (g_appCfg) {
        for (int pi = 0; pi < g_appCfg->port_count; pi++) {
            PortCfg& port = g_appCfg->ports[pi];
            if (!port.enable) continue;

            for (int si = 0; si < port.slave_count; si++) {
                SlaveCfg& slave = port.slaves[si];
                if (!slave.enable) continue;

                bool connected = g_slave_connected[pi][si];

                if (!first_slave) buf[pos++] = ',';
                first_slave = false;

                buf[pos++] = '"';
                append(slave.name);
                append("\":{");

                if (!connected) {
                    append("\"status\":\"disconnected\"");
                } else {
                    append("\"status\":\"connected\"");

                    for (int ni = 0; ni < slave.node_count; ni++) {
                        NodeCfg& node = slave.nodes[ni];
                        if (!node.valid) continue;

                        buf[pos++] = ',';
                        buf[pos++] = '"';
                        append(node.name);
                        buf[pos++] = '"';
                        buf[pos++] = ':';

                        char tmp[32];
                        float pub_val = isnan(node.last_pub_value) ? node.value : node.last_pub_value;

                        if (node.type == NTYPE_TEXT) {
                            buf[pos++] = '"';
                            append(node.text);
                            buf[pos++] = '"';
                        } else if (node.is_long) {
                            snprintf(tmp, sizeof(tmp), "%ld", (long)node.value_int32);
                            append(tmp);
                        } else {
                            if (node.deci == 0)
                                snprintf(tmp, sizeof(tmp), "%ld", (long)roundf(pub_val));
                            else
                                snprintf(tmp, sizeof(tmp), "%.*f", (int)node.deci, (double)pub_val);
                            append(tmp);
                        }
                    }
                }

                buf[pos++] = '}';
            }
        }
    }

    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

    bool has_data = !first_slave;
    if (!has_data) return false;

    buf[pos++] = '}';
    buf[pos]   = '\0';
    return true;
}

// ============================================================================
// MQTT TASK — chạy trên core 0
// ============================================================================
static void mqtt_task(void* pv) {
    Serial.println("[MQTT] Task started on core 0");

    const unsigned long RECONNECT_INTERVAL = 10000;
    unsigned long lastConnectAttempt = 0;
    unsigned long lastPublish        = 0;

    for (;;) {
        if (!mqtt_enabled) {
            vTaskDelay(pdMS_TO_TICKS(1000));
            continue;
        }

        // ── Bỏ qua hoàn toàn nếu WiFi STA chưa kết nối ──────────────────
        if (!is_wifi_connected()) {
            // Nếu MQTT đang connected (stale) → disconnect
            if (mqttClient.connected()) {
                mqttClient.disconnect();
                Serial.println("[MQTT] WiFi lost → disconnected MQTT");
            }
            vTaskDelay(pdMS_TO_TICKS(2000));
            continue;
        }

        // ── Tạm dừng nếu đang scan WiFi (tránh tranh chấp radio) ────────
        if (g_wifi_scanning) {
            vTaskDelay(pdMS_TO_TICKS(500));
            continue;
        }

        // ── Kết nối / reconnect ───────────────────────────────────────────
        if (!mqttClient.connected()) {
            unsigned long now = millis();
            if (now - lastConnectAttempt >= RECONNECT_INTERVAL) {
                lastConnectAttempt = now;
                connect_mqtt();
            }
        } else {
            mqttClient.loop();
        }

        // ── Publish theo chu kỳ report_interval hoặc khi có sự kiện ──────
        uint32_t interval = get_report_interval();

        bool force_publish = false;
        if (g_mqtt_trigger_publish) {
            g_mqtt_trigger_publish = false;
            force_publish = true;
            Serial.println("[MQTT] Event triggered immediate publish!");
        }

        unsigned long now = millis();
        if (mqttClient.connected() && (force_publish || (now - lastPublish >= interval))) {
            lastPublish = now;

            char pubTopic[128];
            strlcpy(pubTopic, get_topic_pub().c_str(), sizeof(pubTopic));

            if (pubTopic[0]) {
                static char payload[4096];
                if (build_publish_payload(payload, sizeof(payload))) {
                    mqttClient.publish(pubTopic, payload);
                    Serial.printf("[MQTT] Published %d bytes to %s\n", strlen(payload), pubTopic);
                } else {
                    Serial.println("[MQTT] No valid data to publish");
                }
            }
        }

        // ── Publish schedule khi có cờ trigger ───────────────────────────
        bool force_sched_publish = false;
        if (g_mqtt_trigger_sched_publish) {
            g_mqtt_trigger_sched_publish = false;
            force_sched_publish = true;
            Serial.println("[MQTT] Event triggered immediate schedule publish!");
        }

        if (mqttClient.connected() && force_sched_publish) {
            char schedTopic[128];
            snprintf(schedTopic, sizeof(schedTopic), "%s/schedule", get_topic_pub().c_str());
            if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
            File f = LittleFS.open("/schedule.json", "r");
            if (!f) {
                if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                mqttClient.publish(schedTopic, "{\"schedules\":[]}");
                Serial.printf("[MQTT] Published empty schedule to %s (file not found)\n", schedTopic);
            } else {
                String content = "";
                while (f.available()) {
                    content += (char)f.read();
                }
                f.close();
                if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                mqttClient.publish(schedTopic, content.c_str());
                Serial.printf("[MQTT] Published %d bytes of schedule to %s\n", content.length(), schedTopic);
            }
        }

        // ── Publish config Slave/Node khi có cờ trigger ──────────────────
        bool force_config_publish = false;
        if (g_mqtt_trigger_config_publish) {
            g_mqtt_trigger_config_publish = false;
            force_config_publish = true;
            Serial.println("[MQTT] Event triggered config publish!");
        }

        if (mqttClient.connected() && force_config_publish) {
            char configTopic[128];
            snprintf(configTopic, sizeof(configTopic), "%s/config", get_topic_pub().c_str());

            if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);

            // Build JSON từ g_appCfg (runtime) — CÙNG SOURCE với data publish
            DynamicJsonDocument cfgDoc(8192);
            JsonArray slavesArr = cfgDoc.createNestedArray("slaves");

            if (g_appCfg) {
                for (int pi = 0; pi < g_appCfg->port_count; pi++) {
                    PortCfg& port = g_appCfg->ports[pi];
                    if (!port.enable) continue;

                    for (int si = 0; si < port.slave_count; si++) {
                        SlaveCfg& slave = port.slaves[si];
                        if (!slave.enable) continue;

                        JsonObject outS = slavesArr.createNestedObject();
                        outS["id"]       = slave.id;
                        outS["name"]     = slave.name;  // Cùng tên với data publish!
                        outS["desc"]     = slave.desc;
                        outS["enable"]   = 1;
                        outS["protocol"] = port.protocol == PROTO_MB_TCP ? "MB_TCP" : "MB_RTU";

                        JsonArray nodesArr = outS.createNestedArray("nodes");
                        for (int ni = 0; ni < slave.node_count; ni++) {
                            NodeCfg& node = slave.nodes[ni];
                            if (!node.valid) continue;

                            JsonObject outN = nodesArr.createNestedObject();
                            outN["id"]   = node.id;
                            outN["name"] = node.name;  // Cùng tên với data publish!
                            outN["desc"] = node.desc;
                            outN["type"] = (int)node.type;
                            outN["deci"] = node.deci;
                            outN["rw"]   = node.rw;
                        }
                    }
                }
            }

            if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

            String configPayload;
            serializeJson(cfgDoc, configPayload);
            mqttClient.publish(configTopic, configPayload.c_str());
            Serial.printf("[MQTT] Published %d bytes of config to %s\n", configPayload.length(), configTopic);
        }

        // ── Publish feedback ghi (success/fail) ngay lập tức ─────────────
        if (mqttClient.connected() && mqttFeedbackQueue) {
            char fb[128];
            if (xQueueReceive(mqttFeedbackQueue, fb, 0) == pdPASS) {
                char pubTopic[128];
                strlcpy(pubTopic, get_topic_pub().c_str(), sizeof(pubTopic));
                if (pubTopic[0]) {
                    mqttClient.publish(pubTopic, fb);
                    Serial.printf("[MQTT] Feedback → %s\n", fb);
                }
            }
        }

        // ── Publish alert từ linkage engine ──────────────────────────────
        if (mqttClient.connected() && mqttAlertQueue) {
            AlertMsg am;
            if (xQueueReceive(mqttAlertQueue, &am, 0) == pdPASS) {
                if (am.topic[0]) {
                    mqttClient.publish(am.topic, am.payload);
                    Serial.printf("[MQTT] Alert → %s: %s\n", am.topic, am.payload);
                }
            }
        }

        vTaskDelay(pdMS_TO_TICKS(50));
    }
}

// ============================================================================
// INIT MQTT SERVER
// ============================================================================
static bool mqtt_task_started = false;

void init_mqtt_server() {
    if (mqtt_task_started) {
        Serial.println("[MQTT] Already initialized, skipping");
        return;
    }

    set_mqtt_enabled(get_mqtt_enabled());

    if (!mqttAlertQueue)
        mqttAlertQueue = xQueueCreate(8, sizeof(AlertMsg));

    String broker = get_mqtt_broker();
    int    port   = get_mqtt_port();

    if (broker.length() == 0) {
        Serial.println("[MQTT] No broker configured, task will retry");
    }

    strlcpy(mqtt_broker, broker.c_str(), sizeof(mqtt_broker));
    mqtt_port = (uint16_t)port;

    bool certLoaded = load_certificate_from_nvs();

    if (mqtt_port == 8883) {
        Serial.println("[MQTT] TLS mode");
        if (secureClient) delete secureClient;
        secureClient = new WiFiClientSecure();
        secureClient->setTimeout(10000);
        if (certLoaded) {
            secureClient->setCACert(g_certificate_pem.c_str());
            Serial.println("[MQTT] ✅ Certificate applied");
        } else {
            Serial.println("[MQTT] ⚠️ No cert — TLS will fail");
        }
        mqttClient.setClient(*secureClient);
    } else {
        mqttClient.setClient(espClient);
        Serial.println("[MQTT] TCP mode (no TLS)");
    }

    mqttClient.setServer(mqtt_broker, mqtt_port);
    mqttClient.setCallback(mqtt_callback);
    mqttClient.setKeepAlive((uint16_t)get_mqtt_keepalive());
    mqttClient.setBufferSize(4096);

    mqtt_task_started = true;
    xTaskCreatePinnedToCore(mqtt_task, "TaskMQTT", 16384, nullptr, 3, nullptr, 0);
    Serial.println("[MQTT] Task started on core 0");
}

// ============================================================================
// UTILITIES
// ============================================================================
bool is_mqtt_connected() {
    if (!mqtt_enabled) return false;
    return mqttClient.connected();
}

void set_mqtt_enabled(bool enabled) {
    mqtt_enabled = enabled;
    if (!enabled && mqttClient.connected()) {
        mqttClient.disconnect();
        Serial.println("[MQTT] Disabled, disconnected");
    }
}