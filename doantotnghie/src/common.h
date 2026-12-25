#pragma once
#include <Arduino.h>
#include <Preferences.h>

// NVS
int init_nvs();
extern Preferences prefs;

// WiFi config
void save_wifi_config(const char* ssid, const char* password);
String get_wifi_ssid();
String get_wifi_password();
String get_ap_ssid();
String get_ap_password();
String get_ap_ip();
void save_ap_config(const char* ssid, const char* password, const char* ip);

// MQTT config
void save_mqtt_config(const char* broker, int port, const char* user, const char* pass,
                      const char* device_id, const char* pub_topic, const char* sub_topic);
String get_mqtt_broker();
int    get_mqtt_port();
String get_mqtt_username();
String get_mqtt_password();
String get_device_id();
String get_topic_pub();
String get_topic_sub();
bool   get_mqtt_enabled();
int    get_mqtt_keepalive();
int    get_mqtt_reconnect();
int    get_mqtt_pub_qos();
int    get_mqtt_sub_qos();
void   save_mqtt_options(bool enabled, int keepalive, int reconnect, int pub_qos, int sub_qos);

// Report interval
uint32_t get_report_interval();
void     save_report_interval(uint32_t ms);
void     load_config_param();

// Configured state
bool is_configured();
void mark_configured();

// MQTT certificate helpers
bool   has_mqtt_ca_cert();
String get_mqtt_ca_cert_pem();
String get_mqtt_cert_filename();
bool   save_mqtt_ca_cert(const char* filename, const char* pem);
void   delete_mqtt_ca_cert();
