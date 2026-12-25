#include "web_server.h"
#include <AsyncTCP.h>
#include <ESPAsyncWebServer.h>
#include <LittleFS.h>
#include <WiFi.h>
#include <ArduinoJson.h>
#include "common.h"
#include "config_types.h"
#include "config_loader.h"
#include "modbus_config.h"
#include "linkage_engine.h"
#include "schedule_engine.h"
#include "mqtt_server.h"
#include "rtc_manager.h"

static inline void trigger_reload() {
    g_reload_flag = true;
    Serial.println("[WEB] Reload flag set → Modbus task will reload config");
}

#define WEB_USERNAME "admin"
#define WEB_PASSWORD "admin123"

static AsyncWebServer server(80);
static unsigned long startTime = 0;
volatile bool g_wifi_scanning = false;

// ============================================================================
// BASE64 ENCODE/DECODE
// ============================================================================
static String base64_encode(const String& input) {
    static const char* b64 = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    String output = "";
    int i = 0;
    unsigned char char_array_3[3];
    unsigned char char_array_4[4];
    int in_len = input.length();
    int idx = 0;

    while (in_len--) {
        char_array_3[i++] = input.charAt(idx++);
        if (i == 3) {
            char_array_4[0] = (char_array_3[0] & 0xfc) >> 2;
            char_array_4[1] = ((char_array_3[0] & 0x03) << 4) + ((char_array_3[1] & 0xf0) >> 4);
            char_array_4[2] = ((char_array_3[1] & 0x0f) << 2) + ((char_array_3[2] & 0xc0) >> 6);
            char_array_4[3] = char_array_3[2] & 0x3f;
            for (i = 0; i < 4; i++)
                output += b64[char_array_4[i]];
            i = 0;
        }
    }

    if (i) {
        for (int j = i; j < 3; j++)
            char_array_3[j] = '\0';
        char_array_4[0] = (char_array_3[0] & 0xfc) >> 2;
        char_array_4[1] = ((char_array_3[0] & 0x03) << 4) + ((char_array_3[1] & 0xf0) >> 4);
        char_array_4[2] = ((char_array_3[1] & 0x0f) << 2) + ((char_array_3[2] & 0xc0) >> 6);
        for (int j = 0; j < i + 1; j++)
            output += b64[char_array_4[j]];
        while (i++ < 3)
            output += '=';
    }

    return output;
}

static String base64_decode(const String& base64_str) {
    int input_len = base64_str.length();
    if (input_len == 0) return "";

    const char* input = base64_str.c_str();
    int output_len = (input_len * 3) / 4 + 1;
    unsigned char* output = (unsigned char*)malloc(output_len + 1);
    if (!output) return "";

    int decoded_len = 0;
    uint32_t chunk = 0;
    int chunk_len = 0;

    for (int i = 0; i < input_len && decoded_len < output_len; i++) {
        char c = input[i];
        uint8_t val = 0;

        if (c >= 'A' && c <= 'Z') val = c - 'A';
        else if (c >= 'a' && c <= 'z') val = c - 'a' + 26;
        else if (c >= '0' && c <= '9') val = c - '0' + 52;
        else if (c == '+') val = 62;
        else if (c == '/') val = 63;
        else if (c == '=') break;
        else continue;

        chunk = (chunk << 6) | val;
        chunk_len++;

        if (chunk_len == 4) {
            output[decoded_len++] = (chunk >> 16) & 0xFF;
            output[decoded_len++] = (chunk >> 8) & 0xFF;
            output[decoded_len++] = chunk & 0xFF;
            chunk = 0;
            chunk_len = 0;
        }
    }

    if (chunk_len > 1) {
        output[decoded_len++] = (chunk >> 16) & 0xFF;
        if (chunk_len > 2)
            output[decoded_len++] = (chunk >> 8) & 0xFF;
    }

    output[decoded_len] = '\0';
    String result = (char*)output;
    free(output);
    return result;
}

// ============================================================================
// AUTHENTICATION
// ============================================================================
static bool is_authenticated(AsyncWebServerRequest *request) {
    if (request->authenticate(WEB_USERNAME, WEB_PASSWORD))
        return true;
    request->requestAuthentication();
    return false;
}

static bool get_param_value(AsyncWebServerRequest* request, const char* name, String& out, bool fromBody = false) {
    if (!request->hasParam(name, fromBody)) return false;
    out = request->getParam(name, fromBody)->value();
    return true;
}

static bool get_param_any(AsyncWebServerRequest* request, const char* name, String& out) {
    if (get_param_value(request, name, out)) return true;
    return get_param_value(request, name, out, true);
}

// ============================================================================
// UTILITIES
// ============================================================================
static String getUptimeString() {
    unsigned long seconds = millis() / 1000;
    unsigned long days    = seconds / 86400;
    unsigned long hours   = (seconds % 86400) / 3600;
    unsigned long minutes = (seconds % 3600) / 60;
    unsigned long secs    = seconds % 60;
    if (days > 0) return String(days) + "d " + String(hours) + "h " + String(minutes) + "m";
    return String(hours) + "h " + String(minutes) + "m " + String(secs) + "s";
}

static String getSystemTimeString() {
    return rtc_get_time_string();
}

