# TÀI LIỆU KỸ THUẬT TOÀN DIỆN VÀ THUYẾT MINH TOÀN BỘ HỆ THỐNG ĐỒ ÁN TỐT NGHIỆP
## HỆ THỐNG GIÁM SÁT & ĐIỀU KHIỂN CÔNG NGHIỆP PHÂN TÁN ĐA ĐIỂM QUA LORA MODBUS RTU & IOT GATEWAY CLOUD
* **Sinh viên thực hiện:** LÊ VĂN DƯƠNG | **Lớp:** D17DT&KTMT1
* **Ngành:** Kỹ thuật Điện tử & Kỹ thuật Máy tính
* **Mô hình hệ thống:** SCADA / IIoT Phân Tán Đa Cấp Toàn Diện (Edge Computing Slaves - LoRa Modbus RTU 433MHz - FreeRTOS Dual-Core ESP32 Gateway - Node.js Cloud Bridge - Firebase Realtime DB - Flutter Mobile App)

---

## MỤC LỤC CHI TIẾT
1. [GIỚI THIỆU VÀ KIẾN TRÚC TỔNG THỂ HỆ THỐNG (END-TO-END)](#1-giới-thiệu-và-kiến-trúc-tổng-thể-hệ-thống-end-to-end)
2. [THIẾT KẾ PHẦN CỨNG, NGUYÊN LÝ MẠCH & BẢNG NỐI DÂY (PINOUT)](#2-thiết-kế-phần-cứng-nguyên-lý-mạch--bảng-nối-dây-pinout)
   - 2.1. Gateway Trung Tâm (ESP32 WROOM-32)
   - 2.2. Trạm Slave 1 (Phòng 1: Tủ Điện Phân Phối Chính)
   - 2.3. Trạm Slave 2 (Phòng 2: Phân Xưởng Sản Xuất)
   - 2.4. Trạm Slave 3 (Phòng 3: Kho Bảo Quản Thành Phẩm)
   - 2.5. Nguyên lý hoạt động của các cảm biến và linh kiện cốt lõi
3. [GIAO THỨC TRUYỀN THÔNG MODBUS RTU OVER LORA 433MHZ](#3-giao-thức-truyền-thông-modbus-rtu-over-lora-433mhz)
   - 3.1. Cấu hình tầng vật lý LoRa E32-433T20D
   - 3.2. Cấu trúc khung truyền Modbus RTU & Thuật toán kiểm tra lỗi CRC16
   - 3.3. Định dạng biểu diễn số thực Float 32-bit ABCD (IEEE-754)
   - 3.4. Bản đồ thanh ghi chuẩn hóa chi tiết cả 3 Slave (Register Maps)
4. [CƠ CHẾ TỰ TRỊ TẠI BIÊN & THUẬT TOÁN RƠ-LE BẢO VỆ THÔNG MINH (SLAVES)](#4-cơ-chế-tự-trị-tại-biên--thuật-toán-rơ-le-bảo-vệ-thông-minh-slaves)
   - 4.1. Lưu trữ ngưỡng động vào bộ nhớ Flash NVS (`Preferences`)
   - 4.2. Thuật toán đo dòng xoay chiều AC True-RMS (ACS712) & Lọc trôi điểm 0
   - 4.3. Thuật toán lọc dòng khởi động (Inrush Blanking 300ms)
   - 4.4. Cắt tải tức thời (< 100ms) & Thuật toán khóa giữ đỉnh sự cố (Peak Hold)
   - 4.5. Hẹn giờ tự ngắt còi sự cố 5 giây (Auto-Mute) & Phục hồi an toàn
   - 4.6. Nút nhấn cơ đa năng tại chỗ (Manual Toggle / Emergency Reset & Mute)
   - 4.7. Web Server AP cục bộ cứu hộ tại từng Slave (Dashboard nhúng)
5. [KIẾN TRÚC FIRMWARE GATEWAY TRUNG TÂM (FREERTOS DUAL-CORE)](#5-kiến-trúc-firmware-gateway-trung-tâm-freertos-dual-core)
   - 5.1. Phân chia tác vụ 2 nhân độc lập Core 0 & Core 1
   - 5.1a. WiFi Dual-Mode (Station + Access Point đồng thời)
   - 5.1b. Hệ thống cấu hình NVS toàn cục (15+ tham số, 2 namespace)
   - 5.2. Khóa bảo vệ đồng bộ tài nguyên Mutex (`g_cfg_mutex`)
   - 5.3. Bộ gom cụm thanh ghi thông minh (Block Optimizer Poller)
   - 5.4. Hàng đợi ghi bất đồng bộ ưu tiên (FreeRTOS Write Queue)
   - 5.4a. Giới hạn hệ thống, Connectivity Tracking & Deadband Filter
   - 5.5. Động cơ liên động (Linkage Engine) & 13 kịch bản liên động mặc định
   - 5.6. Động cơ lập lịch (Schedule Engine) & RTC Manager 3 tầng dự phòng
   - 5.7. Động cơ tính toán công thức toán học thời gian thực (Formula Engine & TinyExpr)
   - 5.8. Giao diện đồ họa màn hình màu LCD TFT ST7735 1.8 inch
   - 5.9. Hệ thống lưu trữ tệp tin LittleFS & Danh mục 26 REST APIs Web Server nội bộ
6. [HỆ THỐNG CLOUD BACKEND (NODE.JS MQTT-FIREBASE BRIDGE)](#6-hệ-thống-cloud-backend-nodejs-mqtt-firebase-bridge)
   - 6.1. Cấu trúc thư mục Backend
   - 6.2. Cầu nối đồng bộ dữ liệu MQTT ↔ Firebase Realtime Database
   - 6.3. Thuật toán tự động giới hạn và dọn dẹp dữ liệu (50 bản ghi)
   - 6.4. Bắn thông báo đẩy khẩn cấp FCM (Firebase Cloud Messaging)
   - 6.5. Máy chủ HTTP Healthcheck cổng 8080 & Chống ngủ UptimeRobot 24/7
7. [ỨNG DỤNG DI ĐỘNG FLUTTER (MOBILE APPLICATION)](#7-ứng-dụng-di-động-flutter-mobile-application)
   - 7.1. Danh sách thư viện phụ thuộc (11 packages)
   - 7.2. Lưu trữ cục bộ (StorageService) & Models (MqttConfig, ScheduleRule)
   - 7.3. Kiến trúc State Management (Provider Pattern)
   - 7.4. Động cơ Auto-Discovery tự động nhận diện thiết bị và ngưỡng
   - 7.5. Cơ chế Optimistic UI Locking (Phản hồi tức thời không độ trễ)
   - 7.6. Cài đặt và cập nhật ngưỡng trực tiếp từ xa trên App
   - 7.7. Dịch vụ giám sát chạy ngầm 24/7 (Background Alert Service)
   - 7.8. Đồ thị lịch sử thời gian thực (Line Chart & Firebase REST)
   - 7.9. Chi tiết các màn hình chức năng của Ứng dụng
8. [ĐẶC TẢ GIAO THỨC MQTT & BẢN TIN TRUYỀN DỮ LIỆU JSON](#8-đặc-tả-giao-thức-mqtt--bản-tin-truyền-dữ-liệu-json)
   - 8.1. Danh mục Topics MQTT
   - 8.2. Cấu trúc bản tin Telemetry JSON định kỳ
   - 8.3. Cấu trúc lệnh Điều khiển & Phản hồi Feedback
   - 8.4. Cấu trúc bản tin Báo động khẩn cấp
9. [BẢNG THÔNG SỐ VẬN HÀNH & KẾT QUẢ THỰC NGHIỆM](#9-bảng-thông-số-vận-hành--kết-quả-thực-nghiệm)
10. [HƯỚNG DẪN CÀI ĐẶT, BIÊN DỊCH VÀ TRIỂN KHAI TOÀN DIỆN](#10-hướng-dẫn-cài-đặt-biên-dịch-và-triển-khai-toàn-diện)
11. [BỘ CÂU HỎI VÀ HƯỚNG DẪN BẢO VỆ TRƯỚC HỘI ĐỒNG CHẤM ĐỒ ÁN](#11-bộ-câu-hỏi-và-hướng-dẫn-bảo-vệ-trước-hội-đồng-chấm-đồ-án)

---

## 1. GIỚI THIỆU VÀ KIẾN TRÚC TỔNG THỂ HỆ THỐNG (END-TO-END)

Đề tài giải quyết bài toán giám sát an toàn năng lượng, môi trường và điều khiển phụ tải tại các khu vực cách xa nhau trong khuôn viên nhà xưởng / tòa nhà công nghiệp:
* **Trạm 1 (Phòng 1):** Tủ điện phân phối chính (giám sát dòng điện tải AC, nhiệt độ, độ ẩm, khói gas khoang tủ, điều khiển quạt tản nhiệt).
* **Trạm 2 (Phòng 2):** Phân xưởng sản xuất (giám sát nhiệt ẩm môi trường làm việc, nồng độ khói/khí độc, điều khiển hệ thống quạt công nghiệp).
* **Trạm 3 (Phòng 3):** Kho hàng hóa thành phẩm (giám sát độ ẩm chống ẩm mốc, khói gas báo cháy, điều khiển máy hút ẩm/quạt hút).

### Sơ đồ luồng dữ liệu 4 cấp (End-to-End Architecture):

```
┌─────────────────────────┐  LoRa 433MHz   ┌──────────────────────────────────────────────┐
│  Trạm 1: Tủ Điện Chính  │───────────────>│                                              │
├─────────────────────────┤  Modbus RTU    │              IoT GATEWAY ESP32               │
│  Trạm 2: Phân Xưởng SX  │───────────────>│  • Core 1: Master Modbus RTU LoRa            │
├─────────────────────────┤   (9600 bps)   │  • Core 0: WiFi, MQTT, Web Server, LCD, RTC  │
│  Trạm 3: Kho Hàng Hóa   │───────────────>│  • Bộ nhớ Flash LittleFS nạp cấu hình JSON   │
└─────────────────────────┘                └──────────────────────┬───────────────────────┘
                                                                  │ WiFi 2.4GHz (MQTT)
                                                                  ▼
                                                   ┌──────────────────────────────┐
                                                   │   MQTT BROKER TRUNG TÂM      │
                                                   │     (HiveMQ / EMQX Cloud)    │
                                                   └──────────────┬───────────────┘
                                                                  │
                                 ┌────────────────────────────────┴──────────────────────────────┐
                                 ▼                                                               ▼
             ┌───────────────────────────────────────┐                       ┌───────────────────────────────────────┐
             │       CLOUD SERVER (NODE.JS)          │                       │       FLUTTER MOBILE APPLICATION      │
             │       (Deploy: Render / Koyeb)        │                       │       (Android / iOS Đa Nền Tảng)     │
             ├───────────────────────────────────────┤                       ├───────────────────────────────────────┤
             │ • UptimeRobot Ping Port 8080 (24/7)   │                       │ • Auto-Discovery thiết bị & ngưỡng    │
             │ • Lưu Realtime Database (Tối đa 50 bản)│                      │ • Optimistic UI phản hồi tức thời     │
             │ • Bắn Push Notification qua Firebase  │                       │ • Đổi ngưỡng trực tiếp từ xa          │
             │   Cloud Messaging (FCM)               │                       │ • Chạy ngầm cảnh báo nguy hiểm (24/7) │
             └───────────────────────────────────────┘                       └───────────────────────────────────────┘
```

---

## 2. THIẾT KẾ PHẦN CỨNG, NGUYÊN LÝ MẠCH & BẢNG NỐI DÂY (PINOUT)

Tất cả các trạm Gateway và Slave đều sử dụng vi điều khiển **ESP32-WROOM-32 (38 chân, Dual-Core Xtensa LX6 240 MHz, 520 KB SRAM, 4 MB Flash)**.

### 2.1. Gateway Trung Tâm (ESP32 WROOM-32)
| Ngoại vi | Chân ngoại vi | GPIO ESP32 | Chuẩn giao tiếp | Chức năng kỹ thuật chi tiết |
| :--- | :--- | :---: | :--- | :--- |
| **LoRa E32-433T20D** | TXD | **GPIO 26** | UART2 (RX2) | Nhận dữ liệu không dây từ các Slave |
| | RXD | **GPIO 27** | UART2 (TX2) | Gửi khung lệnh Modbus xuống các Slave |
| | M0, M1 | **GND** | Hardware Strap | Cố định chế độ truyền trong suốt Mode 0 (9600 bps) |
| | AUX | Không nối | Input | Bỏ trống (xử lý phần mềm) |
| | VCC, GND | **5V / GND**| Nguồn | Nguồn cấp qua IC hạ áp trên bo |
| **Màn hình TFT ST7735 1.8"** | CS | **GPIO 5** | SPI CS | Tín hiệu chọn chip màn hình |
| (Độ phân giải 128x160) | RST | **GPIO 33**| Reset | Tín hiệu khởi tạo lại màn hình |
| | A0 / DC | **GPIO 12**| Data/Command | Chuyển đổi chế độ lệnh và dữ liệu ảnh |
| | SDA / MOSI | **GPIO 23**| SPI MOSI | Đường truyền dữ liệu hình ảnh SPI |
| | SCK / CLK | **GPIO 18**| SPI Clock | Đường xung nhịp SPI |
| | LED | **3.3V** | Backlight | Đèn nền màn hình (bật sáng liên tục) |
| **Đồng hồ RTC DS3231** | SDA | **GPIO 21**| I2C SDA | Đường truyền dữ liệu thời gian thực |
| (Độ chính xác cao TCXO) | SCL | **GPIO 22**| I2C SCL | Đường xung nhịp I2C |
| | VCC, GND | **3.3V / GND**| Nguồn | Kèm pin nuôi dự phòng CR2032 khi mất điện |

---

### 2.2. Trạm Slave 1 (Phòng 1: Tủ Điện Phân Phối Chính - ID = 1)
| Khối chức năng | Linh kiện | GPIO ESP32 | Chế độ chân | Vai trò & Giải thuật xử lý |
| :--- | :--- | :---: | :--- | :--- |
| **Đo dòng điện xoay chiều** | ACS712-20A | **GPIO 34** | ADC1_CH6 (Input) | Lấy mẫu tích phân sóng sin trong 40ms để tính $I_{rms}$ |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital In/Out | Giám sát nhiệt độ và độ ẩm bên trong khoang tủ điện |
| **Cảm biến khói/khí cháy** | MQ-2 | **GPIO 36** | SENSOR_VP (ADC1) | Cảnh báo chập điện, phát nhiệt sinh khói và khí gas |
| **Tiếp điểm đóng cắt tải** | Relay 1 | **GPIO 18** | Output (Active HIGH)| Đóng/ngắt quạt tản nhiệt và phụ tải tủ điện |
| **Còi báo động sự cố** | Active Buzzer | **GPIO 13** | Output (Active HIGH)| Phát âm thanh báo động khẩn cấp (Tự tắt sau 5 giây) |
| **Nút nhấn vật lý đa năng** | Push Button BT1| **GPIO 4** | Input Pullup | Bật/tắt tải tại chỗ hoặc Reset sự cố / Tắt còi khẩn cấp |
| **LED trạng thái** | LED Onboard | **GPIO 2** | Output | Sáng khi Relay 1 BẬT, nhấp nháy khi có sự cố quá tải |
| **Cổng LoRa UART2** | LoRa E32 TXD | **GPIO 16** | RX2 (Input) | Nhận khung Modbus từ Gateway |
| | LoRa E32 RXD | **GPIO 17** | TX2 (Output) | Phản hồi khung Modbus về Gateway |
| **Cụm DIP Switch 4-bit** | SW1 (Bit 1) | **GPIO 35** | Input | **Gạt ON (Nối GND) $\rightarrow$ Cố định Slave ID = 1** |
| | SW2, SW3, SW4 | GPIO 32, 33, 25| Input | Gạt OFF |

---

### 2.3. Trạm Slave 2 (Phòng 2: Phân Xưởng Sản Xuất - ID = 2)
| Khối chức năng | Linh kiện | GPIO ESP32 | Chế độ chân | Vai trò & Giải thuật xử lý |
| :--- | :--- | :---: | :--- | :--- |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital In/Out | Giám sát môi trường làm việc của công nhân |
| **Cảm biến khói/khí độc** | MQ-2 | **GPIO 36** | ADC1_CH0 (Input) | Phát hiện rò rỉ khí gas công nghiệp, khói hàn xưởng |
| **Hệ thống làm mát xưởng** | Relay 2 | **GPIO 21** | Output (Active HIGH)| Điều khiển dàn quạt làm mát công nghiệp |
| **Còi báo động môi trường** | Active Buzzer | **GPIO 13** | Output (Active HIGH)| Cảnh báo môi trường nguy hại cho công nhân |
| **Nút nhấn xưởng** | Push Button BT2| **GPIO 19** | Input Pullup | Đảo trạng thái quạt xưởng tại chỗ / Tắt còi |
| **Cổng LoRa UART2** | LoRa E32 TX/RX | **GPIO 16, 17** | Serial2 (9600 8N1) | Giao tiếp Modbus RTU ID = 2 |
| **Cụm DIP Switch 4-bit** | SW2 (Bit 2) | **GPIO 32** | Input | **Gạt ON (Nối GND) $\rightarrow$ Cố định Slave ID = 2** |

---

### 2.4. Trạm Slave 3 (Phòng 3: Kho Bảo Quản Thành Phẩm - ID = 3)
| Khối chức năng | Linh kiện | GPIO ESP32 | Chế độ chân | Vai trò & Giải thuật xử lý |
| :--- | :--- | :---: | :--- | :--- |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital In/Out | Đo độ ẩm chống ẩm mốc thùng hàng, bao bì |
| **Cảm biến báo cháy** | MQ-2 | **GPIO 36** | ADC1_CH0 (Input) | Phát hiện khói gas báo cháy sớm trong kho |
| **Máy hút ẩm/thông gió** | Relay 3 | **GPIO 23** | Output (Active HIGH)| Điều khiển hệ thống hút ẩm kho hàng |
| **Còi báo cháy kho** | Active Buzzer | **GPIO 13** | Output (Active HIGH)| Phát còi hú báo cháy nổ kho |
| **Nút nhấn kho** | Push Button BT3| **GPIO 22** | Input Pullup | Bật/tắt máy hút ẩm tại chỗ / Tắt còi |
| **Cổng LoRa UART2** | LoRa E32 TX/RX | **GPIO 16, 17** | Serial2 (9600 8N1) | Giao tiếp Modbus RTU ID = 3 |
| **Cụm DIP Switch 4-bit** | SW3 (Bit 3) | **GPIO 33** | Input | **Gạt ON (Nối GND) $\rightarrow$ Cố định Slave ID = 3** |

---

### 2.5. Nguyên lý hoạt động của các cảm biến và linh kiện cốt lõi
1. **Cảm biến dòng ACS712-20A:** Hoạt động dựa trên hiệu ứng Hall. Dòng điện tải xoay chiều chạy qua cuộn dây đồng tích hợp bên trong tạo ra từ trường tỷ lệ thuận, biến đổi thành điện áp xoay chiều có độ nhạy $100\text{ mV/A}$ quanh điểm tĩnh $V_{CC}/2 \approx 2.5\text{V}$. Cách ly điện quang và cách ly từ trường lên tới 2.1 kV RMS.
2. **Cảm biến khí gas / khói MQ-2:** Sử dụng chất bán dẫn nhạy khí dioxide thiếc ($SnO_2$). Trong không khí sạch, độ dẫn điện thấp. Khi gặp khói hoặc các khí cháy ($CH_4, C_4H_{10}, LPG, CO$), nồng độ khí càng cao thì điện trở cảm biến càng giảm, làm tăng điện áp analog đầu ra đưa về chân ADC của ESP32.
3. **Cảm biến nhiệt ẩm DHT11:** Gồm một thành phần đo độ ẩm cảm kháng polymer và một nhiệt điện trở NTC. Tích hợp chip chuyển đổi ADC và truyền thông dữ liệu số nối tiếp qua 1 dây đơn (Single-Bus Interface).
4. **IC thời gian thực DS3231:** Tích hợp bộ dao động thạch anh bù nhiệt độ (TCXO) có độ chính xác cao $\pm 2\text{ ppm}$ (sai số $< 1$ phút/năm), giao tiếp qua bus I2C.
5. **Màn hình TFT LCD ST7735 1.8":** Màn hình màu độ phân giải $128 \times 160$ điểm ảnh, màu sắc 16-bit RGB565 (65.536 màu), giao tiếp SPI tốc độ cao.
6. **Module LoRa E32-433T20D:** Dựa trên chip Semtech SX1278, công nghệ điều chế trải phổ LoRa, công suất phát 20 dBm (100 mW), độ nhạy thu $-130\text{ dBm}$, tích hợp vi điều khiển nhúng chuyển đổi tự động UART $\leftrightarrow$ LoRa.

---

## 3. GIAO THỨC TRUYỀN THÔNG MODBUS RTU OVER LORA 433MHZ

### 3.1. Cấu hình tầng vật lý LoRa E32-433T20D
* **Tần số sóng mang:** 433 MHz (Kênh RF mặc định `0x17`)
* **Công suất phát:** 20 dBm (100 mW)
* **Baudrate UART:** 9600 bps, 8 Data bits, Không kiểm tra chẵn lẻ, 1 Stop bit (**8N1**)
* **Chế độ hoạt động:** Transparent Transmission (Truyền trong suốt, M0 = 0, M1 = 0)
* **Cự ly truyền thực nghiệm:** 500m – 1200m xuyên qua 3-4 sàn bê tông cốt thép.

---

### 3.2. Cấu trúc khung truyền Modbus RTU & Thuật toán kiểm tra lỗi CRC16
Tất cả các bản tin truyền trên đường truyền LoRa đều tuân thủ định dạng chuẩn Modbus RTU:

$$\text{[Slave ID (1 Byte)]} + \text{[Function Code (1 Byte)]} + \text{[Data Block (N Bytes)]} + \text{[CRC16 Low (1 Byte)]} + \text{[CRC16 High (1 Byte)]}$$

* **Function Code 01 (0x01) - Read Coils:** Đọc trạng thái tiếp điểm nhị phân (Relay và Buzzer).
* **Function Code 03 (0x03) - Read Holding Registers:** Đọc dữ liệu cảm biến đo đạc và các giá trị ngưỡng cài đặt hiện hành.
* **Function Code 05 (0x05) - Write Single Coil:** Ghi bật/tắt tiếp điểm Relay hoặc Còi (`0xFF00` là BẬT, `0x0000` là TẮT).
* **Function Code 16 (0x10) - Write Multiple Registers:** Ghi ngưỡng cài đặt số thực dạng Float 32-bit ABCD.
* *(Ghi chú: Function Code 06 (FC06, `WRITE_HOLD_REGISTER`) được sử dụng tự động cho các Node kiểu SIGNED hoặc UNSIGNED (1 thanh ghi 16-bit), trong khi Function Code 16 (FC16, `WRITE_MULT_REGISTERS`) được sử dụng cho các Node kiểu Float/Long 32-bit (2 thanh ghi liên tiếp). Firmware Gateway tự chọn FC phù hợp dựa trên `NodeDataType`).*
* **Thuật toán kiểm tra lỗi CRC16 Modbus:** Đa thức chuẩn `0xA001`, Giá trị khởi tạo `0xFFFF`.

---

### 3.3. Định dạng biểu diễn số thực Float 32-bit ABCD (IEEE-754)
Mỗi giá trị đo lường số thực (như dòng điện `1.5A`, nhiệt độ `29.5°C`, ngưỡng dòng `3.0A`) chiếm 32-bit (4 Bytes), tương ứng với **2 thanh ghi 16-bit liên tiếp**:
* **Word 0 (High Word):** Chứa Byte A (Bits 31-24) và Byte B (Bits 23-16).
* **Word 1 (Low Word):** Chứa Byte C (Bits 15-8) và Byte D (Bits 7-0).

```cpp
// Thuật toán giải mã 2 Registers 16-bit thành Float 32-bit IEEE-754 (Big-Endian ABCD):
uint16_t reg0 = raw_registers[0];
uint16_t reg1 = raw_registers[1];
uint32_t combined = ((uint32_t)reg0 << 16) | reg1;
float value = *((float*)&combined);
```

---

### 3.4. Bản đồ thanh ghi chuẩn hóa chi tiết cả 3 Slave (Register Maps)

#### 📌 Slave 1 (ID = 1, Tủ Điện Phân Phối Chính):
| Tên Node | Loại Modbus | Đ/c Logic | Đ/c Reg (Dec) | Kiểu dữ liệu | Tỉ lệ Scale | Đơn vị | Quyền |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_0** | Coil (FC1/5) | `0x0000` | 0 | Boolean | - | Trạng thái Relay 1 | Read / Write |
| **Buzzer_0** | Coil (FC1/5) | `0x0001` | 1 | Boolean | - | Trạng thái Còi 1 | Read / Write |
| **Current** | Holding Reg (FC3) | `0x0000` | 0 & 1 | Float ABCD | `x * 0.1` | **Ampe (A)** | Read Only |
| **Temperature** | Holding Reg (FC3) | `0x0002` | 2 & 3 | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity** | Holding Reg (FC3) | `0x0004` | 4 & 5 | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_0** | Holding Reg (FC3) | `0x0006` | 6 & 7 | Float ABCD | 1.0 | **ADC (0-4095)** | Read Only |
| **Current_Limit**| Holding Reg (FC3/16)| `0x0008` | 8 & 9 | Float ABCD | 1.0 | **Ampe (A)** | Read / Write |
| **Gas_Limit** | Holding Reg (FC3/16)| `0x000A` | 10 & 11| Float ABCD | 1.0 | **ADC** | Read / Write |
| **Temp_Limit** | Holding Reg (FC3/16)| `0x000C` | 12 & 13| Float ABCD | 1.0 | **°C** | Read / Write |

#### 📌 Slave 2 (ID = 2, Phân Xưởng Sản Xuất):
| Tên Node | Loại Modbus | Đ/c Logic | Đ/c Reg (Dec) | Kiểu dữ liệu | Tỉ lệ Scale | Đơn vị | Quyền |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_1** | Coil (FC1/5) | `0x0000` | 0 | Boolean | - | Trạng thái Relay 2 | Read / Write |
| **Buzzer_1** | Coil (FC1/5) | `0x0001` | 1 | Boolean | - | Trạng thái Còi 2 | Read / Write |
| **Temperature1**| Holding Reg (FC3) | `0x0000` | 0 & 1 | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity1** | Holding Reg (FC3) | `0x0002` | 2 & 3 | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_1** | Holding Reg (FC3) | `0x0004` | 4 & 5 | Float ABCD | 1.0 | **ADC (0-4095)** | Read Only |
| **Temp_Limit** | Holding Reg (FC3/16)| `0x0006` | 6 & 7 | Float ABCD | 1.0 | **°C** | Read / Write |
| **Gas_Limit** | Holding Reg (FC3/16)| `0x0008` | 8 & 9 | Float ABCD | 1.0 | **ADC** | Read / Write |

#### 📌 Slave 3 (ID = 3, Kho Bảo Quản Thành Phẩm):
| Tên Node | Loại Modbus | Đ/c Logic | Đ/c Reg (Dec) | Kiểu dữ liệu | Tỉ lệ Scale | Đơn vị | Quyền |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_2** | Coil (FC1/5) | `0x0000` | 0 | Boolean | - | Trạng thái Relay 3 | Read / Write |
| **Buzzer_2** | Coil (FC1/5) | `0x0001` | 1 | Boolean | - | Trạng thái Còi 3 | Read / Write |
| **Temperature2**| Holding Reg (FC3) | `0x0000` | 0 & 1 | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity2** | Holding Reg (FC3) | `0x0002` | 2 & 3 | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_2** | Holding Reg (FC3) | `0x0004` | 4 & 5 | Float ABCD | 1.0 | **ADC (0-4095)** | Read Only |
| **Hum_Limit** | Holding Reg (FC3/16)| `0x0006` | 6 & 7 | Float ABCD | 1.0 | **%** | Read / Write |
| **Gas_Limit** | Holding Reg (FC3/16)| `0x0008` | 8 & 9 | Float ABCD | 1.0 | **ADC** | Read / Write |
| **Temp_Limit** | Holding Reg (FC3/16)| `0x000A` | 10 & 11| Float ABCD | 1.0 | **°C** | Read / Write |

---

## 4. CƠ CHẾ TỰ TRỊ TẠI BIÊN & THUẬT TOÁN RƠ-LE BẢO VỆ THÔNG MINH (SLAVES)

Mỗi bo mạch Slave là một **Rơ-le số tự trị thông minh (Smart Autonomous Edge Protection)**:

### 4.1. Lưu trữ ngưỡng động vào Flash NVS (`Preferences`)
* Khi nhận lệnh Modbus FC16 từ Gateway, hàm xử lý giải mã giá trị Float và lưu ngay vào Flash NVS thông qua namespace `"slave_cfg"`:
  ```cpp
  Preferences prefs;
  prefs.begin("slave_cfg", false);
  prefs.putFloat("cur_lim", g_current_trip_threshold);
  prefs.end();
  ```
* Khi Slave bị ngắt nguồn hoặc khởi động lại, ngưỡng được đọc lại từ Flash. Nếu mất hoàn toàn kết nối LoRa/Gateway, Slave vẫn tự lấy mẫu, tự so sánh và tự động nhảy tiếp điểm Relay bảo vệ độc lập.

---

### 4.2. Thuật toán đo dòng xoay chiều AC True-RMS (ACS712) & Lọc trôi điểm 0
Cảm biến ACS712-20A cho điện áp xoay chiều hình sin quanh mốc offset 2.5V. Thuật toán lấy mẫu liên tục trong 40ms (chính xác 2 chu kỳ sóng điện lưới 50Hz):
$$\Delta t = 40\text{ ms (2 chu kỳ 50Hz)}$$
$$V_{pp} = \frac{(ADC_{max} - ADC_{min}) \times 3.3\text{V}}{4095}$$
$$V_{rms} = \frac{V_{pp}}{2} \times \frac{1}{\sqrt{2}} = \frac{V_{pp}}{2} \times 0.7071$$
$$I_{rms} = \frac{V_{rms} \times 1000\text{ mV}}{100\text{ mV/A (Độ nhạy ACS712-20A)}}$$
* **Bộ lọc trôi điểm 0 (Deadband Filter):** Nếu $I_{rms} < 0.15\text{A}$, hệ thống tự động ép về $0.0\text{A}$ để triệt tiêu hoàn toàn nhiễu dao động nền của bộ chuyển đổi ADC trên ESP32.

---

### 4.3. Thuật toán lọc dòng khởi động (Inrush Blanking 300ms)
Khi tiếp điểm Relay vừa đóng vào tải cảm ứng (quạt công nghiệp, máy biến áp), xuất hiện dòng nạp đỉnh tức thời gấp 3-5 lần định mức.
* Thuật toán cài đặt hằng số `INRUSH_BLANKING_MS = 300ms`. Trong 300ms đầu tiên sau khi đóng relay, thuật toán bảo vệ quá dòng tạm thời bỏ qua xung dòng này, triệt tiêu hoàn toàn hiện tượng nhảy rơ-le sai (False-Tripping).

---

### 4.4. Cắt tải tức thời (< 100ms) & Thuật toán khóa giữ đỉnh sự cố (Peak Hold)
* Khi dòng tải đo được vượt ngưỡng bảo vệ ($I > I_{limit}$, ví dụ tăng lên 5.5A khi ngưỡng là 5.0A):
  1. Lập tức nhả tiếp điểm Relay: `digitalWrite(PIN_RELAY, LOW)` (thời gian tác động < 100ms).
  2. Kích hoạt còi hú báo động sự cố: `digitalWrite(PIN_BUZZER, HIGH)`.
  3. Bật cờ sự cố: `g_overcurrent_trip = true`.
  4. **Khóa giữ giá trị đỉnh (Peak Hold):** Dù tiếp điểm Relay đã nhả và dòng thực tế qua cảm biến lập tức tụt về 0A, thanh ghi Modbus `Current` vẫn được **giữ nguyên ở con số 5.5A** trong suốt thời gian báo động. Điều này giúp Gateway kịp đọc được dòng sự cố qua LoRa và hiển thị rõ ràng lên App điện thoại cũng như màn hình TFT.

---

### 4.5. Hẹn giờ tự ngắt còi sự cố 5 giây (Auto-Mute) & Phục hồi an toàn
* Còi báo động được lập trình tự động ngắt sau **5 giây** (`TRIP_BUZZER_DURATION_MS = 5000ms`) để tránh gây ô nhiễm tiếng ồn và hoảng loạn trong xưởng.
* Hết 5 giây: Còi tự tắt, cờ trip được giải phóng, dòng điện hiển thị trở về 0.0A (màu tím an toàn trên App). **Relay vẫn được giữ ở trạng thái TẮT** cho đến khi người dùng chủ động kiểm tra tải và bật lại.

---

### 4.6. Nút nhấn cơ đa năng tại chỗ (GPIO 4 / 19 / 22)
* **Khi hoạt động bình thường:** Bấm nút để đảo trạng thái Relay (BẬT $\leftrightarrow$ TẮT) tại chỗ mà không cần mạng.
* **Khi đang có sự cố hoặc còi đang hú:** Bấm nút đóng vai trò là **Nút Reset Khẩn Cấp (Emergency Reset & Mute)**, ngắt còi hú ngay lập tức, giải phóng khóa sự cố và đưa hệ thống về trạng thái sẵn sàng.

---

### 4.7. Web Server AP cục bộ cứu hộ tại từng Slave (Dashboard nhúng)
Mỗi trạm Slave đều phát một mạng WiFi Access Point riêng kèm một giao diện Web Dashboard đồ họa nhúng sẵn trong bộ nhớ Flash (`IP: 192.168.4.1`, Password: `12345678`):

| Trạm | AP SSID | Chức năng Dashboard |
| :--- | :--- | :--- |
| **Slave 1** | `Slave1_TuDien` | Giám sát dòng điện, nhiệt ẩm, gas, điều khiển Relay 1 |
| **Slave 2** | `Slave2_XuongSanXuat` | Giám sát nhiệt ẩm xưởng, nồng độ khí gas, điều khiển Relay 2 (Quạt làm mát) |
| **Slave 3** | `Slave3_KhoHang` | Giám sát nhiệt ẩm kho, khói gas báo cháy, điều khiển Relay 3 (Hút ẩm) |

Mỗi Dashboard cung cấp 3 REST API cục bộ:
* `GET /api/status` → Trả về JSON: `{temp, hum, gas, relay, alarm, slave_id}` — cập nhật tự động mỗi **1.2 giây** qua JavaScript `setInterval`.
* `POST /api/relay` → Đảo trạng thái Relay tại chỗ (Toggle ON ↔ OFF).
* `POST /api/buzzer` → Tắt còi báo động (Alarm Mute).

Giao diện Web được nhúng trực tiếp vào bộ nhớ Flash dưới dạng chuỗi `PROGMEM` (khoảng 450 dòng HTML/CSS/JS mỗi Slave), thiết kế responsive cho điện thoại với giao diện dark-mode hiện đại, thanh tiến trình (progress bar) trực quan cho từng đại lượng đo, biểu tượng SVG đồ họa và banner cảnh báo khẩn cấp tự động hiện khi phát hiện sự cố gas/khói.

---

## 5. KIẾN TRÚC FIRMWARE GATEWAY TRUNG TÂM (FREERTOS DUAL-CORE)

```
                 ┌─────────────────────────────────────────────────────────┐
                 │                ESP32 FREERTOS DUAL CORE                 │
                 ├────────────────────────────┬────────────────────────────┤
                 │      CORE 0 (Network)      │    CORE 1 (Modbus Realtime)│
                 ├────────────────────────────┼────────────────────────────┤
                 │ • wifi_manager             │ • modbus_task (Master RTU) │
                 │ • mqtt_task (Pub/Sub)      │ • Block Optimizer Poller   │
                 │ • web_server (Async HTTP)  │ • FreeRTOS Write Queue     │
                 │ • display_task (ST7735)    │ • linkage_engine (Logic)   │
                 │ • rtc_manager (DS3231)     │ • schedule_engine (RTC)    │
                 └────────────────────────────┴────────────────────────────┘
                                        ▲               │
                                        │   g_cfg_mutex │
                                        └───────────────┘
```

### 5.1. Phân chia tác vụ 2 nhân độc lập Core 0 & Core 1
* **Core 1 (Industrial Real-Time):** Chạy tác vụ `modbus_task` ưu tiên cao. Thực hiện quét tuần tự 3 trạm Slave qua sóng LoRa, giám sát timeout và thực thi hàng đợi ghi lệnh điều khiển.
* **Core 0 (Network & Interface):** Quản lý kết nối WiFi Station, duy trì MQTT client kết nối lên Cloud, phục vụ Web Server nội bộ cứu hộ, cập nhật thời gian từ RTC DS3231 và render giao diện đồ họa lên màn hình LCD TFT 1.8".

#### WiFi Dual-Mode (Station + Access Point đồng thời)
Gateway khởi tạo WiFi ở chế độ `WIFI_AP_STA` — phát mạng AP riêng **đồng thời** kết nối vào mạng WiFi hạ tầng:
* **Station Mode:** Kết nối vào WiFi router có Internet để đẩy dữ liệu MQTT lên Cloud. Thử tối đa 40 lần (20 giây) trước khi từ bỏ. Tắt chế độ tiết kiệm năng lượng WiFi (`WiFi.setSleep(false)`) để tối đa hóa độ nhạy anten.
* **AP Mode:** Luôn phát mạng WiFi riêng (mặc định SSID: `Modbus_Gateway`, Password: `12345678`, IP: `192.168.4.1`) cho phép kỹ thuật viên truy cập Web Server cấu hình ngay cả khi không có WiFi hạ tầng.
* Nếu không có SSID WiFi nào được lưu, Gateway chỉ hoạt động ở chế độ AP thuần túy.

#### Hệ thống cấu hình NVS (Non-Volatile Storage) toàn cục
Toàn bộ tham số vận hành được lưu trữ bền vững vào bộ nhớ Flash NVS của ESP32 qua thư viện `Preferences`, chia thành 2 namespace:

**Namespace `"config"`** — Tham số chung:
| Khóa NVS | Giá trị mặc định | Mô tả |
| :--- | :---: | :--- |
| `wifi_ssid` / `wifi_pass` | `""` (rỗng) | SSID và mật khẩu WiFi hạ tầng |
| `ap_ssid` / `ap_password` / `ap_ip` | `Modbus_Gateway` / `12345678` / `192.168.4.1` | Cấu hình WiFi AP riêng |
| `mqtt_broker` | `broker.hivemq.com` | Địa chỉ MQTT Broker |
| `mqtt_port` | `1883` | Cổng MQTT (1883 = TCP, 8883 = TLS) |
| `mqtt_user` / `mqtt_pass` | `""` | Xác thực MQTT Broker |
| `device_id` | `esp32_modbus` | Client ID duy nhất trên MQTT Broker |
| `topic_pub` / `topic_sub` | `modbus/data` / `modbus/write` | Topic MQTT publish và subscribe |
| `mqtt_enabled` | `true` | Bật/tắt kết nối MQTT Cloud |
| `mqtt_keepalive` | `60` giây | Chu kỳ gửi PING giữ sống kết nối MQTT |
| `mqtt_reconnect` | `10` giây | Thời gian chờ trước khi thử kết nối lại MQTT |
| `mqtt_pub_qos` / `mqtt_sub_qos` | `0` | Mức chất lượng dịch vụ MQTT (QoS 0/1/2) |
| `report_interval` | `2000` ms | Chu kỳ gửi dữ liệu Telemetry (tối thiểu 500ms, tối đa 60000ms) |
| `configured` | `false` | Cờ đánh dấu hệ thống đã được cấu hình lần đầu |

**Namespace `"mqtt_certs"`** — Chứng chỉ TLS bảo mật:
| Khóa NVS | Mô tả |
| :--- | :--- |
| `ca_cert_pem` | Nội dung chứng chỉ CA dạng PEM (Base64 text) |
| `cert_filename` | Tên file chứng chỉ đã tải lên (ví dụ: `ca.crt`) |

Hệ thống tự phát hiện và xóa dữ liệu `mqtt_broker` bị hỏng (chứa ký tự `?`, `@`, hoặc khoảng trắng) khi khởi động.

### 5.2. Khóa bảo vệ đồng bộ tài nguyên Mutex (`g_cfg_mutex`)
Cấu trúc dữ liệu cấu hình toàn cục `AppConfig` được bảo vệ bởi Mutex của FreeRTOS. Khi Core 0 nhận được cấu hình mới qua MQTT hoặc Web, Core 0 khóa Mutex trước khi ghi đè; Core 1 phải chờ mở khóa mới duyệt danh sách thanh ghi. Điều này triệt tiêu hoàn toàn nguy cơ tranh chấp tài nguyên (Race Condition) và ngăn chặn việc ESP32 bị Crash (Panic Reboot).

### 5.3. Bộ gom cụm thanh ghi thông minh (Block Optimizer Poller)
Thay vì gửi từng lệnh đọc lẻ tẻ cho từng biến đo, thuật toán Poller của Gateway tự động nhóm các thanh ghi liên tiếp có cùng Function Code (ví dụ Holding Registers từ 0 đến 7) để phát 1 lệnh đọc khối duy nhất (**FC03, Start = 0, Length = 8**). Thuật toán này giảm **75% lưu lượng phát sóng LoRa**, tăng tuổi thọ module RF và rút ngắn chu kỳ quét toàn bộ 3 trạm xuống chỉ còn 1.5 - 2.0 giây.

### 5.4. Hàng đợi ghi bất đồng bộ ưu tiên (FreeRTOS Write Queue)
Khi người dùng bấm nút trên App, lệnh ghi được Core 0 đẩy ngay vào hàng đợi `modbusWriteQueue`. Core 1 sẽ tạm hoãn chu kỳ đọc tuần tự để ưu tiên phát ngay lệnh ghi xuống Slave trong vòng < 200ms, mang lại trải nghiệm điều khiển tức thì.

#### Giới hạn hệ thống và hàng đợi FreeRTOS
| Thông số | Giá trị | Mô tả |
| :--- | :---: | :--- |
| `MAX_PORTS` | 1 | Số cổng serial (Serial2 duy nhất) |
| `MAX_SLAVES_PER_PORT` | 4 | Tối đa 4 Slave trên 1 bus LoRa |
| `MAX_NODES_PER_SLAVE` | 15 | Tối đa 15 biến đo/điều khiển mỗi Slave |
| `MAX_BLOCKS_PER_SLAVE` | 8 | Tối đa 8 khối đọc gom nhóm mỗi Slave |
| `modbusWriteQueue` | 10 phần tử | Hàng đợi lệnh ghi Relay/Ngưỡng |
| `modbusRawQueue` | 5 phần tử (512 byte/mỗi) | Hàng đợi lệnh JSON thô từ MQTT |
| `mqttFeedbackQueue` | 8 phần tử (128 byte/mỗi) | Hàng đợi phản hồi ghi thành công/thất bại |

#### Cơ chế giám sát kết nối Slave (Connectivity Tracking)
* **Phát hiện offline:** Nếu một Slave không phản hồi **5 lần liên tiếp** (`g_slave_consecutive_errors ≥ 5`), Gateway tự động đánh dấu Slave là `OFFLINE`, hủy hiệu lực tất cả node và trigger bản tin MQTT cập nhật trạng thái.
* **Backoff thông minh:** Slave đã offline sẽ bị bỏ qua trong **10 giây** trước khi thử lại, tránh lãng phí thời gian quét trên bus LoRa.
* **Tự động phục hồi:** Khi Slave phản hồi lại, counter lỗi reset về 0 và trạng thái chuyển sang `ONLINE` ngay lập tức.

#### Lọc deadband và công thức nghịch đảo cho ghi
* **Deadband Filter:** Mỗi node có thuộc tính `deadband` — chỉ cập nhật giá trị `last_pub_value` khi chênh lệch so với lần đo trước ≥ deadband. Giúp giảm lưu lượng MQTT và tiết kiệm băng thông.
* **Inverse Formula (`in_form`):** Khi ghi giá trị xuống Slave, Gateway tự động áp dụng công thức nghịch đảo (nếu có) để chuyển đổi từ giá trị thực (°C, A) về giá trị thô mà thanh ghi Modbus yêu cầu.
* **12 kiểu dữ liệu Node:** BIT, SIGNED (int16), UNSIGNED (uint16), 4 kiểu Float (ABCD/BADC/CDAB/DCBA), 4 kiểu Long 32-bit (ABCD/BADC/CDAB/DCBA), TEXT (chuỗi ký tự từ nhiều thanh ghi).

### 5.5. Động cơ liên động (Linkage Engine) & Đồng bộ ngưỡng tự động xuống Slave
* Cấu trúc `LinkageRule`:
  ```cpp
  struct LinkageRule {
      uint8_t  id;
      char     name[32];
      bool     enable;
      char     cond_node[24];      // Tên biến so sánh (Current, Gas_0...)
      char     cond_op[4];         // Toán tử: >, <, >=, <=, ==, !=
      float    cond_value;         // Giá trị ngưỡng so sánh
      LinkageWriteAction actions[4]; // Danh sách hành động (Bật/tắt Coil)
      bool     alert_enable;
      char     alert_topic[64];
  };
  ```
* **Đồng bộ ngưỡng tự động (`linkage_sync_thresholds_to_slaves`):** Khi người dùng lưu kịch bản liên động trên Web, Gateway tự động trích xuất các ngưỡng so sánh và đẩy lệnh Modbus FC16 ghi thẳng vào bộ nhớ Flash NVS của từng Slave tương ứng.

#### Danh sách 13 kịch bản liên động mặc định (linkage.json)
File `data/linkage.json` cấu hình sẵn 13 quy tắc liên động tự động cho cả 3 phòng:

**Phòng 3 (Kho Hàng Hóa):**
| ID | Tên quy tắc | Điều kiện | Hành động | Cảnh báo MQTT |
| :---: | :--- | :--- | :--- | :---: |
| 1 | `KhoP3_ChongAmMoc` | Humidity2 > 75% | Bật Coil_2 (Hút ẩm) | ✅ `high_humidity` |
| 2 | `KhoP3_BaoChayKhoi` | Gas_2 > 2000 ADC | Tắt Coil_2 + Bật Buzzer_2 | ✅ `fire_smoke_alert` CRITICAL |
| 3 | `KhoP3_TatCoiAnToan` | Gas_2 ≤ 1800 ADC | Tắt Buzzer_2 | ❌ |
| 4 | `KhoP3_QuaNhiet` | Temperature2 > 40°C | Bật Coil_2 | ✅ `over_temp` |

**Phòng 2 (Phân Xưởng Sản Xuất):**
| ID | Tên quy tắc | Điều kiện | Hành động | Cảnh báo MQTT |
| :---: | :--- | :--- | :--- | :---: |
| 5 | `XuongP2_LamMat` | Temperature1 > 32°C | Bật Coil_1 (Quạt) | ✅ `high_temp` |
| 6 | `XuongP2_BaoChayGas` | Gas_1 > 2000 ADC | Tắt Coil_1 + Bật Buzzer_1 | ✅ `fire_smoke_alert` CRITICAL |
| 7 | `XuongP2_TatCoiAnToan` | Gas_1 ≤ 1800 ADC | Tắt Buzzer_1 | ❌ |
| 8 | `XuongP2_TatQuatKhiMat` | Temperature1 ≤ 28°C | Tắt Coil_1 | ❌ |

**Phòng 1 (Tủ Điện Chính):**
| ID | Tên quy tắc | Điều kiện | Hành động | Cảnh báo MQTT |
| :---: | :--- | :--- | :--- | :---: |
| 9 | `TuDienP1_QuaTaiDong` | Current > 5.0 A | Tắt Coil_0 + Bật Buzzer_0 | ✅ `over_current` CRITICAL |
| 10 | `TuDienP1_QuaNhiet` | Temperature > 45°C | Bật Coil_0 (Quạt tủ) | ✅ `over_temp` |
| 11 | `TuDienP1_BaoChayKhoi` | Gas_0 > 2000 ADC | Tắt Coil_0 + Bật Buzzer_0 | ✅ `fire_smoke_alert` CRITICAL |
| 12 | `TuDienP1_TatCoiAnToan` | Gas_0 ≤ 1800 ADC | Tắt Buzzer_0 | ❌ |
| 13 | `TuDienP1_TatQuatKhiNguoi` | Temperature ≤ 38°C | Tắt Coil_0 | ❌ |

Mỗi quy tắc hỗ trợ thuộc tính `periodic_enable` (kiểm tra theo chu kỳ `interval_ms`) và `alert_enable` (tự động bắn MQTT alert khi kích hoạt).

### 5.6. Động cơ lập lịch thời gian thực (Schedule Engine & DS3231)
* Cấu trúc `ScheduleRule`: Hỗ trợ mặt nạ 7 ngày trong tuần (`days` bitmask: bit 0 = Thứ 2 đến bit 6 = Chủ Nhật), giờ bật (`on_hour:on_min`), giờ tắt (`off_hour:off_min`).
* Tích hợp cờ chống bắn lệnh lặp (`on_fired`, `off_fired`, `last_fire_day`), đảm bảo trong một phút chỉ thực hiện lệnh đúng một lần.

#### Hệ thống đồng hồ thời gian thực 3 tầng dự phòng (RTC Manager)
Chip DS3231 kết nối qua I2C (SDA = GPIO 21, SCL = GPIO 22, địa chỉ `0x68`, tốc độ 100 kHz). Hệ thống thời gian được thiết kế với **3 tầng nguồn thời gian dự phòng** để không bao giờ mất mốc giờ:

1. **Nguồn 1 — Chip phần cứng DS3231 (Pin CR2032):** Ưu tiên cao nhất. Chip được nuôi bằng pin đồng xu CR2032 khi mất điện chính. Hệ thống thử quét I2C tối đa 5 lần khi khởi động (đảm bảo ổn định điện áp cold boot), đọc 7 thanh ghi thời gian thô (0x00–0x06) để chẩn đoán, và kiểm tra cờ dừng dao động OSF (bit 7 thanh ghi Status 0x0F).
2. **Nguồn 2 — Bộ nhớ Flash NVS ESP32:** Nếu chip DS3231 bị mất giờ hoàn toàn (năm reset về 2000), hệ thống khôi phục mốc giờ từ Unix timestamp đã lưu trong namespace `"rtctime"` của Flash NVS. Mốc này được sao lưu tự động **mỗi 10 phút** bởi hàm `rtc_loop()`.
3. **Nguồn 3 — Compile Time:** Phương án cuối cùng nếu cả DS3231 lẫn Flash NVS đều chưa từng có mốc giờ hợp lệ (≥ 2024).

Hàm đọc giờ `rtc_get_datetime()` cũng có 3 tầng dự phòng an toàn thread-safe (Mutex timeout 50ms):
1. Đọc trực tiếp từ chip DS3231 → 2. Đọc từ bộ định thời POSIX nội bộ ESP32 → 3. Ngoại suy từ `millis()` cộng vào mốc hợp lệ gần nhất.

Hàm `rtc_set_epoch()` tự động chuyển đổi UTC timestamp sang **giờ Việt Nam (UTC+7)** trước khi ghi vào DS3231. Sau khi ghi, hệ thống đọc lại chip để xác minh sai lệch ≤ 2 giây.

Có thể cài đặt giờ qua Serial Monitor: `time:reset` hoặc `time:YYYY-MM-DD HH:MM:SS`.

#### Dữ liệu cấu hình lịch trình mẫu (schedule.json)
File `data/schedule.json` lưu trữ 2 lịch trình mẫu:
| ID | Tên | Ngày | Giờ bật | Giờ tắt | Hành động |
| :---: | :--- | :--- | :---: | :---: | :--- |
| 1 | `HutAmDem_KhoP3` | Hàng ngày (1-7) | 21:00 | 05:00 | Bật Coil_2 (Hút ẩm kho P3) |
| 2 | `ThongGioCaNgay_XuongP2` | T2–T7 (2-7) | 07:30 | 17:30 | Bật Coil_1 (Quạt xưởng P2) |

### 5.7. Động cơ tính toán công thức toán học thời gian thực (Formula Engine & TinyExpr)
Tích hợp thư viện **TinyExpr** biên dịch biểu thức đại số ngay tại runtime:
* Cho phép người dùng cấu hình công thức toán học tùy ý trong file cấu hình JSON (ví dụ: `x * 0.1`, `(x - 500) / 10`, `x * 1.8 + 32`).
* Hàm `formula_apply(expr, raw)` tự động phân tích cú pháp chuỗi ký tự thành cây biểu thức nhị phân và tính toán ra giá trị thực tế của cảm biến.

### 5.8. Giao diện đồ họa màn hình màu LCD TFT ST7735 1.8 inch
Cấu hình xoay dọc 180 độ (`setRotation(2)`), chia thành 5 vùng thông tin trực quan:
* **Header (Xanh dương):** `IoT GATEWAY`
* **Vùng Thời gian (Trắng):** `Time: HH:MM:SS` và `Date: YYYY-MM-DD` cập nhật từng giây từ RTC DS3231.
* **Vùng Mạng (Xanh/Đỏ):** `WiFi: <SSID>` / `Disconnected`, `IP: <ip>` / `AP: <ap_ip>`, `MQTT: CONNECTED` / `DISCONNECTED`.
* **Vùng Trạng thái 3 Trạm (Vàng):** Danh sách 3 trạm Slave kèm nhãn `ONLINE` (Xanh lá) hoặc `OFFLINE` (Đỏ).
* **Footer (Xanh đen):** `LoRa 9600 | 1.8" TFT`.

### 5.9. Hệ thống lưu trữ tệp tin LittleFS & Danh mục 26 REST APIs Web Server nội bộ
Bộ nhớ Flash ESP32 dành **1.375 MB** cho hệ thống tệp LittleFS, chứa giao diện Web nén `index.html.gz` (26 KB) và toàn bộ 26 REST API phục vụ cấu hình không cần nạp lại code:
* **Hệ thống & Xác thực:** `GET /`, `POST /api/auth`, `GET /api/dashboard`, `POST /api/reboot`, `POST /api/reload`, `GET /api/debug`.
* **Cấu hình WiFi & AP:** `GET /api/scanwifi`, `GET /api/getwificonfig`, `GET /api/saveconfig`, `GET /api/getapconfig`, `GET /api/saveapconfig`.
* **Thời gian RTC DS3231:** `GET /api/time`, `POST /api/time`.
* **Báo cáo & MQTT Cloud:** `GET /api/reportconfig`, `POST /api/reportconfig`, `GET /api/mqttconfig`, `GET /api/savemqtt`, `POST /api/uploadcert`, `GET /api/hascert`, `POST /api/deletecert`.
* **Kịch bản Liên động (Linkage):** `GET /api/linkage`, `POST /api/linkage`.
* **Quản lý Slave (CRUD):** `GET /api/slaves`, `POST /api/slaves`, `PUT /api/slaves`, `DELETE /api/slaves`, `GET /api/slavevalues`.
* **Quản lý Node thanh ghi (CRUD):** `GET /api/nodes`, `POST /api/nodes`, `PUT /api/nodes`, `DELETE /api/nodes`.
* **Lập lịch thời gian (Schedule):** `GET /api/schedule`, `POST /api/schedule`.

---

## 6. HỆ THỐNG CLOUD BACKEND (NODE.JS MQTT-FIREBASE BRIDGE)

Nằm trong thư mục `backend/` của dự án:

### 6.1. Cấu trúc thư mục Backend
```text
backend/
├── index.js          # File mã nguồn chính Node.js
├── package.json      # Danh mục thư viện (mqtt, firebase-admin, dotenv)
├── package-lock.json # Phiên bản phụ thuộc cố định
├── .env              # Biến môi trường bảo mật (MQTT URL, Firebase Private Key)
├── ca.crt            # Chứng chỉ bảo mật SSL/TLS
└── README.md         # Hướng dẫn deploy lên Render/Koyeb & UptimeRobot
```

### 6.2. Cầu nối đồng bộ dữ liệu MQTT ↔ Firebase Realtime Database
Server lắng nghe trên topic `modbus/data`. Khi Gateway đẩy dữ liệu lên:
* Script tự động bóc tách dữ liệu của từng trạm Slave (`Slave_Phong1`, `Slave_Phong2`, `Slave_Phong3`).
* Gán mốc thời gian máy chủ `ServerValue.TIMESTAMP`.
* Ghi dữ liệu vào Firebase Realtime Database theo cấu trúc đường dẫn: `telemetry/{slaveName}/{timestamp}`.

### 6.3. Thuật toán tự động giới hạn và dọn dẹp dữ liệu (50 bản ghi)
Để không bao giờ vượt quá hạn mức miễn phí (Spark Plan) của Firebase:
* Mỗi khi có bản ghi mới được ghi vào, script tự động đếm tổng số bản ghi của Slave đó.
* Nếu số lượng vượt quá **50 bản ghi**, script tự động thực hiện Batch Delete xóa sạch các bản ghi cũ từ vị trí 51 trở đi. Nhờ đó, cơ sở dữ liệu luôn giữ đúng 50 mốc đo lường gần nhất.

### 6.4. Bắn thông báo đẩy khẩn cấp FCM (Firebase Cloud Messaging)
Khi nhận được bản tin trên topic `modbus/alert` hoặc khi trường `alarm` xuất hiện trong dữ liệu:
* Server tạo bản tin thông báo FCM gửi tới topic `alerts` trên Firebase.
* Cấu hình kênh thông báo `high_importance_channel` với độ ưu tiên cao nhất (`priority: 'high'`), tự động đánh thức màn hình khóa của điện thoại và kích hoạt chuông cảnh báo khẩn cấp.

### 6.5. Máy chủ HTTP Healthcheck cổng 8080 & Chống ngủ UptimeRobot 24/7
* Server Node.js mở một cổng HTTP 8080 trả về `{"status":"UP","service":"MQTT-Firebase-Bridge"}`.
* Khi deploy lên các nền tảng Cloud miễn phí như **Render.com** hoặc **Koyeb.com**, dịch vụ thường bị bắt đi ngủ sau 15 phút không có truy cập.
* Hệ thống kết hợp với dịch vụ giám sát **UptimeRobot** cấu hình tự động ping vào URL cổng 8080 này định kỳ **5 phút/lần**, giữ cho Server Cloud luôn thức 24/7.

---

## 7. ỨNG DỤNG DI ĐỘNG FLUTTER (MOBILE APPLICATION)

Nằm trong thư mục `doantotnghiep/`, xây dựng bằng **Flutter SDK ^3.7.2 (Dart)** đa nền tảng.

#### Danh sách thư viện phụ thuộc (pubspec.yaml)
| Thư viện | Phiên bản | Vai trò |
| :--- | :---: | :--- |
| `mqtt_client` | ^10.3.0 | Kết nối socket MQTT Broker |
| `provider` | ^6.1.2 | Quản lý trạng thái (ChangeNotifier) |
| `shared_preferences` | ^2.3.3 | Lưu trữ dữ liệu cục bộ trên thiết bị |
| `uuid` | ^4.5.1 | Sinh Client ID MQTT duy nhất (tránh xung đột) |
| `fl_chart` | ^0.70.2 | Vẽ biểu đồ đường lịch sử dữ liệu |
| `http` | ^1.2.2 | HTTP client gọi Firebase REST API |
| `flutter_local_notifications` | ^18.0.0 | Thông báo cục bộ trên thanh trạng thái |
| `firebase_core` | any | Khởi tạo Firebase SDK |
| `firebase_messaging` | any | Nhận thông báo đẩy FCM từ Cloud |
| `flutter_background_service` | ^5.0.12 | Dịch vụ chạy ngầm 24/7 trên Android |
| `flutter_background_service_android` | ^6.2.6 | Plugin Android cho background service |

#### Lưu trữ cục bộ trên thiết bị (StorageService)
Lớp `StorageService` sử dụng `SharedPreferences` để lưu trữ 4 loại dữ liệu:
| Khóa | Nội dung | Mục đích |
| :--- | :--- | :--- |
| `mqtt_config` | JSON cấu hình MQTT (broker, port, TLS, topics, certificate PEM) | Giữ cấu hình kết nối khi tắt mở App |
| `devices` | JSON danh sách `DeviceConfig` (thiết bị/node đã phát hiện) | Cache danh sách thiết bị Auto-Discovery |
| `live_values` | JSON giá trị đo lường gần nhất | Hiển thị dữ liệu cũ khi mất kết nối |
| `alert_history` | JSON danh sách sự cố đã xảy ra | Nhật ký cảnh báo xem offline |

#### Model cấu hình MQTT trên App (`MqttConfig`)
```dart
class MqttConfig {
  String broker;      // Mặc định: 'broker.hivemq.com'
  int port;           // 1883 (TCP) hoặc 8883 (TLS)
  String clientId;    // UUID tự sinh (tránh xung đột Client ID)
  String username;
  String password;
  bool useTLS;        // Bật/tắt kết nối TLS bảo mật
  String topicPub;    // 'modbus/data' — topic nhận dữ liệu
  String topicSub;    // 'modbus/write' — topic ghi lệnh
  String topicAlert;  // 'modbus/alert' — topic cảnh báo
  String? certificate; // PEM certificate (tùy chọn)
}
```

#### Model lịch trình hẹn giờ trên App (`ScheduleRule`)
```dart
class ScheduleRule {
  int id;
  String name;
  bool enable;
  List<int> days;     // 1 = Thứ Hai, 7 = Chủ Nhật
  String onTime;      // "HH:MM"
  String offTime;     // "HH:MM"
  List<ScheduleAction> actions; // [{slaveId, nodeName, value}]
}
```

### 7.1. Kiến trúc State Management (Provider Pattern)
Ứng dụng sử dụng `ChangeNotifierProvider` (`AppProvider`) quản lý luồng dữ liệu thời gian thực:
* `MqttService`: Quản lý kết nối socket MQTT, tự động kết nối lại khi mất mạng (Auto-Reconnect).
* `AppProvider`: Nhận luồng dữ liệu stream, phân tích cú pháp JSON, quản lý trạng thái khóa Optimistic và phát thông báo cập nhật giao diện (Rebuild UI).

### 7.2. Động cơ Auto-Discovery tự động nhận diện thiết bị và ngưỡng
* Khi kết nối vào MQTT Broker, App lắng nghe bản tin `modbus/data` và tự động bóc tách:
  - Tên các phòng (Slave 1, Slave 2, Slave 3) và trạng thái kết nối (`connected`/`disconnected`).
  - Các node đo lường cảm biến và công tắc điều khiển.
  - Các thông số ngưỡng cài đặt (`Current_Limit`, `Gas_Limit`, `Temp_Limit`, `Hum_Limit`).
* App tự động sinh ra các thẻ phòng và chỉ báo tương ứng mà người dùng không cần phải tạo thiết bị thủ công.

### 7.3. Cơ chế Optimistic UI Locking (Phản hồi tức thời không độ trễ)
Khi người dùng bấm công tắc bật/tắt quạt trên điện thoại:
1. Nút gạt chuyển trạng thái ngay lập tức trên màn hình và bắt đầu xoay vòng tải (Loading spinner).
2. Khóa trạng thái tạm thời trong 5 giây (`_optimisticLockExpiry`).
3. Gửi lệnh JSON `{"type":"WriteModbus","Coil_0":1}` xuống MQTT topic `modbus/control`.
4. Khi nhận bản tin phản hồi `{"node":"Coil_0","status":"success"}` từ Gateway, App dừng vòng xoay và chốt trạng thái thành công. Nếu timeout hoặc thất bại, công tắc tự bật ngược lại trạng thái cũ và hiện SnackBar cảnh báo.

### 7.4. Cài đặt và cập nhật ngưỡng trực tiếp từ xa trên App
* Người dùng có thể **chạm trực tiếp vào bất kỳ thông số ngưỡng nào** (ví dụ: chạm vào con số `1.0 A` của `Current_Limit`) trên giao diện App.
* Một hộp thoại `_showWriteDialog` sẽ bật lên cho phép nhập con số mới (ví dụ `3.5`).
* App gửi lệnh ghi qua MQTT $\rightarrow$ Gateway nhận lệnh phát LoRa FC16 $\rightarrow$ Slave nhận lệnh cập nhật ngưỡng và lưu ngay vào Flash NVS.

### 7.5. Dịch vụ giám sát chạy ngầm 24/7 (Background Alert Service)
* Tích hợp `flutter_background_service_android` và `flutter_local_notifications`.
* Ngay cả khi người dùng vuốt tắt App hoặc điện thoại đang khóa màn hình, dịch vụ chạy ngầm vẫn duy trì kết nối MQTT và tự động so sánh dữ liệu với các ngưỡng động thực tế từ Slave.
* Nếu phát hiện nồng độ gas hoặc dòng điện vượt ngưỡng, hệ thống lập tức rung chuông và đẩy thông báo tiếng Việt trực quan lên thanh trạng thái.

### 7.6. Đồ thị lịch sử thời gian thực (Line Chart & Firebase REST)
Màn hình `history_screen.dart` kết nối trực tiếp với Firebase Realtime Database qua REST API:
* Lấy 50 bản ghi gần nhất của từng Slave.
* Vẽ biểu đồ đường (Line Chart) mượt mà cho từng đại lượng đo (Nhiệt độ, Độ ẩm, Dòng điện) sử dụng thư viện `fl_chart`.
* Hỗ trợ bộ lọc thời gian giúp kỹ sư theo dõi biến thiên thông số phụ tải.

### 7.7. Chi tiết các màn hình chức năng của Ứng dụng
1. **`home_screen.dart` (Màn hình chính giám sát & điều khiển):**
   * **Phòng 1 (Tủ Điện Phân Phối):** Thẻ đo dòng điện ACS712 kích thước lớn, font số 26px, nổi bật với huy hiệu `⚠️ QUÁ DÒNG` (màu đỏ) hoặc `✓ Bình thường` (màu xanh). Các pill đo nhiệt độ, độ ẩm, nồng độ khí gas; công tắc quạt tủ điện Relay 1, chỉ báo còi báo động. Chạm vào `Current_Limit`, `Gas_Limit`, `Temp_Limit` để đổi ngưỡng.
   * **Phòng 2 (Phân Xưởng Sản Xuất):** Header màu xanh cổ vịt. Giám sát nhiệt ẩm xưởng, khí độc; công tắc quạt xưởng Relay 2; chạm vào `Temp_Limit`, `Gas_Limit` để đổi ngưỡng.
   * **Phòng 3 (Kho Bảo Quản Hàng Hóa):** Header màu xanh dương kho vận. Giám sát độ ẩm chống mốc, khí gas báo cháy; công tắc máy hút ẩm Relay 3; chạm vào `Hum_Limit`, `Gas_Limit`, `Temp_Limit` để đổi ngưỡng.
2. **`history_screen.dart` (Màn hình đồ thị lịch sử):** Dropdown chọn Slave và đại lượng đo, biểu đồ trực quan, trục thời gian tự động scale theo dữ liệu Firebase.
3. **`alert_screen.dart` (Màn hình nhật ký cảnh báo):** Danh sách sự cố theo mốc thời gian, phân loại theo mức độ nghiêm trọng (`critical`/`warning`), lọc theo phòng.
4. **`schedule_screen.dart` (Màn hình hẹn giờ tự động):** Thêm/sửa/xóa lịch trình bật/tắt thiết bị, chọn ngày trong tuần (T2 - CN), chọn giờ phút (TimePicker) và đồng bộ xuống Gateway qua MQTT.
5. **`device_list_screen.dart` (Quản lý thiết bị & nút đo):** Xem danh sách tất cả các Slave và Nodes, đổi tên nhãn hiển thị tiếng Việt, đổi đơn vị đo.
6. **`mqtt_config_screen.dart` (Cấu hình kết nối MQTT):** Đổi IP Broker, Port, Username, Password, Client ID; kiểm tra trạng thái kết nối trực tiếp.

---

## 8. ĐẶC TẢ GIAO THỨC MQTT & BẢN TIN TRUYỀN DỮ LIỆU JSON

### 8.1. Danh mục Topics MQTT
| Topic MQTT | Hướng truyền dữ liệu | Chức năng chi tiết |
| :--- | :---: | :--- |
| `modbus/data` | Gateway $\rightarrow$ Cloud / App | Dữ liệu định kỳ (Telemetry) và phản hồi lệnh ghi |
| `modbus/control` | App $\rightarrow$ Gateway | Lệnh điều khiển tiếp điểm và cài đặt ngưỡng mới |
| `modbus/alert` | Gateway $\rightarrow$ Backend / App | Cảnh báo khẩn cấp khi xảy ra sự cố quá dòng, cháy nổ |
| `modbus/control/schedule`| App $\rightarrow$ Gateway | Đồng bộ cấu hình lịch trình hẹn giờ tự động |
| `modbus/control/config` | App $\rightarrow$ Gateway | Đồng bộ cấu hình danh sách Slave và thanh ghi |

---

### 8.2. Cấu trúc bản tin Telemetry JSON định kỳ (`modbus/data`)
Được Gateway đẩy lên Cloud mỗi **2000ms**:

```json
{
  "Slave_Phong1": {
    "status": "connected",
    "Coil_0": 0,
    "Buzzer_0": 0,
    "Current": 0.0,
    "Temperature": 26.0,
    "Humidity": 63.0,
    "Gas_0": 115,
    "Current_Limit": 1.0,
    "Gas_Limit": 2000,
    "Temp_Limit": 45.0
  },
  "Slave_Phong2": {
    "status": "connected",
    "Coil_1": 1,
    "Buzzer_1": 0,
    "Temperature1": 31.5,
    "Humidity1": 55.0,
    "Gas_1": 113,
    "Temp_Limit": 32.0,
    "Gas_Limit": 2000
  },
  "Slave_Phong3": {
    "status": "connected",
    "Coil_2": 0,
    "Buzzer_2": 0,
    "Temperature2": 28.9,
    "Humidity2": 59.0,
    "Gas_2": 95,
    "Hum_Limit": 75.0,
    "Gas_Limit": 2000,
    "Temp_Limit": 40.0
  }
}
```

---

### 8.3. Cấu trúc lệnh Điều khiển & Phản hồi Feedback

#### Lệnh điều khiển bật/tắt tiếp điểm Relay từ App (Topic: `modbus/control`):
```json
{
  "type": "WriteModbus",
  "Coil_0": 1
}
```

#### Lệnh cài đặt ngưỡng động mới từ App (Topic: `modbus/control`):
```json
{
  "type": "WriteModbus",
  "Current_Limit": 3.5
}
```

#### Bản tin phản hồi từ Gateway gửi lên App sau khi ghi thành công:
```json
{
  "node": "Current_Limit",
  "status": "success"
}
```

#### Bản tin phản hồi khi ghi thất bại (Timeout LoRa):
```json
{
  "node": "Current_Limit",
  "status": "fail",
  "reason": "timeout"
}
```

---

### 8.4. Cấu trúc bản tin Báo động khẩn cấp (`modbus/alert`)
```json
{
  "room": "Slave_Phong1",
  "node": "Current",
  "value": 5.5,
  "level": "critical",
  "desc": "Quá dòng tải tủ điện! Dòng đo: 5.5A vượt ngưỡng 5.0A"
}
```

---

## 9. BẢNG THÔNG SỐ VẬN HÀNH & KẾT QUẢ THỰC NGHIỆM

Toàn bộ hệ thống đã được kiểm tra thực tế liên tục trên phần cứng:

| Chỉ tiêu kỹ thuật | Giá trị thực nghiệm | Ý nghĩa / Kết quả đánh giá |
| :--- | :---: | :--- |
| **Cự ly truyền dẫn LoRa 433MHz** | **500m - 1200m** | Xuyên qua 3-4 sàn bê tông nhà xưởng công nghiệp |
| **Tốc độ ngắt bảo vệ quá tải tại biên** | **< 100 ms** | Cắt tải gần như tức thời khi có sự cố chập dòng |
| **Thời gian tự ngắt còi sự cố (Auto-Mute)**| **5.0 giây** | Cảnh báo vừa đủ và tự ngắt chống ô nhiễm tiếng ồn |
| **Thời gian lọc xung dòng khởi động** | **300 ms** | Triệt tiêu hoàn toàn hiện tượng nhảy rơ-le sai |
| **Chu kỳ quét tuần tự 3 trạm (Polling)** | **1.5 - 2.0 giây** | Dữ liệu cập nhật liên tục thời gian thực |
| **Độ trễ điều khiển từ Mobile App** | **< 250 ms** | Phản hồi mượt mà qua giao thức MQTT |
| **Thời gian hoạt động liên tục (Uptime)**| **24/7 ổn định** | Không treo vi điều khiển nhờ FreeRTOS Dual-Core |
| **Dung lượng Flash LittleFS sử dụng** | **~170 KB / 1.375 MB** | Chỉ chiếm 12% Flash, tối ưu bằng file nén `index.html.gz` |

---

## 10. HƯỚNG DẪN CÀI ĐẶT, BIÊN DỊCH VÀ TRIỂN KHAI TOÀN DIỆN

### 10.1. Biên dịch và Nạp Firmware Gateway (ESP32)
1. Mở thư mục gốc dự án bằng VS Code có cài đặt tiện ích **PlatformIO IDE**.
2. Nạp dữ liệu hệ thống tệp LittleFS (Web & Config JSON):  
   Nhấn biểu tượng PlatformIO $\rightarrow$ chọn `Upload Filesystem Image` (hoặc lệnh `pio run -t uploadfs`).
3. Biên dịch và nạp mã nguồn chính:  
   Chọn `Upload and Monitor` (hoặc lệnh `pio run -t upload`).
4. Theo dõi log Serial ở tốc độ `115200 bps`.

### 10.2. Nạp Firmware 3 Trạm Slave
* Mở từng thư mục `Slave1`, `Slave2`, `slave3` bằng PlatformIO và nạp tương tự qua cổng USB-to-UART.
* Thiết lập gạt DIP Switch chọn đúng ID phần cứng cho từng trạm trước khi cấp nguồn.

### 10.3. Triển khai Server Cloud Node.js (Render / Koyeb)
1. Mở thư mục `backend/`, cài đặt thư viện: `npm install`.
2. Tạo file `.env` chứa các thông tin:
   ```env
   MQTT_BROKER_URL=mqtt://broker.hivemq.com:1883
   MQTT_TOPIC=modbus/data
   FIREBASE_PROJECT_ID=doantotnghiep-90b4b
   FIREBASE_CLIENT_EMAIL=firebase-adminsdk-xxx@doantotnghiep-90b4b.iam.gserviceaccount.com
   FIREBASE_PRIVATE_KEY="-----BEGIN PRIVATE KEY-----\n...\n-----END PRIVATE KEY-----\n"
   FIREBASE_DATABASE_URL=https://doantotnghiep-90b4b-default-rtdb.asia-southeast1.firebasedatabase.app
   PORT=8080
   ```
3. Đẩy thư mục `backend/` lên GitHub và liên kết với Render/Koyeb dưới dạng Web Service.
4. Đăng ký tài khoản trên **UptimeRobot.com**, tạo HTTP Monitor ping vào địa chỉ `https://ten-service.onrender.com/` mỗi 5 phút.

### 10.4. Biên dịch và Cài đặt Mobile App Flutter
1. Mở thư mục `doantotnghiep/` trong VS Code.
2. Tải các gói phụ thuộc: `flutter pub get`.
3. Chạy thử nghiệm trên điện thoại hoặc máy ảo Android: `flutter run`.
4. Xuất file cài đặt APK hoàn chỉnh để cài vào điện thoại: `flutter build apk --release`.

---

## 11. BỘ CÂU HỎI VÀ HƯỚNG DẪN BẢO VỆ TRƯỚC HỘI ĐỒNG CHẤM ĐỒ ÁN

### Câu 1: Tại sao lại chọn LoRa kết hợp Modbus RTU thay vì dùng trực tiếp WiFi hoặc Zigbee cho các trạm Slave?
* **Trả lời:** Trong môi trường nhà máy công nghiệp hoặc các phân xưởng lớn, sóng WiFi 2.4GHz suy hao rất mạnh qua các vách tôn, tường bê tông dày và bán kính phủ sóng rất hẹp (< 50m). Zigbee có cự ly ngắn và cần nhiều node trung gian (Mesh) phức tạp. Sóng LoRa 433MHz có bước sóng dài, khả năng đâm xuyên vật cản cực tốt và tầm phủ sóng xa (hơn 1km). Kết hợp với giao thức công nghiệp chuẩn Modbus RTU giúp dữ liệu có cấu trúc thanh ghi chặt chẽ, có mã kiểm tra lỗi CRC16 chống nhiễu công nghiệp và dễ dàng tích hợp vào hệ thống PLC/SCADA tiêu chuẩn.

### Câu 2: Nếu Gateway bị mất điện hoặc mất sóng LoRa, trạm Slave có tự ngắt được khi xảy ra quá dòng hoặc rò rỉ khí gas không?
* **Trả lời:** Hoàn toàn tự ngắt được! Đây chính là điểm mạnh về **Tính toán tại biên (Edge Computing)** của đề tài. Tất cả các ngưỡng nguy hiểm (dòng điện, khí gas, nhiệt độ) đều được lưu trữ trực tiếp vào bộ nhớ Flash NVS (`Preferences`) của từng Slave. Khi hoạt động, Slave tự lấy mẫu cảm biến độc lập, tự so sánh với ngưỡng trong Flash. Nếu dòng điện vượt quá ngưỡng cài đặt, vi điều khiển của Slave sẽ lập tức điều khiển nhả tiếp điểm Relay trong vòng < 100ms và hú còi cảnh báo mà không cần bất kỳ sự can thiệp nào từ Gateway hay Cloud.

### Câu 3: Làm thế nào để phân biệt dòng khởi động của động cơ/quạt với dòng ngắn mạch sự cố để tránh nhảy rơ-le nhầm?
* **Trả lời:** Em đã tích hợp thuật toán **Lọc dòng khởi động (Inrush Blanking)**. Khi vừa đóng tiếp điểm Relay, các tải cảm ứng thường sinh ra xung dòng rất lớn trong vài chu kỳ đầu tiên. Thuật toán sẽ cài đặt một cửa sổ thời gian bỏ qua là 300ms (`INRUSH_BLANKING_MS = 300`). Trong 300ms này, thuật toán bảo vệ quá dòng tạm thời không tác động. Chỉ khi dòng điện duy trì ở mức cao vượt ngưỡng sau 300ms thì hệ thống mới xác định đó là sự cố kẹt rotor hoặc quá tải thực sự và tiến hành cắt tiếp điểm bảo vệ.

### Câu 4: Hệ thống chọn Function Code nào để ghi dữ liệu xuống Slave và tại sao?
* **Trả lời:** Firmware Gateway tự động chọn Function Code phù hợp dựa trên kiểu dữ liệu của Node (`NodeDataType`). Với các Node kiểu **SIGNED** hoặc **UNSIGNED** (chiếm 1 thanh ghi 16-bit), hệ thống sử dụng **FC06 (Write Single Register)** để ghi trực tiếp. Với các ngưỡng đo lường thực tế (như dòng điện 1.5A, nhiệt độ 32.5°C) là các **số thực dấu phẩy động 32-bit (Float IEEE-754)** hoặc **Long 32-bit** chiếm 2 thanh ghi liên tiếp, hệ thống sử dụng **FC16 (Write Multiple Registers)** với chuẩn Big-Endian (Float ABCD). Với các **Coil** (Relay, Buzzer), hệ thống sử dụng **FC05 (Write Single Coil)** với giá trị `0xFF00` (BẬT) hoặc `0x0000` (TẮT). Việc tự động chọn FC đúng loại đảm bảo tương thích 100% với chuẩn Modbus quốc tế.

### Câu 5: Hệ thống giải quyết bài toán chống xung đột tài nguyên giữa các tác vụ mạng và tác vụ quét Modbus trên Gateway như thế nào?
* **Trả lời:** Gateway ESP32 tận dụng kiến trúc **FreeRTOS Dual-Core**: Core 1 được phân công chạy độc lập tác vụ Modbus RTU thời gian thực; Core 0 phục vụ kết nối mạng WiFi, MQTT và Web Server. Để dữ liệu cấu hình hệ thống không bị tranh chấp khi Core 0 cập nhật cấu hình mới và Core 1 đang duyệt mảng thanh ghi, em sử dụng cơ chế đồng bộ khóa tài nguyên **Mutex (`g_cfg_mutex`)**. Khi Core 0 ghi dữ liệu, Core 1 sẽ đợi nhả Mutex, triệt tiêu hoàn toàn nguy cơ Race Condition và đảm bảo vi điều khiển không bao giờ bị Crash.

---
*(Tài liệu này được biên soạn đầy đủ, chính xác theo 100% mã nguồn thực tế của dự án. Sinh viên có thể trích dẫn trực tiếp vào Thuyết minh Đồ án Tốt nghiệp).*
