#include "wifi_manager.h"
#include "common.h"

static String local_ip = "";

void init_wifi() {
    WiFi.mode(WIFI_AP_STA);
    WiFi.setSleep(false); // Vô hiệu hóa chế độ sleep của WiFi để tối đa hóa công suất thu phát và độ nhạy anten

    // STA
    String ssid = get_wifi_ssid();
    String password = get_wifi_password();
    if (ssid.length() > 0) {
        Serial.printf("[WiFi] Connecting to SSID: %s\n", ssid.c_str());
        WiFi.begin(ssid.c_str(), password.c_str());
        int attempts = 0;
        while (WiFi.status() != WL_CONNECTED && attempts < 40) {
            delay(500); Serial.print("."); attempts++;
        }
        Serial.println();
        if (WiFi.status() == WL_CONNECTED) {
            Serial.printf("[WiFi] Connected! IP: %s\n", WiFi.localIP().toString().c_str());
            Serial.printf("[WiFi] RSSI: %d dBm\n", WiFi.RSSI());
        } else {
            Serial.println("[WiFi] Connection failed! (phát AP riêng)");
        }
    } else {
        Serial.println("[WiFi] No saved SSID, chỉ phát AP");
    }

    // AP
    String ssid_ap     = get_ap_ssid();
    String password_ap = get_ap_password();
    String ip_ap       = get_ap_ip();
    IPAddress apIp;
    if (apIp.fromString(ip_ap)) {
        IPAddress gateway = apIp;
        IPAddress subnet(255, 255, 255, 0);
        WiFi.softAPConfig(apIp, gateway, subnet);
    }
    WiFi.softAP(ssid_ap.c_str(), password_ap.c_str());
    local_ip = WiFi.softAPIP().toString();
    Serial.println();
    Serial.printf("[AP] WiFi đã phát: %s\n", ssid_ap.c_str());
    Serial.printf("[AP] Mật khẩu: %s\n", password_ap.c_str());
    Serial.printf("[AP] IP: %s\n", local_ip.c_str());
}

bool   is_wifi_connected() { return WiFi.status() == WL_CONNECTED; }
String get_local_ip()      { return local_ip; }
String get_current_ssid()  { return WiFi.SSID(); }
int    get_wifi_rssi()     { return WiFi.RSSI(); }
void   disconnect_wifi()   { WiFi.disconnect(true); Serial.println("[WiFi] Disconnected"); }