// ============================================================================
// API: DASHBOARD
// ============================================================================
static void get_dashboard_data(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    StaticJsonDocument<2048> doc;

    doc["deviceName"]    = "IoT Gateway";
    doc["macAddr"]       = WiFi.macAddress();
    doc["freeHeap"]      = ESP.getFreeHeap() / 1024;
    doc["uptime"]        = getUptimeString();
    doc["firmware"]      = "v1.0.3";
    doc["serialNum"]     = "GW_" + WiFi.macAddress();
    doc["systemTime"]    = getSystemTimeString();
    doc["cachePending"]  = 0;
    doc["apClientCount"] = WiFi.softAPgetStationNum();

    bool wifiConnected = (WiFi.status() == WL_CONNECTED);
    doc["wifi"] = wifiConnected;

    if (wifiConnected) {
        doc["wifiSsid"]    = WiFi.SSID();
        doc["wifiIp"]      = WiFi.localIP().toString();
        doc["wifiGateway"] = WiFi.gatewayIP().toString();
        doc["wifiSubnet"]  = WiFi.subnetMask().toString();
        doc["wifiDns"]     = WiFi.dnsIP().toString();
        doc["wifiRssi"]    = WiFi.RSSI();
    } else {
        doc["wifiSsid"]    = "";
        doc["wifiIp"]      = "";
        doc["wifiGateway"] = "";
        doc["wifiSubnet"]  = "";
        doc["wifiDns"]     = "";
        doc["wifiRssi"]    = 0;
    }

    doc["apSsid"]    = WiFi.softAPSSID();
    doc["apIp"]      = WiFi.softAPIP().toString();
    doc["apGateway"] = WiFi.softAPIP().toString();
    doc["apSubnet"]  = WiFi.softAPSubnetMask().toString();

    doc["ethStatus"]  = false;
    doc["ethIp"]      = "";
    doc["ethGateway"] = "";
    doc["ethSubnet"]  = "";
    doc["ethDns"]     = "";

    doc["mqtt1Status"]   = is_mqtt_connected();
    doc["mqtt1Host"]     = get_mqtt_broker();
    doc["mqtt1Port"]     = get_mqtt_port();
    doc["mqtt1ClientId"] = get_device_id();

    doc["mqtt2Status"]   = false;
    doc["mqtt2Host"]     = "";
    doc["mqtt2Port"]     = 0;
    doc["mqtt2ClientId"] = "";

    AsyncResponseStream* resp = request->beginResponseStream("application/json");
    resp->addHeader("Connection", "close");
    serializeJson(doc, *resp);
    request->send(resp);
}

// ============================================================================
// API: SCAN WIFI — dừng STA reconnect trước khi scan, reconnect sau khi xong
// ============================================================================
static unsigned long s_scan_start_ms = 0;
static bool s_sta_was_connected = false;

static void scan_wifi_reconnect_sta() {
    // Sau khi scan xong → kết nối lại STA nếu có SSID đã lưu
    String savedSsid = get_wifi_ssid();
    if (savedSsid.length() > 0) {
        WiFi.begin(savedSsid.c_str(), get_wifi_password().c_str());
        Serial.println("[WiFi] Scan done → reconnecting STA");
    }
}

static void scan_wifi(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    int n = WiFi.scanComplete();

    // ── Chưa có scan nào → chuẩn bị và bắt đầu ─────────────────────────
    if (n == -2) {
        g_wifi_scanning = true;
        s_scan_start_ms = millis();
        s_sta_was_connected = (WiFi.status() == WL_CONNECTED);

        // ★ QUAN TRỌNG: Dừng STA auto-reconnect trước khi scan
        // Nếu STA đang cố reconnect ở background → radio bận → scan fail
        if (!s_sta_was_connected) {
            WiFi.disconnect(false);   // false = giữ STA interface sống, chỉ dừng reconnect
            delay(100);               // Cho WiFi driver ổn định
            Serial.println("[WiFi] STA disconnected → stopped auto-reconnect for scan");
        }

        WiFi.scanDelete();           // Dọn kết quả cũ
        int16_t ret = WiFi.scanNetworks(true, false, false, 300);  // async, không hidden, active, 300ms/channel
        Serial.printf("[WiFi] Scan started (ret=%d)\n", ret);

        request->send(200, "application/json", "{\"status\":\"scanning\"}");
        return;
    }

    // ── Đang scan → kiểm tra timeout 10 giây ────────────────────────────
    if (n == -1) {
        unsigned long elapsed = millis() - s_scan_start_ms;
        if (elapsed > 10000) {
            // Scan bị stuck → hủy, reconnect, báo lỗi
            WiFi.scanDelete();
            g_wifi_scanning = false;
            s_scan_start_ms = 0;
            scan_wifi_reconnect_sta();
            Serial.println("[WiFi] Scan timeout!");
            request->send(200, "application/json", "{\"status\":\"timeout\"}");
            return;
        }
        request->send(200, "application/json", "{\"status\":\"scanning\"}");
        return;
    }

    // ── n >= 0: scan xong, trả kết quả ──────────────────────────────────
    g_wifi_scanning = false;
    s_scan_start_ms = 0;

    Serial.printf("[WiFi] Scan complete: %d networks found\n", n);

    AsyncResponseStream* resp = request->beginResponseStream("application/json");
    resp->print("[");
    for (int i = 0; i < n; ++i) {
        if (i > 0) resp->print(",");
        char entry[160];
        String ssid = WiFi.SSID(i);
        ssid.replace("\"", "\\\"");
        snprintf(entry, sizeof(entry), "{\"ssid\":\"%s\",\"rssi\":%d,\"enc\":%d}",
                 ssid.c_str(), WiFi.RSSI(i),
                 (int)(WiFi.encryptionType(i) != WIFI_AUTH_OPEN));
        resp->print(entry);
    }
    resp->print("]");
    WiFi.scanDelete();
    request->send(resp);

    // ★ Reconnect STA sau khi trả kết quả
    if (!s_sta_was_connected) {
        scan_wifi_reconnect_sta();
    }
}

