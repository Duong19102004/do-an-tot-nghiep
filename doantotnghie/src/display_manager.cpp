#include "display_manager.h"
#include <Adafruit_GFX.h>
#include <Adafruit_ST7735.h>
#include <SPI.h>
#include <WiFi.h>
#include "rtc_manager.h"
#include "mqtt_server.h"
#include "modbus_config.h"

// Software SPI pins for ST7735:
#define TFT_CS    5
#define TFT_RST   33
#define TFT_DC    12
#define TFT_MOSI  23
#define TFT_SCLK  18

Adafruit_ST7735 tft = Adafruit_ST7735(TFT_CS, TFT_DC, TFT_MOSI, TFT_SCLK, TFT_RST);

static void display_task(void* pvParameters);

// Cấu hình màn hình TFT 1.8 inch ST7735 (Độ phân giải 128 x 160 pixels):
// Mặc định chuẩn cho TFT 1.8" là INITR_BLACKTAB. Nếu màn hình bị ngược màu (đỏ/xanh) đổi thành INITR_REDTAB.
#define TFT_INIT_OPTION   INITR_BLACKTAB

void display_init() {
    // Khởi tạo chip ST7735 cho màn hình 1.8 inch (128x160 full màn hình)
    tft.initR(TFT_INIT_OPTION);
    tft.setRotation(0); // Chiều dọc mặc định (128x160), xoay 180 độ so với mức 2
    tft.fillScreen(ST7735_BLACK);
    
    // 1. Thanh tiêu đề Header (0 -> 18px)
    tft.fillRect(0, 0, 128, 18, ST7735_BLUE);
    tft.drawFastHLine(0, 18, 128, ST7735_CYAN);
    tft.setTextColor(ST7735_WHITE);
    tft.setTextSize(1);
    tft.setCursor(20, 5);
    tft.print("IoT GATEWAY");
    
    // 2. Đường phân cách các vùng
    tft.drawFastHLine(0, 44, 128, 0x4208); // Phân cách sau Thời gian
    tft.drawFastHLine(0, 78, 128, 0x4208); // Phân cách sau Mạng
    
    // Tiêu đề vùng Slave
    tft.setTextColor(ST7735_YELLOW, ST7735_BLACK);
    tft.setCursor(2, 82);
    tft.print("[SLAVE STATUS]");

    // 3. Footer đáy màn hình (144 -> 160px) tận dụng trọn vẹn 160 pixels
    tft.drawFastHLine(0, 144, 128, ST7735_BLUE);
    tft.fillRect(0, 145, 128, 15, 0x18E3);
    tft.setCursor(4, 149);
    tft.setTextColor(ST7735_WHITE, 0x18E3);
    tft.print("LoRa 9600 | 1.8\" TFT");

    // Start display updater task on Core 0 with low priority
    xTaskCreatePinnedToCore(
        display_task,
        "display_task",
        4096,
        nullptr,
        1,
        nullptr,
        0
    );
    Serial.println("[DISPLAY] ✅ TFT 1.8 inch (128x160) Full Screen initialized and task started");
}

// ── Time display (runs every second, thread-safe with RTC mutex) ──────────
static void display_update_time() {
    static uint32_t last_rtc_read = 0;   // millis() of last read
    static uint8_t  cached_h = 99, cached_m = 99, cached_s = 99;
    static uint8_t  cached_day = 0, cached_mon = 0;
    static uint16_t cached_yr = 0;

    uint32_t now_ms = millis();

    // Read RTC thread-safely at most once per second
    if (now_ms - last_rtc_read >= 1000 || cached_s == 99) {
        last_rtc_read = now_ms;
        DateTime dt = rtc_get_datetime();
        
        uint8_t new_s = dt.second();
        // Only redraw if something changed
        if (new_s != cached_s || dt.minute() != cached_m ||
            dt.hour() != cached_h || dt.day() != cached_day) {
            cached_h   = dt.hour();
            cached_m   = dt.minute();
            cached_s   = new_s;
            cached_day = dt.day();
            cached_mon = dt.month();
            cached_yr  = dt.year();

            // Draw time
            char time_str[15];
            snprintf(time_str, sizeof(time_str), "%02d:%02d:%02d      ",
                     (int)cached_h, (int)cached_m, (int)cached_s);
            tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
            tft.setCursor(2, 22);
            tft.print("Time: ");
            tft.print(time_str);

            // Draw date
            char date_str[15];
            snprintf(date_str, sizeof(date_str), "%02d/%02d/%04d    ",
                     (int)cached_day, (int)cached_mon, (int)cached_yr);
            tft.setCursor(2, 33);
            tft.print("Date: ");
            tft.print(date_str);
        }
    }
}

