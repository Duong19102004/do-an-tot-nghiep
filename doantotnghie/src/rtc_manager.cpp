#include "rtc_manager.h"
#include <Wire.h>
#include <time.h>
#include <sys/time.h>
#include <Preferences.h>

RTC_DS3231 rtc;
SemaphoreHandle_t g_rtc_mutex = nullptr;

// Trạng thái phần cứng DS3231
static bool s_ds3231_found = false;

// Bộ nhớ đệm lưu thời gian hợp lệ gần nhất
static DateTime s_last_dt;
static uint32_t s_last_ms = 0;

// Preferences lưu giờ định kỳ vào NVS flash (bộ nhớ không bay hơi của ESP32)
static Preferences timePrefs;

// Lưu Unix timestamp vào NVS flash để làm mốc an toàn
static void save_time_to_nvs(uint32_t epoch) {
    if (epoch < 1704067200UL) return; // Trước năm 2024 bỏ qua
    timePrefs.begin("rtctime", false);
    timePrefs.putUInt("last_epoch", epoch);
    timePrefs.end();
}

// Đọc Unix timestamp từ NVS flash
static uint32_t read_time_from_nvs() {
    timePrefs.begin("rtctime", true);
    uint32_t ep = timePrefs.getUInt("last_epoch", 0);
    timePrefs.end();
    return ep;
}

// Cập nhật đồng hồ phần cứng nội bộ ESP32 (POSIX system timer)
static void sync_system_timer(uint32_t epoch_sec) {
    if (epoch_sec < 1704067200UL) return;
    struct timeval tv;
    tv.tv_sec = (time_t)epoch_sec;
    tv.tv_usec = 0;
    settimeofday(&tv, nullptr);
}

// Kiểm tra nhanh chip có phản hồi tại địa chỉ I2C không
static bool i2c_probe(uint8_t addr) {
    Wire.beginTransmission(addr);
    return (Wire.endTransmission() == 0);
}

// Giải phóng bus I2C nếu slave bị treo trong lúc mất nguồn
static void i2c_bus_recovery() {
    pinMode(21, INPUT_PULLUP); // SDA
    pinMode(22, OUTPUT);       // SCL
    for (int i = 0; i < 9; i++) {
        digitalWrite(22, LOW);
        delayMicroseconds(5);
        digitalWrite(22, HIGH);
        delayMicroseconds(5);
    }
}