// ============================================================================
// API: GET WIFI CONFIG
// ============================================================================
static void get_wifi_config(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;
    char buf[256];
    snprintf(buf, sizeof(buf),
        "{\"staSsid\":\"%s\",\"staPassword\":\"%s\"}",
        get_wifi_ssid().c_str(), get_wifi_password().c_str());
    request->send(200, "application/json", buf);
}

// ============================================================================
// API: GET AP CONFIG
// ============================================================================
static void get_ap_config(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;
    char buf[256];
    snprintf(buf, sizeof(buf),
        "{\"apSsid\":\"%s\",\"apPassword\":\"%s\",\"apIp\":\"%s\"}",
        get_ap_ssid().c_str(), get_ap_password().c_str(), get_ap_ip().c_str());
    request->send(200, "application/json", buf);
}

// ============================================================================
// API: SAVE WIFI CONFIG
// ============================================================================
static void save_wifi_config_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String ssid, password;
    if (!get_param_value(request, "ssid", ssid) || !get_param_value(request, "password", password)) {
        request->send(400, "application/json", "{\"success\":false,\"message\":\"Missing SSID or password\"}");
        return;
    }
    if (ssid.length() == 0) {
        request->send(400, "application/json", "{\"success\":false,\"message\":\"SSID cannot be empty\"}");
        return;
    }

    save_wifi_config(ssid.c_str(), password.c_str());
    mark_configured();

    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"WiFi config saved successfully! Please reboot to apply.\"}");
}

// ============================================================================
// API: SAVE AP CONFIG
// ============================================================================
static void save_ap_config_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String ssid, password, ip;
    if (!get_param_value(request, "ssid", ssid))     ssid     = get_ap_ssid();
    if (!get_param_value(request, "password", password)) password = get_ap_password();
    if (!get_param_value(request, "ip", ip))         ip       = get_ap_ip();

    if (password.length() < 8) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Password must be at least 8 characters\"}");
        return;
    }

    save_ap_config(ssid.c_str(), password.c_str(), ip.c_str());
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"AP config saved successfully! Please reboot to apply.\"}");
}

// ============================================================================
// API: REBOOT
// ============================================================================
static void reboot_device(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;
    request->send(200, "text/plain", "OK");
    delay(100);
    ESP.restart();
}

// ============================================================================
// API: GET MQTT CONFIG
// ============================================================================
static void get_mqtt_config_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    StaticJsonDocument<1024> doc;
    doc["enabled"]       = get_mqtt_enabled();
    doc["broker"]        = get_mqtt_broker();
    doc["port"]          = get_mqtt_port();
    doc["client_id"]     = get_device_id();
    doc["keepalive"]     = get_mqtt_keepalive();
    doc["reconnect"]     = get_mqtt_reconnect();
    doc["username"]      = get_mqtt_username();
    doc["password"]      = get_mqtt_password();
    doc["pub_topic"]     = get_topic_pub();
    doc["sub_topic"]     = get_topic_sub();
    doc["pub_qos"]       = get_mqtt_pub_qos();
    doc["sub_qos"]       = get_mqtt_sub_qos();
    doc["has_cert"]      = has_mqtt_ca_cert();
    doc["cert_filename"] = get_mqtt_cert_filename();

    AsyncResponseStream* resp = request->beginResponseStream("application/json");
    serializeJson(doc, *resp);
    request->send(resp);
}

// ============================================================================
// API: SAVE MQTT CONFIG
// ============================================================================
static void save_mqtt_config_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String broker, portStr, client_id, keepaliveStr, reconnectStr;
    String pub_topic, sub_topic, pub_qosStr, sub_qosStr;
    String enabledStr, useAuthStr, username, password;

    if (get_param_value(request, "broker", broker)) {
        if (!get_param_value(request, "port",       portStr)      ||
            !get_param_value(request, "client_id",  client_id)    ||
            !get_param_value(request, "keepalive",  keepaliveStr) ||
            !get_param_value(request, "reconnect",  reconnectStr) ||
            !get_param_value(request, "pub_topic",  pub_topic)    ||
            !get_param_value(request, "sub_topic",  sub_topic)    ||
            !get_param_value(request, "pub_qos",    pub_qosStr)   ||
            !get_param_value(request, "sub_qos",    sub_qosStr)   ||
            !get_param_value(request, "enabled",    enabledStr)   ||
            !get_param_value(request, "use_auth",   useAuthStr)) {
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"Missing MQTT parameters\"}");
            return;
        }

        int  port      = portStr.toInt();
        int  keepalive = keepaliveStr.toInt();
        int  reconnect = reconnectStr.toInt();
        int  pub_qos   = pub_qosStr.toInt();
        int  sub_qos   = sub_qosStr.toInt();
        bool use_auth  = (useAuthStr == "true");
        bool enabled   = (enabledStr == "true");

        if (use_auth) {
            if (!get_param_value(request, "username", username)) username = "";
            if (!get_param_value(request, "password", password)) password = "";
        }

        Serial.printf("  username: '%s'\n", username.c_str());
        Serial.printf("  password length: %d\n", password.length());
        Serial.printf("  pub_topic: %s\n", pub_topic.c_str());
        Serial.printf("  sub_topic: %s\n", sub_topic.c_str());

        save_mqtt_config(broker.c_str(), port, username.c_str(), password.c_str(),
                         client_id.c_str(), pub_topic.c_str(), sub_topic.c_str());
        save_mqtt_options(enabled, keepalive, reconnect, pub_qos, sub_qos);
        mark_configured();

        request->send(200, "application/json",
            "{\"success\":true,\"message\":\"MQTT config saved successfully! Please reboot to apply.\"}");
    } else {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing broker parameter\"}");
    }
}

