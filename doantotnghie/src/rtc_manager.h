#pragma once
#include <Arduino.h>
#include <RTClib.h>

extern RTC_DS3231 rtc;
extern SemaphoreHandle_t g_rtc_mutex;

bool rtc_init();
DateTime rtc_get_datetime();               // Đọc giờ trực tiếp từ chip phần cứng DS3231 (thread-safe)
String rtc_get_time_string();              // Trả về chuỗi "YYYY-MM-DD HH:MM:SS"
bool rtc_set_datetime(const DateTime& dt); // Cài đặt giờ cho chip DS3231 và đồng bộ System Clock
bool rtc_set_epoch(uint32_t epoch_sec);    // Cài đặt giờ bằng Unix Timestamp (từ Web/App)
void rtc_loop();                           // Định kỳ sao lưu mốc an toàn vào Flash NVS (không dùng mạng)
