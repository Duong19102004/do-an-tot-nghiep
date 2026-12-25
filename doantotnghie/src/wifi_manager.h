#pragma once
#include <WiFi.h>

void   init_wifi();
bool   is_wifi_connected();
String get_local_ip();
String get_current_ssid();
int    get_wifi_rssi();
void   disconnect_wifi();