bool rtc_init() {
    if (!g_rtc_mutex) {
        g_rtc_mutex = xSemaphoreCreateMutex();
    }

    // 1. Phục hồi bus I2C và khởi tạo: SDA=GPIO 21, SCL=GPIO 22, 100kHz
    i2c_bus_recovery();
    Wire.begin(21, 22);
    Wire.setClock(100000);
    Wire.setTimeOut(100);

    // 2. Thử quét chip trên đường I2C tối đa 5 lần (đảm bảo điện áp cold boot đã ổn định)
    for (int retry = 0; retry < 5; retry++) {
        s_ds3231_found = i2c_probe(0x68);
        if (s_ds3231_found) break;
        delay(30);
    }
    bool eeprom_found = i2c_probe(0x57);

    if (!s_ds3231_found) {
        Serial.println("[RTC] ❌ KHÔNG TÌM THẤY CHIP DS3231 TẠI I2C (0x68)! Kiểm tra dây SDA=21, SCL=22, VCC, GND.");
    } else {
        Serial.printf("[RTC] 🔍 Tìm thấy module RTC tại I2C: DS3231(0x68)=OK%s\n",
                      eeprom_found ? ", AT24C32(0x57)=OK" : "");
    }

    bool lost_power = false;
    DateTime hwNow;
    bool hw_time_valid = false;
    uint8_t status_reg = 0;
    uint8_t ctrl_reg = 0;

    if (s_ds3231_found) {
        if (!rtc.begin(&Wire)) {
            Serial.println("[RTC] ⚠️ rtc.begin() thất bại dù I2C có phản hồi.");
            s_ds3231_found = false;
        } else {
            // Đọc thanh ghi Status (0x0F) và Control (0x0E)
            Wire.beginTransmission(0x68);
            Wire.write(0x0E);
            Wire.endTransmission();
            Wire.requestFrom((uint8_t)0x68, (uint8_t)2);
            if (Wire.available() >= 2) {
                ctrl_reg = Wire.read();
                status_reg = Wire.read();
            }

            lost_power = (status_reg & 0x80) != 0;

            // Đọc trực tiếp thời gian đang đếm trong chip DS3231
            hwNow = rtc.now();
            float temp_c = rtc.getTemperature();

            // Đọc raw 7 thanh ghi thời gian từ 0x00..0x06 để chẩn đoán chính xác phần cứng
            uint8_t raw_regs[7] = {0};
            Wire.beginTransmission(0x68);
            Wire.write(0x00);
            Wire.endTransmission();
            Wire.requestFrom((uint8_t)0x68, (uint8_t)7);
            for (int i = 0; i < 7 && Wire.available(); i++) {
                raw_regs[i] = Wire.read();
            }

            Serial.printf("[RTC] 📋 Raw Regs [00..06]: %02X %02X %02X %02X %02X %02X %02X | Status: 0x%02X | Nhiệt độ: %.1f°C\n",
                          raw_regs[0], raw_regs[1], raw_regs[2], raw_regs[3],
                          raw_regs[4], raw_regs[5], raw_regs[6],
                          status_reg, temp_c);

            if (hwNow.year() >= 2024 && hwNow.year() <= 2099 &&
                hwNow.month() >= 1 && hwNow.month() <= 12 &&
                hwNow.day() >= 1 && hwNow.day() <= 31 &&
                hwNow.hour() < 24 && hwNow.minute() < 60 && hwNow.second() < 60) {
                hw_time_valid = true;
            }

            // Đảm bảo bit ~EOSC (bit 7 Control 0x0E) = 0 để DS3231 LUÔN CHẠY BẰNG PIN KHI MẤT ĐIỆN!
            Wire.beginTransmission(0x68);
            Wire.write(0x0E);
            Wire.write(0x00); // ~EOSC=0, ngắt alarms, bật dao động pin
            Wire.endTransmission();

            // Xóa cờ lỗi dừng dao động (OSF) trong thanh ghi Status 0x0F
            Wire.beginTransmission(0x68);
            Wire.write(0x0F);
            Wire.write(0x00);
            Wire.endTransmission();
        }
    }

    DateTime now;
    bool time_valid = false;
    String time_source = "None";

    // ── Nguồn 1: Ưu tiên đọc từ chip phần cứng DS3231 (nếu giờ hợp lệ >= 2024) ──
    if (s_ds3231_found && hw_time_valid) {
        now = hwNow;
        time_valid = true;
        time_source = "DS3231 Hardware (Pin CR2032)";
        Serial.printf("[RTC] ✅ Đọc giờ từ chip DS3231 (Pin CR2032 duy trì): %04d-%02d-%02d %02d:%02d:%02d\n",
                      now.year(), now.month(), now.day(),
                      now.hour(), now.minute(), now.second());
        if (lost_power) {
            Serial.println("[RTC] ℹ️ Đã xóa cờ OSF (xung điện khi cắm nguồn). Giờ DS3231 vẫn duy trì chính xác.");
        }
    } else if (s_ds3231_found) {
        Serial.printf("[RTC] ⚠️ DS3231 bị mất giờ (năm=%04d, OSF=%d)! Pin CR2032 có thể hết hoặc chưa lắp.\n",
                      hwNow.year(), lost_power ? 1 : 0);
    }

    // ── Nguồn 2: Nếu DS3231 mất nguồn hoàn toàn (năm reset về 2000), khôi phục từ Flash NVS ──
    if (!time_valid) {
        uint32_t saved_epoch = read_time_from_nvs();
        if (saved_epoch >= 1704067200UL) { // Đã từng lưu giờ sau 01/01/2024
            now = DateTime(saved_epoch);
            time_valid = true;
            time_source = "ESP32 Flash NVS";
            Serial.printf("[RTC] 📂 Khôi phục giờ từ bộ nhớ Flash NVS: %04d-%02d-%02d %02d:%02d:%02d\n",
                          now.year(), now.month(), now.day(),
                          now.hour(), now.minute(), now.second());
            // Đồng bộ mốc NVS này trở lại chip DS3231 nếu chip đang online
            if (s_ds3231_found) {
                rtc.adjust(now);
            }
        }
    }

    // ── Nguồn 3: Nếu cả DS3231 và Flash đều chưa từng có giờ -> nạp Compile Time ──
    if (!time_valid) {
        Serial.println("[RTC] ⚠️ DS3231 và Flash đều chưa có mốc giờ. Tạm nạp compile time...");
        now = DateTime(F(__DATE__), F(__TIME__));
        time_source = "Compile Time";
        if (s_ds3231_found) {
            rtc.adjust(now);
        }
    }

    // Thiết lập hệ thống
    s_last_dt = now;
    s_last_ms = millis();
    sync_system_timer(now.unixtime());
    save_time_to_nvs(now.unixtime());

    Serial.printf("[RTC] 🚀 Giờ hệ thống đã sẵn sàng (%s): %s\n",
                  time_source.c_str(), rtc_get_time_string().c_str());
    Serial.println("[RTC] 💡 Lệnh Serial: 'time:reset' | 'time:YYYY-MM-DD HH:MM:SS'");
    return true;
}