// ============================================================================
// API: UPLOAD CERTIFICATE
// ============================================================================
static void upload_certificate_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String filename, content;
    if (get_param_value(request, "filename", filename, true) &&
        get_param_value(request, "content",  content,  true)) {

        if (content.length() < 100) {
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"File too small or invalid\"}");
            return;
        }
        if (content.indexOf("-----BEGIN CERTIFICATE-----") == -1) {
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"Not a valid PEM certificate\"}");
            return;
        }
        if (!save_mqtt_ca_cert(filename.c_str(), content.c_str())) {
            request->send(500, "application/json",
                "{\"success\":false,\"message\":\"Failed to save certificate\"}");
            return;
        }

        Serial.println("[WEB] ✅ Certificate saved!");
        request->send(200, "application/json",
            "{\"success\":true,\"message\":\"Certificate saved! Please reboot.\"}");
        return;
    }

    request->send(400, "application/json",
        "{\"success\":false,\"message\":\"Missing filename or content\"}");
}

// ============================================================================
// API: CHECK CERTIFICATE
// ============================================================================
static void check_certificate_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    bool   hasCert  = has_mqtt_ca_cert();
    String filename = get_mqtt_cert_filename();

    String response = "{\"hasCert\":" + String(hasCert ? "true" : "false") +
                      ",\"filename\":\"" + filename + "\"}";
    request->send(200, "application/json", response);
}

// ============================================================================
// API: DELETE CERTIFICATE
// ============================================================================
static void delete_certificate_api(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;
    delete_mqtt_ca_cert();
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Certificate deleted successfully!\"}");
}

// ============================================================================
// API: AUTH TEST
// ============================================================================
static void auth_test(AsyncWebServerRequest *request) {
    if (request->authenticate(WEB_USERNAME, WEB_PASSWORD))
        request->send(200);
    else
        request->send(401);
}

// ============================================================================
// API: GET SLAVES
// ============================================================================
static void get_slaves(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    if (!LittleFS.exists("/slaves.json")) {
        request->send(200, "application/json", "[]");
        return;
    }
    AsyncWebServerResponse *response = request->beginResponse(LittleFS, "/slaves.json", "application/json");
    response->addHeader("Connection", "close");
    request->send(response);
}

// ============================================================================
// API: ADD SLAVE
// ============================================================================
static void add_slave(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String name, desc, protocol, port1, port2Str, port3Str, port6, enableStr;
    if (!get_param_any(request, "name",     name)     ||
        !get_param_any(request, "protocol", protocol) ||
        !get_param_any(request, "port2",    port2Str) ||
        !get_param_any(request, "port3",    port3Str) ||
        !get_param_any(request, "enable",   enableStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing slave parameters\"}");
        return;
    }
    get_param_any(request, "desc",  desc);
    get_param_any(request, "port1", port1);
    get_param_any(request, "port6", port6);

    int port2  = port2Str.toInt();
    int port3  = port3Str.toInt();
    int enable = enableStr.toInt();

    File file = LittleFS.open("/slaves.json", "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray slaves = doc.as<JsonArray>();

    if ((int)slaves.size() >= MAX_SLAVES_PER_PORT) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Maximum " + String(MAX_SLAVES_PER_PORT) + " slaves allowed\"}");
        return;
    }

    int newId = 1;
    for (JsonObject s : slaves) {
        int id = s["id"] | 0;
        if (id >= newId) newId = id + 1;
    }

    JsonObject newSlave            = slaves.createNestedObject();
    newSlave["id"]                 = newId;
    newSlave["name"]               = name;
    newSlave["desc"]               = desc;
    newSlave["enable"]             = enable;
    newSlave["protocol"]           = protocol;
    newSlave["port1"]              = port1.length() ? port1 : "Serial2";
    newSlave["port2"]              = port2;  // RTU: slave_id | TCP: port
    newSlave["port3"]              = port3;  // RTU: baudrate | TCP: slave_id
    newSlave["port4"]              = "";
    newSlave["port5"]              = "-";
    newSlave["port6"]              = port6.length() ? port6 : "8N1";
    newSlave["response_timeout"]   = 2000;
    newSlave["delay_between_poll"] = 20;
    newSlave["max_block"]          = 60;
    newSlave["preco_time"]         = 500;

    file = LittleFS.open("/slaves.json", "w");
    serializeJson(slaves, file);
    file.close();

    char nodePath[32];
    snprintf(nodePath, sizeof(nodePath), "/slave_%d.json", newId);
    File nodeFile = LittleFS.open(nodePath, "w");
    nodeFile.print("[]");
    nodeFile.close();

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Slave added successfully\",\"id\":" + String(newId) + "}");
}

