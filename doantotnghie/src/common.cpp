#include "common.h"
#include <Preferences.h>

Preferences prefs;

int init_nvs() {
    prefs.begin("config", false);
    if (!prefs.isKey("wifi_ssid")) {
        prefs.putString("wifi_ssid", "");
        prefs.putString("wifi_pass", "");
        Serial.println("[NVS] WiFi config empty, ready to configure via web");
    }
    if (!prefs.isKey("ap_ssid")) {
        prefs.putString("ap_ssid", "Modbus_Gateway");
        prefs.putString("ap_password", "12345678");
        prefs.putString("ap_ip", "192.168.4.1");
    }
    if (prefs.isKey("mqtt_broker")) {
        String old = prefs.getString("mqtt_broker", "");
        if (old.length() == 0 || old.indexOf('?') >= 0 || old.indexOf('@') >= 0 || old.indexOf(' ') >= 0) {
            prefs.remove("mqtt_broker");
            Serial.println("[NVS] Removed corrupted mqtt_broker");
        }
    }
    if (!prefs.isKey("mqtt_broker")) {
        prefs.putString("mqtt_broker", "broker.hivemq.com");
        prefs.putInt("mqtt_port", 1883);
        prefs.putString("mqtt_user", "");
        prefs.putString("mqtt_pass", "");
        prefs.putString("device_id", "esp32_modbus");
        prefs.putString("topic_pub", "modbus/data");
        prefs.putString("topic_sub", "modbus/write");
        Serial.println("[NVS] MQTT config set to default (broker.hivemq.com)");
    }
    if (!prefs.isKey("mqtt_enabled"))   prefs.putBool("mqtt_enabled", true);
    if (!prefs.isKey("mqtt_keepalive")) prefs.putInt("mqtt_keepalive", 60);
    if (!prefs.isKey("mqtt_reconnect")) prefs.putInt("mqtt_reconnect", 10);
    if (!prefs.isKey("mqtt_pub_qos"))   prefs.putInt("mqtt_pub_qos", 0);
    if (!prefs.isKey("mqtt_sub_qos"))   prefs.putInt("mqtt_sub_qos", 0);
    if (!prefs.isKey("report_interval")) prefs.putUInt("report_interval", 2000);
    if (!prefs.isKey("configured"))     prefs.putBool("configured", false);
    return 0;
}

void save_wifi_config(const char* ssid, const char* password) {
    prefs.putString("wifi_ssid", ssid);
    prefs.putString("wifi_pass", password);
    Serial.printf("[NVS] WiFi saved: %s\n", ssid);
}
String get_wifi_ssid()     { return prefs.getString("wifi_ssid", ""); }
String get_wifi_password() { return prefs.getString("wifi_pass", ""); }
String get_ap_ssid()       { return prefs.getString("ap_ssid", "Modbus_Gateway"); }
String get_ap_password()   { return prefs.getString("ap_password", "12345678"); }
String get_ap_ip()         { return prefs.getString("ap_ip", "192.168.4.1"); }

void save_ap_config(const char* ssid, const char* password, const char* ip) {
    prefs.putString("ap_ssid", ssid);
    prefs.putString("ap_password", password);
    prefs.putString("ap_ip", ip);
}

void save_mqtt_config(const char* broker, int port, const char* user, const char* pass,
                      const char* device_id, const char* pub_topic, const char* sub_topic) {
    prefs.putString("mqtt_broker", broker);
    prefs.putInt("mqtt_port", port);
    prefs.putString("mqtt_user", user);
    prefs.putString("mqtt_pass", pass);
    prefs.putString("device_id", device_id);
    prefs.putString("topic_pub", pub_topic);
    prefs.putString("topic_sub", sub_topic);
    Serial.printf("[NVS] MQTT saved: %s:%d\n", broker, port);
}

String get_mqtt_broker()   { return prefs.getString("mqtt_broker", "broker.hivemq.com"); }
int    get_mqtt_port()     { return prefs.getInt("mqtt_port", 1883); }
String get_mqtt_username() { return prefs.getString("mqtt_user", ""); }
String get_mqtt_password() { return prefs.getString("mqtt_pass", ""); }
String get_device_id()     { return prefs.getString("device_id", "esp32_modbus"); }
String get_topic_pub()     { return prefs.getString("topic_pub", "modbus/data"); }
String get_topic_sub()     { return prefs.getString("topic_sub", "modbus/write"); }
bool   get_mqtt_enabled()  { return prefs.getBool("mqtt_enabled", true); }
int    get_mqtt_keepalive(){ return prefs.getInt("mqtt_keepalive", 60); }
int    get_mqtt_reconnect(){ return prefs.getInt("mqtt_reconnect", 10); }
int    get_mqtt_pub_qos()  { return prefs.getInt("mqtt_pub_qos", 0); }
int    get_mqtt_sub_qos()  { return prefs.getInt("mqtt_sub_qos", 0); }

void save_mqtt_options(bool enabled, int keepalive, int reconnect, int pub_qos, int sub_qos) {
    prefs.putBool("mqtt_enabled", enabled);
    prefs.putInt("mqtt_keepalive", keepalive);
    prefs.putInt("mqtt_reconnect", reconnect);
    prefs.putInt("mqtt_pub_qos", pub_qos);
    prefs.putInt("mqtt_sub_qos", sub_qos);
}

void load_config_param() { Serial.println("[CFG] Config loaded from NVS"); }

uint32_t get_report_interval() { return prefs.getUInt("report_interval", 2000); }

void save_report_interval(uint32_t ms) {
    if (ms < 500)   ms = 500;
    if (ms > 60000) ms = 60000;
    prefs.putUInt("report_interval", ms);
    Serial.printf("[NVS] report_interval saved: %u ms\n", ms);
}

bool is_configured()  { return prefs.getBool("configured", false); }
void mark_configured(){ prefs.putBool("configured", true); Serial.println("[CFG] Marked as configured"); }

bool has_mqtt_ca_cert() {
    Preferences certPrefs;
    certPrefs.begin("mqtt_certs", true);
    bool hasCert = certPrefs.isKey("ca_cert_pem");
    certPrefs.end();
    return hasCert;
}
String get_mqtt_ca_cert_pem() {
    Preferences certPrefs;
    certPrefs.begin("mqtt_certs", true);
    String cert = certPrefs.getString("ca_cert_pem", "");
    certPrefs.end();
    return cert;
}
String get_mqtt_cert_filename() {
    Preferences certPrefs;
    certPrefs.begin("mqtt_certs", true);
    String filename = certPrefs.getString("cert_filename", "");
    certPrefs.end();
    return filename;
}
bool save_mqtt_ca_cert(const char* filename, const char* pem) {
    if (!filename || !pem) return false;
    Preferences certPrefs;
    certPrefs.begin("mqtt_certs", false);
    certPrefs.putString("ca_cert_pem", pem);
    certPrefs.putString("cert_filename", filename);
    certPrefs.end();
    return true;
}
void delete_mqtt_ca_cert() {
    Preferences certPrefs;
    certPrefs.begin("mqtt_certs", false);
    certPrefs.remove("ca_cert_pem");
    certPrefs.remove("ca_cert_base64");
    certPrefs.remove("cert_filename");
    certPrefs.end();
}