DateTime rtc_get_datetime() {
    // 1. Nếu chip DS3231 đang hoạt động tốt: đọc trực tiếp từ chip phần cứng
    if (s_ds3231_found && g_rtc_mutex && xSemaphoreTake(g_rtc_mutex, pdMS_TO_TICKS(50)) == pdTRUE) {
        DateTime dt = rtc.now();
        xSemaphoreGive(g_rtc_mutex);

        if (dt.year() >= 2024 && dt.year() <= 2099 &&
            dt.month() >= 1 && dt.month() <= 12 &&
            dt.day() >= 1 && dt.day() <= 31 &&
            dt.hour() < 24 && dt.minute() < 60 && dt.second() < 60) {
            s_last_dt = dt;
            s_last_ms = millis();
            return dt;
        }
    }

    // 2. Dự phòng an toàn 1: Đọc từ bộ định thời phần cứng nội bộ ESP32 (POSIX system timer)
    // Hệ thống POSIX timer này chạy liên tục và tự động tăng từng giây, không bao giờ bị đứng 1 giờ cố định!
    time_t cur_sec;
    time(&cur_sec);
    if (cur_sec >= 1704067200UL) {
        struct tm tm_info;
        gmtime_r(&cur_sec, &tm_info);
        DateTime dt(tm_info.tm_year + 1900, tm_info.tm_mon + 1, tm_info.tm_mday,
                    tm_info.tm_hour, tm_info.tm_min, tm_info.tm_sec);
        s_last_dt = dt;
        s_last_ms = millis();
        return dt;
    }

    // 3. Dự phòng an toàn 2: Tự động cộng số giây trôi qua từ millis() vào mốc hợp lệ gần nhất
    if (s_last_dt.year() >= 2024) {
        uint32_t elapsed_sec = (millis() - s_last_ms) / 1000;
        return s_last_dt + TimeSpan(elapsed_sec);
    }

    return DateTime(F(__DATE__), F(__TIME__));
}

String rtc_get_time_string() {
    DateTime now = rtc_get_datetime();
    char buf[25];
    snprintf(buf, sizeof(buf), "%04d-%02d-%02d %02d:%02d:%02d",
             now.year(), now.month(), now.day(),
             now.hour(), now.minute(), now.second());
    return String(buf);
}

bool rtc_set_datetime(const DateTime& dt) {
    if (dt.year() < 2024 || dt.year() > 2099) return false;

    bool hardware_ok = false;
    if (g_rtc_mutex && xSemaphoreTake(g_rtc_mutex, pdMS_TO_TICKS(200)) == pdTRUE) {
        // Kiểm tra đường I2C trước khi ghi
        if (i2c_probe(0x68)) {
            s_ds3231_found = true;
            rtc.adjust(dt);

            // Bật dao động pin ~EOSC = 0
            Wire.beginTransmission(0x68);
            Wire.write(0x0E);
            Wire.write(0x00);
            Wire.endTransmission();

            // Đọc lại để kiểm tra xác thực chip đã lưu thành công chưa
            DateTime verify = rtc.now();
            long diff = abs((long)(verify.unixtime() - dt.unixtime()));
            if (diff <= 2) {
                hardware_ok = true;
            }
        } else {
            s_ds3231_found = false;
        }
        xSemaphoreGive(g_rtc_mutex);
    }

    // Đồng bộ đồng hồ phần cứng ESP32 nội bộ
    sync_system_timer(dt.unixtime());

    // Cập nhật bộ đệm RAM
    s_last_dt = dt;
    s_last_ms = millis();

    // Lưu ngay vào bộ nhớ Flash NVS của ESP32 để không bao giờ bị mất mốc giờ
    save_time_to_nvs(dt.unixtime());

    if (hardware_ok) {
        Serial.printf("[RTC] ✅ Đã lưu giờ vào chip DS3231 & Flash NVS: %04d-%02d-%02d %02d:%02d:%02d\n",
                      dt.year(), dt.month(), dt.day(), dt.hour(), dt.minute(), dt.second());
    } else {
        Serial.printf("[RTC] ⚠️ Đã lưu giờ vào Flash NVS (DS3231 không phản hồi I2C): %04d-%02d-%02d %02d:%02d:%02d\n",
                      dt.year(), dt.month(), dt.day(), dt.hour(), dt.minute(), dt.second());
    }

    return true;
}

bool rtc_set_epoch(uint32_t epoch_sec) {
    if (epoch_sec < 1704067200UL) return false; // Trước năm 2024
    // epoch_sec là UTC timestamp từ client (trình duyệt web, điện thoại)
    // Chuyển sang giờ Việt Nam (UTC+7)
    time_t vn_sec = (time_t)epoch_sec + (7 * 3600);
    struct tm vn_tm;
    gmtime_r(&vn_sec, &vn_tm);
    DateTime dt(vn_tm.tm_year + 1900, vn_tm.tm_mon + 1, vn_tm.tm_mday,
                vn_tm.tm_hour, vn_tm.tm_min, vn_tm.tm_sec);
    return rtc_set_datetime(dt);
}

void rtc_loop() {
    static uint32_t last_nvs_backup = 0;
    uint32_t now_ms = millis();

    // Định kỳ mỗi 10 phút sao lưu mốc giờ hiện tại vào NVS Flash để chống mất mốc giờ
    // Hoàn toàn chạy offline độc lập, không dùng bất kỳ kết nối mạng nào
    if (now_ms - last_nvs_backup >= 600000UL) {
        last_nvs_backup = now_ms;
        DateTime cur = rtc_get_datetime();
        if (cur.year() >= 2024) {
            save_time_to_nvs(cur.unixtime());
        }
    }
}