// ============================================================================
// API: UPDATE SLAVE
// ============================================================================
static void update_slave(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String idStr, name, desc, protocol, port1, port2Str, port3Str, port6, enableStr;
    if (!get_param_any(request, "id",       idStr)    ||
        !get_param_any(request, "name",     name)     ||
        !get_param_any(request, "protocol", protocol) ||
        !get_param_any(request, "port2",    port2Str) ||
        !get_param_any(request, "port3",    port3Str) ||
        !get_param_any(request, "enable",   enableStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing slave parameters\"}");
        return;
    }
    get_param_any(request, "desc",  desc);
    get_param_any(request, "port1", port1);
    get_param_any(request, "port6", port6);

    int id     = idStr.toInt();
    int port2  = port2Str.toInt();
    int port3  = port3Str.toInt();
    int enable = enableStr.toInt();

    File file = LittleFS.open("/slaves.json", "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray slaves = doc.as<JsonArray>();
    bool found = false;
    for (JsonObject slave : slaves) {
        if (slave["id"] == id) {
            slave["name"]     = name;
            slave["desc"]     = desc;
            slave["enable"]   = enable;
            slave["protocol"] = protocol;
            slave["port1"]    = port1.length() ? port1 : "Serial2";
            slave["port2"]    = port2;
            slave["port3"]    = port3;
            slave["port6"]    = port6.length() ? port6 : "8N1";
            found = true;
            break;
        }
    }

    if (!found) {
        request->send(404, "application/json",
            "{\"success\":false,\"message\":\"Slave not found\"}");
        return;
    }

    file = LittleFS.open("/slaves.json", "w");
    serializeJson(slaves, file);
    file.close();

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Slave updated successfully\"}");
}

// ============================================================================
// API: DELETE SLAVE
// ============================================================================
static void delete_slave(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String idStr;
    if (!get_param_any(request, "id", idStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing slave id\"}");
        return;
    }
    int id = idStr.toInt();

    File file = LittleFS.open("/slaves.json", "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray slaves = doc.as<JsonArray>();
    for (int i = 0; i < (int)slaves.size(); i++) {
        if (slaves[i]["id"] == id) { slaves.remove(i); break; }
    }

    file = LittleFS.open("/slaves.json", "w");
    serializeJson(slaves, file);
    file.close();

    char nodePath[32];
    snprintf(nodePath, sizeof(nodePath), "/slave_%d.json", id);
    LittleFS.remove(nodePath);

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Slave deleted successfully\"}");
}

// ============================================================================
// API: GET NODES
// ============================================================================
static void get_nodes(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String slaveIdStr;
    if (!get_param_any(request, "slaveId", slaveIdStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing slaveId\"}");
        return;
    }

    char path[32];
    snprintf(path, sizeof(path), "/slave_%d.json", slaveIdStr.toInt());

    if (!LittleFS.exists(path)) {
        request->send(200, "application/json", "[]");
        return;
    }
    AsyncWebServerResponse *response = request->beginResponse(LittleFS, path, "application/json");
    response->addHeader("Connection", "close");
    request->send(response);
}

// ============================================================================
// API: ADD NODE
// ============================================================================
static void add_node(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String slaveIdStr, name, desc, addr1Str, addr2Str, addr3Str, addr4Str;
    String typeStr, deciStr, rwStr, form, in_form;

    if (!get_param_any(request, "slaveId", slaveIdStr) ||
        !get_param_any(request, "name",    name)       ||
        !get_param_any(request, "addr1",   addr1Str)   ||
        !get_param_any(request, "addr2",   addr2Str)   ||
        !get_param_any(request, "addr3",   addr3Str)   ||
        !get_param_any(request, "addr4",   addr4Str)   ||
        !get_param_any(request, "type",    typeStr)    ||
        !get_param_any(request, "deci",    deciStr)    ||
        !get_param_any(request, "rw",      rwStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing node parameters\"}");
        return;
    }
    get_param_any(request, "desc",    desc);
    get_param_any(request, "form",    form);
    get_param_any(request, "in_form", in_form);

    int   slaveId = slaveIdStr.toInt();
    int   addr1   = addr1Str.toInt();
    int   addr2   = addr2Str.toInt();
    int   addr3   = addr3Str.toInt();
    int   addr4   = addr4Str.toInt();
    int   type    = typeStr.toInt();
    int   deci    = deciStr.toInt();
    int   rw      = rwStr.toInt();
    float deadband = 0.0f;
    String deadbandStr;
    if (get_param_any(request, "deadband", deadbandStr)) deadband = deadbandStr.toFloat();

    char path[32];
    snprintf(path, sizeof(path), "/slave_%d.json", slaveId);

    File file = LittleFS.open(path, "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray nodes = doc.as<JsonArray>();
    int newId = 1;
    for (JsonObject n : nodes) {
        int id = n["id"] | 0;
        if (id >= newId) newId = id + 1;
    }

    JsonObject newNode    = nodes.createNestedObject();
    newNode["id"]         = newId;
    newNode["name"]       = name;
    newNode["desc"]       = desc;
    newNode["addr1"]      = addr1;
    newNode["addr2"]      = addr2;
    newNode["addr3"]      = addr3;
    newNode["addr4"]      = addr4;
    newNode["type"]       = type;
    newNode["deci"]       = deci;
    newNode["rw"]         = rw;
    newNode["form"]       = form;
    newNode["in_form"]    = in_form;
    newNode["deadband"]   = deadband;

    file = LittleFS.open(path, "w");
    serializeJson(nodes, file);
    file.close();

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Node added successfully\",\"id\":" + String(newId) + "}");
}