// ── Status display (WiFi, MQTT, Slaves – runs every 2s) ──────────────────
static void display_update_status() {
    // 1. WiFi SSID Status
    tft.setCursor(2, 47);
    if (WiFi.status() == WL_CONNECTED) {
        tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
        tft.print("WiFi: ");
        tft.setTextColor(ST7735_GREEN, ST7735_BLACK);
        String ssid = WiFi.SSID();
        if (ssid.length() > 14) ssid = ssid.substring(0, 11) + "...";
        while (ssid.length() < 14) ssid += " ";
        tft.print(ssid.c_str());

        // WiFi IP
        tft.setCursor(2, 57);
        tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
        tft.print("IP:   ");
        tft.setTextColor(ST7735_GREEN, ST7735_BLACK);
        String ip = WiFi.localIP().toString();
        while (ip.length() < 14) ip += " ";
        tft.print(ip.c_str());
    } else {
        tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
        tft.print("WiFi: ");
        tft.setTextColor(ST7735_RED, ST7735_BLACK);
        tft.print("Disconnected  ");

        // AP Mode IP
        tft.setCursor(2, 57);
        tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
        tft.print("AP:   ");
        tft.setTextColor(ST7735_YELLOW, ST7735_BLACK);
        String ap_ip = WiFi.softAPIP().toString();
        while (ap_ip.length() < 14) ap_ip += " ";
        tft.print(ap_ip.c_str());
    }

    // 2. MQTT Status
    tft.setCursor(2, 67);
    tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
    tft.print("MQTT: ");
    if (is_mqtt_connected()) {
        tft.setTextColor(ST7735_GREEN, ST7735_BLACK);
        tft.print("CONNECTED   ");
    } else {
        tft.setTextColor(ST7735_RED, ST7735_BLACK);
        tft.print("DISCONNECTED");
    }

    // 3. Modbus Slaves Status List (Tối đa 4 slaves dàn đều trên màn 160px)
    int y_start = 94;
    int max_display_slaves = 4;
    int displayed_slaves = 0;

    if (g_appCfg && g_cfg_mutex) {
        if (xSemaphoreTake(g_cfg_mutex, pdMS_TO_TICKS(50)) == pdTRUE) {
            for (int pi = 0; pi < g_appCfg->port_count && displayed_slaves < max_display_slaves; pi++) {
                PortCfg& port = g_appCfg->ports[pi];
                for (int si = 0; si < port.slave_count && displayed_slaves < max_display_slaves; si++) {
                    SlaveCfg& slave = port.slaves[si];
                    tft.setCursor(2, y_start + (displayed_slaves * 11));

                    char name_buf[16];
                    snprintf(name_buf, sizeof(name_buf), "Slave %d: ", slave.slave_id);

                    tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
                    tft.print(name_buf);

                    if (g_slave_connected[pi][si]) {
                        tft.setTextColor(ST7735_GREEN, ST7735_BLACK);
                        tft.print("ONLINE ");
                    } else {
                        tft.setTextColor(ST7735_RED, ST7735_BLACK);
                        tft.print("OFFLINE");
                    }
                    displayed_slaves++;
                }
            }
            xSemaphoreGive(g_cfg_mutex);
        }
    }

    // Clear unused lines
    tft.setTextColor(ST7735_WHITE, ST7735_BLACK);
    while (displayed_slaves < max_display_slaves) {
        tft.setCursor(2, y_start + (displayed_slaves * 11));
        tft.print("                     ");
        displayed_slaves++;
    }
}

static void display_task(void* pvParameters) {
    TickType_t xLastWake = xTaskGetTickCount();
    uint32_t   status_counter = 0;

    while (true) {
        // Time: update every 1000ms (precise tick-based)
        display_update_time();

        // Status: update every 2 loops = ~2s
        status_counter++;
        if (status_counter >= 2) {
            status_counter = 0;
            display_update_status();
        }

        // Sleep exactly 1000ms aligned to tick – no drift
        vTaskDelayUntil(&xLastWake, pdMS_TO_TICKS(1000));
    }
}