// ============================================================================
// API: UPDATE NODE
// ============================================================================
static void update_node(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String slaveIdStr, nodeNameOld, name, desc, addr1Str, addr2Str, addr3Str, addr4Str;
    String typeStr, deciStr, rwStr, form, in_form;

    if (!get_param_any(request, "slaveId",  slaveIdStr)  ||
        !get_param_any(request, "nodeName", nodeNameOld) ||
        !get_param_any(request, "name",     name)        ||
        !get_param_any(request, "addr1",    addr1Str)    ||
        !get_param_any(request, "addr2",    addr2Str)    ||
        !get_param_any(request, "addr3",    addr3Str)    ||
        !get_param_any(request, "addr4",    addr4Str)    ||
        !get_param_any(request, "type",     typeStr)     ||
        !get_param_any(request, "deci",     deciStr)     ||
        !get_param_any(request, "rw",       rwStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing node parameters\"}");
        return;
    }
    get_param_any(request, "desc",    desc);
    get_param_any(request, "form",    form);
    get_param_any(request, "in_form", in_form);

    int   slaveId  = slaveIdStr.toInt();
    int   addr1    = addr1Str.toInt();
    int   addr2    = addr2Str.toInt();
    int   addr3    = addr3Str.toInt();
    int   addr4    = addr4Str.toInt();
    int   type     = typeStr.toInt();
    int   deci     = deciStr.toInt();
    int   rw       = rwStr.toInt();
    float deadband = 0.0f;
    String deadbandStr;
    if (get_param_any(request, "deadband", deadbandStr)) deadband = deadbandStr.toFloat();

    char path[32];
    snprintf(path, sizeof(path), "/slave_%d.json", slaveId);

    File file = LittleFS.open(path, "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray nodes = doc.as<JsonArray>();
    bool found = false;
    for (JsonObject node : nodes) {
        if (strcmp(node["name"] | "", nodeNameOld.c_str()) == 0) {
            node["name"]     = name;
            node["desc"]     = desc;
            node["addr1"]    = addr1;
            node["addr2"]    = addr2;
            node["addr3"]    = addr3;
            node["addr4"]    = addr4;
            node["type"]     = type;
            node["deci"]     = deci;
            node["rw"]       = rw;
            node["form"]     = form;
            node["in_form"]  = in_form;
            node["deadband"] = deadband;
            found = true;
            break;
        }
    }

    if (!found) {
        request->send(404, "application/json",
            "{\"success\":false,\"message\":\"Node not found\"}");
        return;
    }

    file = LittleFS.open(path, "w");
    serializeJson(nodes, file);
    file.close();

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Node updated successfully\"}");
}

// ============================================================================
// API: DELETE NODE
// ============================================================================
static void delete_node(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String slaveIdStr, nodeIdStr;
    if (!get_param_any(request, "slaveId", slaveIdStr) ||
        !get_param_any(request, "nodeId",  nodeIdStr)) {
        request->send(400, "application/json",
            "{\"success\":false,\"message\":\"Missing slaveId or nodeId\"}");
        return;
    }

    int slaveId = slaveIdStr.toInt();
    int nodeId  = nodeIdStr.toInt();

    char path[32];
    snprintf(path, sizeof(path), "/slave_%d.json", slaveId);

    File file = LittleFS.open(path, "r");
    StaticJsonDocument<4096> doc;
    if (file) { deserializeJson(doc, file); file.close(); }

    JsonArray nodes = doc.as<JsonArray>();
    for (int i = 0; i < (int)nodes.size(); i++) {
        if (nodes[i]["id"] == nodeId) { nodes.remove(i); break; }
    }

    file = LittleFS.open(path, "w");
    serializeJson(nodes, file);
    file.close();

    trigger_reload();
    g_mqtt_trigger_config_publish = true;
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Node deleted successfully\"}");
}

// ============================================================================
// API: GET SLAVE LIVE VALUES
// ============================================================================
static void get_slave_values(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;

    String slaveIdStr;
    bool filterSlave = get_param_any(request, "slaveId", slaveIdStr);
    int  filterId    = filterSlave ? slaveIdStr.toInt() : -1;

    DynamicJsonDocument doc(4096);
    JsonArray slavesArr = doc.createNestedArray("slaves");

    bool taken = false;
    if (g_cfg_mutex) {
        taken = (xSemaphoreTake(g_cfg_mutex, pdMS_TO_TICKS(150)) == pdTRUE);
    }

    if (taken) {
        if (g_appCfg) {
            for (int pi = 0; pi < g_appCfg->port_count; pi++) {
                PortCfg& port = g_appCfg->ports[pi];
                for (int si = 0; si < port.slave_count; si++) {
                    SlaveCfg& slave = port.slaves[si];
                    if (filterSlave && slave.id != filterId) continue;

                    JsonObject s = slavesArr.createNestedObject();
                    s["id"]          = slave.id;
                    s["name"]        = slave.name;
                    s["enable"]      = slave.enable;
                    s["connected"]   = g_slave_connected[pi][si];
                    s["error_count"] = get_slave_error_count(pi, si);
                    s["read_count"]  = get_slave_read_count(pi, si);

                    JsonArray nodes = s.createNestedArray("nodes");
                    for (int ni = 0; ni < slave.node_count; ni++) {
                        NodeCfg& node = slave.nodes[ni];
                        JsonObject n  = nodes.createNestedObject();
                        n["id"]    = node.id;
                        n["name"]  = node.name;
                        n["valid"] = node.valid;
                        n["rw"]    = node.rw;
                        n["type"]  = node.type;
                        n["deci"]  = node.deci;
                        if (node.type == NTYPE_TEXT)
                            n["value"] = node.text;
                        else if (node.is_long)
                            n["value"] = node.value_int32;
                        else
                            n["value"] = node.value;
                    }
                }
            }
        }
        xSemaphoreGive(g_cfg_mutex);
    }

    AsyncResponseStream* resp = request->beginResponseStream("application/json");
    resp->addHeader("Connection", "close");
    serializeJson(doc, *resp);
    request->send(resp);
}

// ============================================================================
// API: RELOAD CONFIG
// ============================================================================
static void reload_config(AsyncWebServerRequest *request) {
    if (!is_authenticated(request)) return;
    trigger_reload();
    request->send(200, "application/json",
        "{\"success\":true,\"message\":\"Reload triggered, Modbus task will reload config shortly\"}");
}

// ============================================================================
// API: DEBUG
// ============================================================================
static void get_debug_info(AsyncWebServerRequest *request) {
    DynamicJsonDocument doc(4096);
    doc["free_heap"]   = ESP.getFreeHeap();
    doc["uptime_ms"]   = millis();
    doc["reload_flag"] = (bool)g_reload_flag;

    if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);

    if (!g_appCfg) {
        doc["g_appCfg"] = "NULL";
    } else {
        doc["port_count"] = g_appCfg->port_count;
        JsonArray ports   = doc.createNestedArray("ports");
        for (int pi = 0; pi < g_appCfg->port_count; pi++) {
            PortCfg& port  = g_appCfg->ports[pi];
            JsonObject p   = ports.createNestedObject();
            p["id"]        = port.id;
            p["name"]      = port.name;
            p["enable"]    = port.enable;
            p["ip"]        = port.ip;
            p["tcp_port"]  = port.tcp_port;
            p["slave_count"] = port.slave_count;

            JsonArray slaves = p.createNestedArray("slaves");
            for (int si = 0; si < port.slave_count; si++) {
                SlaveCfg& slave  = port.slaves[si];
                JsonObject s     = slaves.createNestedObject();
                s["id"]          = slave.id;
                s["name"]        = slave.name;
                s["enable"]      = slave.enable;
                s["slave_id"]    = slave.slave_id;
                s["node_count"]  = slave.node_count;
                s["block_count"] = slave.block_count;
                s["connected"]   = g_slave_connected[pi][si];
                s["read_count"]  = get_slave_read_count(pi, si);
                s["error_count"] = get_slave_error_count(pi, si);

                JsonArray nodes = s.createNestedArray("nodes");
                for (int ni = 0; ni < slave.node_count; ni++) {
                    NodeCfg& node = slave.nodes[ni];
                    JsonObject n  = nodes.createNestedObject();
                    n["id"]    = node.id;
                    n["name"]  = node.name;
                    n["fc"]    = node.fc;
                    n["addr"]  = node.reg_addr;
                    n["type"]  = node.type;
                    n["deci"]  = node.deci;
                    n["rw"]    = node.rw;
                    n["valid"] = node.valid;
                    if (node.type == NTYPE_TEXT)
                        n["value"] = node.text;
                    else if (node.is_long)
                        n["value"] = node.value_int32;
                    else
                        n["value"] = node.value;
                }
            }
        }
    }

    if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);

    String response;
    serializeJson(doc, response);
    request->send(200, "application/json", response);
}

// ============================================================================
// INIT WEB SERVER
// ============================================================================
void init_web_server() {
    startTime = millis();

    server.on("/", HTTP_GET, [](AsyncWebServerRequest *request) {
        if (LittleFS.exists("/index.html.gz")) {
            AsyncWebServerResponse *response = request->beginResponse(LittleFS, "/index.html.gz", "text/html");
            response->addHeader("Content-Encoding", "gzip");
            response->addHeader("Cache-Control", "no-cache");
            request->send(response);
        } else {
            request->send(LittleFS, "/index.html", "text/html");
        }
    });

    server.on("/api/auth",         HTTP_POST, auth_test);
    server.on("/api/dashboard",    HTTP_GET,  get_dashboard_data);
    server.on("/api/scanwifi",     HTTP_GET,  scan_wifi);
    server.on("/api/getwificonfig",HTTP_GET,  get_wifi_config);
    server.on("/api/getapconfig",  HTTP_GET,  get_ap_config);
    server.on("/api/saveconfig",   HTTP_GET,  save_wifi_config_api);
    server.on("/api/saveapconfig", HTTP_GET,  save_ap_config_api);
    server.on("/api/reboot",       HTTP_POST, reboot_device);

    // Time sync API: Xem và đồng bộ giờ trực tiếp cho DS3231 từ trình duyệt web/điện thoại
    server.on("/api/time", HTTP_GET, [](AsyncWebServerRequest *request) {
        String json = "{\"time\":\"" + rtc_get_time_string() + "\"}";
        request->send(200, "application/json", json);
    });
    server.on("/api/time", HTTP_POST, [](AsyncWebServerRequest *request) {
        if (!is_authenticated(request)) return;
        uint32_t epoch = 0;
        if (request->hasParam("epoch", true)) {
            epoch = (uint32_t)request->getParam("epoch", true)->value().toInt();
        } else if (request->hasParam("epoch")) {
            epoch = (uint32_t)request->getParam("epoch")->value().toInt();
        }
        if (epoch > 1704067200UL) {
            rtc_set_epoch(epoch);
            request->send(200, "application/json", "{\"success\":true,\"time\":\"" + rtc_get_time_string() + "\"}");
        } else {
            request->send(400, "application/json", "{\"success\":false,\"message\":\"Invalid epoch timestamp\"}");
        }
    });

    // Report interval
    server.on("/api/reportconfig", HTTP_GET, [](AsyncWebServerRequest *request) {
        if (!is_authenticated(request)) return;
        String json = "{\"interval\":" + String(get_report_interval()) + "}";
        request->send(200, "application/json", json);
    });
    server.on("/api/reportconfig", HTTP_POST, [](AsyncWebServerRequest *request) {
        if (!is_authenticated(request)) return;
        if (!request->hasParam("interval") && !request->hasParam("interval", true)) {
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"Missing interval\"}");
            return;
        }
        String intervalStr = request->hasParam("interval")
            ? request->getParam("interval")->value()
            : request->getParam("interval", true)->value();
        save_report_interval((uint32_t)intervalStr.toInt());
        request->send(200, "application/json", "{\"success\":true,\"message\":\"Saved\"}");
    });

    server.on("/api/mqttconfig", HTTP_GET,  get_mqtt_config_api);
    server.on("/api/savemqtt",   HTTP_GET,  save_mqtt_config_api);

    // Linkage
    server.on("/api/linkage", HTTP_GET, [](AsyncWebServerRequest *request) {
        if (!is_authenticated(request)) return;
        if (!LittleFS.exists("/linkage.json")) {
            request->send(200, "application/json", "[]");
            return;
        }
        AsyncWebServerResponse *response = request->beginResponse(LittleFS, "/linkage.json", "application/json");
        response->addHeader("Connection", "close");
        request->send(response);
    });
    server.on("/api/linkage", HTTP_POST,
        [](AsyncWebServerRequest *request) {
            if (!is_authenticated(request)) return;
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"Use body\"}");
        },
        nullptr,
        [](AsyncWebServerRequest *request, uint8_t *data, size_t len, size_t index, size_t total) {
            if (!is_authenticated(request)) return;
            static String body;
            if (index == 0) body = "";
            body += String((char*)data, len);
            if (index + len == total) {
                File f = LittleFS.open("/linkage.json", "w");
                if (f) { f.print(body); f.close(); }
                g_linkage_reload_flag = true;
                request->send(200, "application/json",
                    "{\"success\":true,\"message\":\"Linkage saved\"}");
                body = "";
            }
        }
    );

    server.on("/api/uploadcert", HTTP_POST,   upload_certificate_api);
    server.on("/api/hascert",    HTTP_GET,    check_certificate_api);
    server.on("/api/deletecert", HTTP_POST,   delete_certificate_api);

    server.on("/api/slaves",     HTTP_GET,    get_slaves);
    server.on("/api/slaves",     HTTP_POST,   add_slave);
    server.on("/api/slaves",     HTTP_PUT,    update_slave);
    server.on("/api/slaves",     HTTP_DELETE, delete_slave);
    server.on("/api/slavevalues",HTTP_GET,    get_slave_values);

    server.on("/api/nodes",      HTTP_GET,    get_nodes);
    server.on("/api/nodes",      HTTP_POST,   add_node);
    server.on("/api/nodes",      HTTP_PUT,    update_node);
    server.on("/api/nodes",      HTTP_DELETE, delete_node);

    server.on("/api/reload",     HTTP_POST,   reload_config);
    server.on("/api/debug",      HTTP_GET,    get_debug_info);

    // Schedule
    server.on("/api/schedule", HTTP_GET, [](AsyncWebServerRequest *request) {
        if (!is_authenticated(request)) return;
        if (!LittleFS.exists("/schedule.json")) {
            request->send(200, "application/json", "{\"schedules\":[]}");
            return;
        }
        AsyncWebServerResponse *response = request->beginResponse(LittleFS, "/schedule.json", "application/json");
        response->addHeader("Connection", "close");
        request->send(response);
    });
    server.on("/api/schedule", HTTP_POST,
        [](AsyncWebServerRequest *request) {
            if (!is_authenticated(request)) return;
            request->send(400, "application/json",
                "{\"success\":false,\"message\":\"Use body\"}");
        },
        nullptr,
        [](AsyncWebServerRequest *request, uint8_t *data, size_t len, size_t index, size_t total) {
            if (!is_authenticated(request)) return;
            static String body;
            if (index == 0) body = "";
            body += String((char*)data, len);
            if (index + len == total) {
                if (g_cfg_mutex) xSemaphoreTake(g_cfg_mutex, portMAX_DELAY);
                File f = LittleFS.open("/schedule.json", "w");
                if (f) { f.print(body); f.close(); }
                if (g_cfg_mutex) xSemaphoreGive(g_cfg_mutex);
                g_schedule_reload_flag = true;
                g_mqtt_trigger_sched_publish = true; // Đồng bộ sang MQTT ngay lập tức
                request->send(200, "application/json",
                    "{\"success\":true,\"message\":\"Schedule saved\"}");
                body = "";
            }
        }
    );

    server.begin();
    Serial.println("[WEB] Server started");
}