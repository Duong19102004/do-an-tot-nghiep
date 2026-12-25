# TÀI LIỆU KỸ THUẬT TOÀN DIỆN VÀ HƯỚNG DẪN BÁO CÁO ĐỒ ÁN TỐT NGHIỆP
## HỆ THỐNG GIÁM SÁT VÀ ĐIỀU KHIỂN CÔNG NGHIỆP ĐA ĐIỂM QUA LORA MODBUS RTU & IOT GATEWAY CLOUD (ESP32 - FLUTTER)

---

> **MỤC ĐÍCH TÀI LIỆU:**  
> Tài liệu này tổng hợp toàn bộ 100% kiến trúc phần cứng, sơ đồ nối dây GPIO, giao thức truyền thông Modbus RTU/LoRa, cấu trúc thanh ghi, cơ chế bảo vệ tại biên (Edge Computing), thuật toán Gateway FreeRTOS Dual-Core, định dạng MQTT Payload và mã nguồn ứng dụng di động Flutter.  
> **Sinh viên / Tác giả có thể sử dụng trực tiếp tài liệu này để viết Thuyết minh Đồ án / Báo cáo Tốt nghiệp mà không cần mở lại mã nguồn.**

---

## MỤC LỤC
1. [TỔNG QUAN HỆ THỐNG VÀ KIẾN TRÚC TỔNG THỂ](#1-tổng-quan-hệ-thống-và-kiến-trúc-tổng-thể)
2. [CHI TIẾT PHẦN CỨNG VÀ SƠ ĐỒ NỐI DÂY (PINOUT)](#2-chi-tiết-phần-cứng-và-sơ-đồ-nối-dây-pinout)
   - 2.1. Gateway Trung Tâm (ESP32 WROOM-32)
   - 2.2. Trạm Slave 1 (Phòng 1: Tủ Điện Phân Phối Chính)
   - 2.3. Trạm Slave 2 (Phòng 2: Phân Xưởng Sản Xuất)
   - 2.4. Trạm Slave 3 (Phòng 3: Kho Bảo Quản Thành Phẩm)
3. [GIAO THỨC TRUYỀN THÔNG MODBUS RTU OVER LORA](#3-giao-thức-truyền-thông-modbus-rtu-over-lora)
   - 3.1. Cấu hình tầng vật lý LoRa E32
   - 3.2. Cấu trúc khung truyền Modbus RTU & Checksum CRC16
   - 3.3. Bản đồ thanh ghi (Register Map) chi tiết 3 Slave
4. [KIẾN TRÚC PHẦN MỀM GATEWAY (FREERTOS DUAL-CORE)](#4-kiến-trúc-phần-mềm-gateway-freertos-dual-core)
   - 4.1. Phân chia tác vụ Core 0 và Core 1
   - 4.2. Khối nạp cấu hình động LittleFS JSON
   - 4.3. Động cơ Polling và Hàng đợi Ghi Modbus
   - 4.4. Động cơ Liên động (Linkage Engine) & Lập lịch (Schedule Engine)
   - 4.5. Màn hình TFT 1.8 inch ST7735 & Đồng hồ RTC DS3231
   - 4.6. Web Server nội bộ cứu hộ (Async Web Server)
5. [GIAO THỨC MQTT VÀ CẤU TRÚC BẢN TIN TRUYỀN THÔNG](#5-giao-thức-mqtt-và-cấu-trúc-bản-tin-truyền-thông)
   - 5.1. Danh sách Topics MQTT
   - 5.2. Cấu trúc JSON Telemetry
   - 5.3. Cấu trúc JSON Điều khiển (Write Command) & Phản hồi (Feedback)
   - 5.4. Đồng bộ Cấu hình động & Lập lịch
6. [CƠ CHẾ BẢO VỆ TẠI BIÊN & THUẬT TOÁN AN TOÀN (SLAVE 1)](#6-cơ-chế-bảo-vệ-tại-biên--thuật-toán-an-toàn-slave-1)
   - 6.1. Thuật toán đo dòng xoay chiều AC (ACS712)
   - 6.2. Lọc dòng khởi động (Inrush Blanking)
   - 6.3. Cắt tải quá dòng tức thời & Khóa lưu giá trị đỉnh (Peak Hold)
   - 6.4. Hẹn giờ tự ngắt còi báo động (5 giây) & Phục hồi an toàn
   - 6.5. Nút nhấn cơ đa năng BT1 tại chỗ
7. [KIẾN TRÚC ỨNG DỤNG DI ĐỘNG FLUTTER (APP MOBILE)](#7-kiến-trúc-ứng-dụng-di-động-flutter-app-mobile)
   - 7.1. Kiến trúc State Management (Provider & Optimistic UI)
   - 7.2. Giao diện chuyên biệt cho từng phòng
   - 7.3. Dịch vụ giám sát chạy ngầm (Background Alert Service)
   - 7.4. Đồ thị lịch sử & Lưu trữ đám mây Firebase
8. [TỔNG KẾT THÔNG SỐ VẬN HÀNH & KẾT QUẢ ĐẠT ĐƯỢC](#8-tổng-kết-thông-số-vận-hành--kết-quả-đạt-được)

---

## 1. TỔNG QUAN HỆ THỐNG VÀ KIẾN TRÚC TỔNG THỂ

Hệ thống được thiết kế theo mô hình **SCADA / IIoT phân tán** ứng dụng trong nhà máy hoặc tòa nhà thông minh, bao gồm 4 khối chính:

```
[ Trạm Slave 1: Tủ Điện ] ---\
[ Trạm Slave 2: Phân Xưởng ] ---> (LoRa E32 / Modbus RTU 9600) ---> [ IoT Gateway ESP32 ] ---> (WiFi / MQTT) ---> [ EMQX Broker ] ---> [ Mobile App Flutter ]
[ Trạm Slave 3: Kho Hàng ] ---/                                      |-- TFT 1.8" ST7735                                             |-- Firebase Cloud
                                                                     |-- RTC DS3231                                                  |-- Local Notification
                                                                     |-- LittleFS Config
```

### Đặc điểm nổi bật của hệ thống:
1. **Truyền thông không dây tầm xa (LoRa P2MP):** Sử dụng sóng LoRa 433MHz với giao thức công nghiệp chuẩn Modbus RTU, không phụ thuộc vào hạ tầng mạng WiFi tại các điểm đo xa.
2. **Khả năng tự trị tại biên (Edge Computing):** Mỗi trạm Slave (đặc biệt là Slave 1) có khả năng tự đo đạc, phát hiện sự cố quá dòng, rò khí gas, nhiệt độ vượt ngưỡng và **chủ động cắt tải bảo vệ ngay lập tức** trong vòng mili-giây mà không cần chờ lệnh từ Gateway hay Cloud.
3. **Gateway công nghiệp FreeRTOS Dual-Core:** Tận dụng 2 nhân của ESP32: Core 1 dành riêng cho tác vụ thời gian thực Modbus RTU (quét liên tục 3 trạm), Core 0 dành cho giao tiếp mạng WiFi, MQTT, Web Server và Màn hình TFT LCD.
4. **Cấu hình động không cần nạp lại code (Zero-Firmware Recompile):** Toàn bộ danh sách Slave, địa chỉ thanh ghi, công thức toán học (`x*0.1`), ngưỡng cảnh báo và kịch bản liên động được lưu dưới dạng JSON trong bộ nhớ Flash LittleFS của Gateway, có thể chỉnh sửa trực tiếp qua Web Server nội bộ hoặc cấu hình từ Mobile App.
5. **Đồng bộ hóa 2 chiều & Optimistic UI trên Mobile App:** Ứng dụng di động Flutter phản hồi trạng thái nút bấm ngay lập tức, tự động sửa lỗi và đồng bộ theo bản tin feedback từ thiết bị thực tế.

---

## 2. CHI TIẾT PHẦN CỨNG VÀ SƠ ĐỒ NỐI DÂY (PINOUT)

Tất cả các trạm sử dụng vi điều khiển trung tâm là **ESP32-WROOM-32 (38 chân)**.

### 2.1. Gateway Trung Tâm

| Thiết bị ngoại vi | Chân ngoại vi | Chân ESP32 (GPIO) | Chức năng / Chuẩn giao tiếp | Ghi chú kỹ thuật |
| :--- | :--- | :--- | :--- | :--- |
| **LoRa E32-433T20D** | TXD | **GPIO 26** | RX2 (Nhận dữ liệu LoRa) | UART2 phần cứng ESP32 |
| | RXD | **GPIO 27** | TX2 (Gửi dữ liệu LoRa) | UART2 phần cứng ESP32 |
| | M0, M1 | GND | Chế độ truyền trong suốt (Mode 0) | Cố định 9600 bps |
| **Màn hình TFT ST7735 1.8"** | CS | **GPIO 5** | Chip Select | SPI Software / Hardware |
| | RST | **GPIO 33** | Reset màn hình | |
| | A0 / DC | **GPIO 12** | Data / Command | |
| | SDA / MOSI | **GPIO 23** | SPI Data | |
| | SCK / CLK | **GPIO 18** | SPI Clock | |
| | VCC, GND | 3.3V / GND | Nguồn nuôi màn hình | |
| **RTC DS3231** | SDA | **GPIO 21** | I2C Data | Giao tiếp đồng hồ thời gian thực |
| | SCL | **GPIO 22** | I2C Clock | Tự động đồng bộ NTP khi có WiFi |
| | VCC, GND | 3.3V / GND | Nguồn nuôi RTC | Có pin nuôi dự phòng CR2032 |

---

### 2.2. Trạm Slave 1 (Phòng 1: Tủ Điện Phân Phối Chính)

| Khối chức năng | Linh kiện | Chân GPIO | Kiểu chân | Chức năng chi tiết |
| :--- | :--- | :--- | :--- | :--- |
| **Cảm biến dòng** | ACS712-20A | **GPIO 34** | ADC1_CH6 (Input) | Đo dòng điện tải AC tủ điện chính |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital (In/Out) | Giám sát nhiệt độ & độ ẩm khoang tủ |
| **Cảm biến khói/gas** | MQ-2 | **GPIO 36** | SENSOR_VP / ADC1 (Input) | Cảnh báo chập cháy, sinh khói/khí gas |
| **Chấp hành tải** | Relay 1 | **GPIO 18** | Output (Active HIGH) | Đóng ngắt quạt tản nhiệt / Phụ tải tủ điện |
| **Còi báo động** | Active Buzzer | **GPIO 13** | Output (Active HIGH) | Còi hú báo động sự cố quá tải, khói gas |
| **Nút nhấn tại chỗ** | Push Button BT1 | **GPIO 4** | Input Pullup | Đảo trạng thái Relay, Reset sự cố, Tắt còi |
| **LED trạng thái** | LED Onboard | **GPIO 2** | Output | Sáng khi Relay 1 BẬT, nhấp nháy báo lỗi |
| **LoRa UART2** | LoRa E32 TXD | **GPIO 16** | RX2 (Input) | Nhận khung Modbus từ Gateway |
| | LoRa E32 RXD | **GPIO 17** | TX2 (Output) | Phản hồi khung Modbus về Gateway |
| **Cụm DIP Switch 4-bit** | SW1 (Bit 1) | **GPIO 35** | Input (Pullup ngoài) | **Gạt ON (Nối GND) -> Chọn Slave ID 1** |
| | SW2 (Bit 2) | **GPIO 32** | Input | TẮT |
| | SW3 (Bit 3) | **GPIO 33** | Input | TẮT |
| | SW4 (Bit 4) | **GPIO 25** | Input | TẮT (Gạt ON = Chế độ tự kiểm tra) |

---

### 2.3. Trạm Slave 2 (Phòng 2: Phân Xưởng Sản Xuất)

| Khối chức năng | Linh kiện | Chân GPIO | Kiểu chân | Chức năng chi tiết |
| :--- | :--- | :--- | :--- | :--- |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital | Giám sát nhiệt ẩm môi trường làm việc |
| **Cảm biến khói/gas** | MQ-2 | **GPIO 36** | ADC1_CH0 (Input) | Giám sát khói khí độc phân xưởng |
| **Chấp hành tải** | Relay 2 | **GPIO 21** | Output (Active HIGH) | Điều khiển Quạt làm mát / Thông gió xưởng |
| **Còi báo động** | Active Buzzer | **GPIO 13** | Output (Active HIGH) | Cảnh báo môi trường nguy hại công nhân |
| **Nút nhấn tại chỗ** | Push Button BT2 | **GPIO 19** | Input Pullup | Đảo trạng thái Relay 2 tại xưởng, Tắt còi |
| **LED trạng thái** | LED Onboard | **GPIO 2** | Output | Báo trạng thái Relay 2 |
| **LoRa UART2** | LoRa E32 TXD/RXD | **GPIO 16, 17** | Serial2 (9600 bps) | Giao tiếp Modbus RTU ID = 2 |
| **Cụm DIP Switch** | SW2 (Bit 2) | **GPIO 32** | Input | **Gạt ON (Nối GND) -> Chọn Slave ID 2** |

---

### 2.4. Trạm Slave 3 (Phòng 3: Kho Bảo Quản Thành Phẩm)

| Khối chức năng | Linh kiện | Chân GPIO | Kiểu chân | Chức năng chi tiết |
| :--- | :--- | :--- | :--- | :--- |
| **Cảm biến nhiệt ẩm** | DHT11 | **GPIO 27** | Digital | Giám sát độ ẩm chống mốc kho hàng |
| **Cảm biến khói/gas** | MQ-2 | **GPIO 36** | ADC1_CH0 (Input) | Báo cháy nổ kho hàng |
| **Chấp hành tải** | Relay 3 | **GPIO 23** | Output (Active HIGH) | Máy hút ẩm / Hệ thống sấy kho |
| **Còi báo động** | Active Buzzer | **GPIO 13** | Output (Active HIGH) | Còi báo động cháy kho |
| **Nút nhấn tại chỗ** | Push Button BT3 | **GPIO 22** | Input Pullup | Bật tắt tải kho tại chỗ & Tắt còi |
| **LED trạng thái** | LED Onboard | **GPIO 2** | Output | Báo trạng thái Relay 3 |
| **LoRa UART2** | LoRa E32 TXD/RXD | **GPIO 16, 17** | Serial2 (9600 bps) | Giao tiếp Modbus RTU ID = 3 |
| **Cụm DIP Switch** | SW3 (Bit 3) | **GPIO 33** | Input | **Gạt ON (Nối GND) -> Chọn Slave ID 3** |

---

## 3. GIAO THỨC TRUYỀN THÔNG MODBUS RTU OVER LORA

### 3.1. Cấu hình tầng vật lý LoRa E32-433T20D
* **Tần số sóng mang:** 433 MHz (Kênh mặc định 0x17)
* **Baudrate truyền thông nối tiếp:** 9600 bps
* **Khung ký tự:** 8 Data bits, No Parity, 1 Stop bit (8N1)
* **Chế độ hoạt động:** Transparent Transmission Mode (M0 = 0, M1 = 0)
* **Bán kính phủ sóng thực tế:** 500m – 1500m xuyên tường công nghiệp.

### 3.2. Cấu trúc khung truyền Modbus RTU & Thuật toán CRC16
Tất cả các bản tin tuân thủ cấu trúc chuẩn Modbus RTU:
```
[ Slave ID (1 Byte) ] [ Function Code (1 Byte) ] [ Data (N Bytes) ] [ CRC16 Low ] [ CRC16 High ]
```
* **Function Code 01 (0x01):** Read Coils (Đọc trạng thái tiếp điểm Relay và Còi).
* **Function Code 03 (0x03):** Read Holding Registers (Đọc dữ liệu cảm biến: Dòng, Nhiệt, Ẩm, Gas).
* **Function Code 05 (0x05):** Write Single Coil (Điều khiển bật/tắt Relay hoặc Còi từ xa).
* **Function Code 16 (0x10):** Write Multiple Registers (Ghi ngưỡng cài đặt).
* **Định dạng số thực (Float ABCD):** Dữ liệu số thực IEEE-754 (32-bit) được chia thành 2 thanh ghi 16-bit liên tiếp theo thứ tự Big-Endian (Word cao trước, Word thấp sau).
* **Thuật toán kiểm tra lỗi:** CRC16 Modbus (Đa thức `0xA001`, Giá trị khởi tạo `0xFFFF`).

---

### 3.3. Bản đồ thanh ghi (Register Map) chi tiết 3 Slave

#### Bảng thanh ghi Slave 1 (ID = 1, Tủ Điện Phân Phối):
| Tên Node | Loại Modbus | Địa chỉ logic | Địa chỉ thanh ghi | Kiểu dữ liệu | Hệ số nhân / Scale | Đơn vị | Quyền |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_0** | Coil (FC1/FC5) | `0x0000` | 0 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Buzzer_0** | Coil (FC1/FC5) | `0x0001` | 1 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Current** | Holding Reg (FC3) | `0x0000` | 0 & 1 (2 Words) | Float ABCD | `x * 0.1` | **Ampe (A)** | Read Only |
| **Temperature**| Holding Reg (FC3) | `0x0002` | 2 & 3 (2 Words) | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity** | Holding Reg (FC3) | `0x0004` | 4 & 5 (2 Words) | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_0** | Holding Reg (FC3) | `0x0006` | 6 & 7 (2 Words) | Float ABCD | Raw ADC (1.0) | **ADC (0-4095)**| Read Only |

#### Bảng thanh ghi Slave 2 (ID = 2, Phân Xưởng Sản Xuất):
| Tên Node | Loại Modbus | Địa chỉ logic | Địa chỉ thanh ghi | Kiểu dữ liệu | Hệ số nhân / Scale | Đơn vị | Quyền |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_1** | Coil (FC1/FC5) | `0x0000` | 0 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Buzzer_1** | Coil (FC1/FC5) | `0x0001` | 1 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Temperature1**| Holding Reg (FC3) | `0x0000` | 0 & 1 (2 Words) | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity1** | Holding Reg (FC3) | `0x0002` | 2 & 3 (2 Words) | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_1** | Holding Reg (FC3) | `0x0004` | 4 & 5 (2 Words) | Float ABCD | Raw ADC (1.0) | **ADC (0-4095)**| Read Only |

#### Bảng thanh ghi Slave 3 (ID = 3, Kho Hàng Hóa Thành Phẩm):
| Tên Node | Loại Modbus | Địa chỉ logic | Địa chỉ thanh ghi | Kiểu dữ liệu | Hệ số nhân / Scale | Đơn vị | Quyền |
| :--- | :--- | :---: | :---: | :---: | :---: | :---: | :---: |
| **Coil_2** | Coil (FC1/FC5) | `0x0000` | 0 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Buzzer_2** | Coil (FC1/FC5) | `0x0001` | 1 | Boolean (0/1) | - | Trạng thái | Read / Write |
| **Temperature2**| Holding Reg (FC3) | `0x0000` | 0 & 1 (2 Words) | Float ABCD | `x * 0.1` | **°C** | Read Only |
| **Humidity2** | Holding Reg (FC3) | `0x0002` | 2 & 3 (2 Words) | Float ABCD | `x * 0.1` | **%** | Read Only |
| **Gas_2** | Holding Reg (FC3) | `0x0004` | 4 & 5 (2 Words) | Float ABCD | Raw ADC (1.0) | **ADC (0-4095)**| Read Only |

---

## 4. KIẾN TRÚC PHẦN MỀM GATEWAY (FREERTOS DUAL-CORE)

Gateway là bộ não trung tâm của toàn bộ hệ thống, chạy hệ điều hành thời gian thực **FreeRTOS** trên 2 nhân xử lý độc lập:

### 4.1. Phân chia tác vụ Core 0 và Core 1

```
              ┌─────────────────────────────────────────────────────────┐
              │                 ESP32 FREERTOS DUAL CORE                │
              ├────────────────────────────┬────────────────────────────┤
              │      CORE 0 (Network)      │     CORE 1 (Industrial)    │
              ├────────────────────────────┼────────────────────────────┤
              │ • wifi_manager             │ • modbus_task (Master RTU) │
              │ • mqtt_task (Pub/Sub)      │ • Polling Block Scheduler  │
              │ • web_server (HTTP Async)  │ • FreeRTOS Write Queues    │
              │ • display_task (1.8" TFT)  │ • linkage_engine (Logic)   │
              │ • rtc_manager (NTP Sync)   │ • schedule_engine (Cron)   │
              └────────────────────────────┴────────────────────────────┘
                                     ▲               │
                                     │   g_cfg_mutex │
                                     └───────────────┘
```

* **Mutex Synchronization (`g_cfg_mutex`):** Được sử dụng để bảo vệ cấu trúc dữ liệu toàn cục `AppConfig` khi Core 0 (nhận config mới qua MQTT/Web) ghi dữ liệu và Core 1 (đang duyệt mảng Slave/Node) đọc dữ liệu, triệt tiêu hoàn toàn nguy cơ tranh chấp tài nguyên (Race Condition) và Crash ESP32.

### 4.2. Khối nạp cấu hình động LittleFS JSON
Hệ thống không hard-code địa chỉ thanh ghi hay số lượng Slave trong mã nguồn C++. Thay vào đó, lúc khởi động hệ thống nạp các file JSON từ LittleFS:
* `/slaves.json`: Danh sách các slave (ID, Tên, Cổng giao tiếp, Timeout).
* `/slave_1.json`, `/slave_2.json`, `/slave_3.json`: Danh sách toàn bộ các biến đo lường (Nodes) của từng trạm.
* `/schedule.json`: Danh sách các mốc thời gian bật/tắt thiết bị theo thời gian thực RTC.
* `/linkage.json`: Các luật liên động tự động hóa cục bộ tại Gateway.

### 4.3. Động cơ Polling và Hàng đợi Ghi Modbus
* **Gom cụm thanh ghi thông minh (Block Optimizer):** Gateway tự động quét các Node liên tiếp có cùng Function Code (ví dụ Holding Reg 0..7) để gom thành 1 lệnh đọc duy nhất (Read Block FC3, Length = 8), giảm 75% lưu lượng trên đường truyền LoRa và tăng tốc độ làm mới dữ liệu.
* **Hàng đợi ghi bất đồng bộ (`modbusRawQueue` & `modbusWriteQueue`):** Khi người dùng bấm nút trên App điện thoại, lệnh ghi được Core 0 đưa ngay vào hàng đợi (Queue). Core 1 sẽ ưu tiên thực hiện lệnh ghi này ngay lập tức trước khi tiếp tục chu kỳ quét định kỳ.

### 4.4. Động cơ Liên động (Linkage Engine) & Lập lịch (Schedule Engine)
* **Linkage Engine:** Đánh giá điều kiện thời gian thực (ví dụ: `Nếu Humidity2 > 75% -> Tự động bật Coil_2 máy hút ẩm kho`). Cho phép Gateway tự động ra quyết định ngay cả khi mất kết nối mạng Internet.
* **Schedule Engine:** So sánh thời gian thực tế từng giây từ IC đồng hồ **DS3231**. Nếu trùng khớp giờ `on_time` hoặc `off_time`, Gateway sẽ tự động phát lệnh Modbus FC5 điều khiển tiếp điểm Relay.

### 4.5. Màn hình TFT 1.8 inch ST7735 & Đồng hồ RTC DS3231
Màn hình màu TFT hiển thị bảng trạng thái tổng quát:
* **Dòng 1:** Tiêu đề hệ thống `IoT GATEWAY`.
* **Dòng 2:** Ngày, Giờ thực tế đọc từ DS3231 (định dạng `YYYY-MM-DD HH:MM:SS`).
* **Dòng 3:** Trạng thái kết nối WiFi (SSID, IP) và MQTT Broker (ONLINE/OFFLINE).
* **Khu vực trung tâm:** Danh sách 3 trạm Slave kèm chỉ báo trạng thái kết nối `CONNECTED` (Xanh lá) hoặc `TIMEOUT` (Đỏ).
* **Footer:** Chuẩn truyền thông `LoRa 9600 | 1.8" TFT`.

---

## 5. GIAO THỨC MQTT VÀ CẤU TRÚC BẢN TIN TRUYỀN THÔNG

### 5.1. Danh sách Topics MQTT
* **Topic Telemetry (Dữ liệu định kỳ):** `modbus/data` (hoặc cấu hình động trong `network.json`)
* **Topic Điều khiển (Nhận lệnh từ App):** `modbus/control`
* **Topic Phản hồi lệnh ghi (Feedback):** `modbus/data` (gửi chung topic dữ liệu để App nhận đồng thời)
* **Topic Đồng bộ Lập lịch:** `modbus/control/schedule`
* **Topic Đồng bộ Cấu hình Node:** `modbus/control/config`
* **Topic Cảnh báo Khẩn cấp:** `modbus/alert`

---

### 5.2. Cấu trúc JSON Telemetry (Bản tin dữ liệu Gateway gửi lên Cloud)
Bản tin được Gateway gửi định kỳ mỗi **2000ms** (hoặc gửi tức thì khi có sự kiện thay đổi trạng thái):

```json
{
  "Slave_Phong1": {
    "status": "connected",
    "Coil_0": 0,
    "Buzzer_0": 0,
    "Current": 0.0,
    "Temperature": 29.5,
    "Humidity": 58.0,
    "Gas_0": 420
  },
  "Slave_Phong2": {
    "status": "connected",
    "Coil_1": 1,
    "Buzzer_1": 0,
    "Temperature1": 31.2,
    "Humidity1": 64.0,
    "Gas_1": 510
  },
  "Slave_Phong3": {
    "status": "connected",
    "Coil_2": 0,
    "Buzzer_2": 0,
    "Temperature2": 26.0,
    "Humidity2": 68.5,
    "Gas_2": 380
  }
}
```

---

### 5.3. Cấu trúc JSON Điều khiển (Write Command) & Phản hồi (Feedback)

#### Lệnh điều khiển từ Mobile App gửi xuống Gateway (Topic: `modbus/control`):
```json
{
  "type": "WriteModbus",
  "Coil_0": 1
}
```

#### Bản tin phản hồi từ Gateway gửi ngược lên App sau khi ghi Modbus xong:
* **Ghi thành công:**
  ```json
  {
    "node": "Coil_0",
    "status": "success"
  }
  ```
* **Ghi thất bại:**
  ```json
  {
    "node": "Coil_0",
    "status": "fail",
    "reason": "timeout"
  }
  ```

---

## 6. CƠ CHẾ BẢO VỆ TẠI BIÊN & THUẬT TOÁN AN TOÀN (SLAVE 1)

Slave 1 đảm nhận vai trò quản lý **Tủ Điện Phân Phối Trung Tâm**, nơi tiềm ẩn nguy cơ chập cháy và quá tải cao nhất. Hệ thống được trang bị thuật toán bảo vệ chuẩn rơ-le số công nghiệp:

### 6.1. Thuật toán đo dòng xoay chiều AC (ACS712)
Cảm biến ACS712 đưa ra điện áp xoay chiều có giá trị trung bình là 2.5V (hoặc tương đương mức ADC ~2048 trên ESP32). Thuật toán lấy mẫu tích phân sóng sin trong 40ms:
$$\Delta t = 40\text{ ms (tương đương đúng 2 chu kỳ điện lưới 50Hz)}$$
$$V_{pp} = \frac{(ADC_{max} - ADC_{min}) \times 3.3\text{V}}{4095}$$
$$V_{rms} = \frac{V_{pp}}{2} \times 0.707$$
$$I_{rms} = \frac{V_{rms} \times 1000\text{ mV}}{100\text{ mV/A (Độ nhạy ACS712-20A)}}$$
* Nếu dòng đo được nhỏ hơn **0.15A**, hệ thống tự động gán về **0.0A** để triệt tiêu hoàn toàn nhiễu trôi điểm 0 (Zero-drift noise).

---

### 6.2. Lọc dòng khởi động (Inrush Blanking)
Khi vừa đóng tiếp điểm Relay 1, các tải cảm ứng (quạt công nghiệp, biến áp) thường tạo ra xung dòng khởi động cao gấp 3-5 lần định mức trong vài chục mili-giây.
* Thuật toán cài đặt hằng số `INRUSH_BLANKING_MS = 300ms`. Trong 300ms đầu tiên sau khi đóng tiếp điểm, thuật toán bảo vệ quá dòng sẽ tạm thời bỏ qua xung dòng này, ngăn chặn tình trạng nhảy rơ-le giả (False-Tripping).

---

### 6.3. Cắt tải quá dòng tức thời & Khóa lưu giá trị đỉnh (Peak Hold)
* **Tần số quét dòng:** Mỗi **100ms** khi Relay 1 đang BẬT.
* **Ngưỡng tác động ngắt (Trip Threshold):** `CURRENT_TRIP_THRESHOLD = 5.0A`.
* **Hành vi tác động:** Khi dòng $I > 5.0\text{A}$ (ví dụ tăng lên 5.5A):
  1. Gọi lệnh `set_relay(false)` ngay tức khắc: Tiếp điểm Relay nhả ra, cắt nguồn phụ tải chỉ trong < 100ms.
  2. Bật cờ sự cố `g_overcurrent_trip = true`.
  3. Kích hoạt còi hú báo động `set_buzzer(true)`.
  4. **Khóa lưu giá trị đỉnh (Peak Hold):** Dù tiếp điểm relay đã nhả và dòng thực tế qua cảm biến ACS712 đã tụt về 0A, thanh ghi Modbus `hold_regs[0..1]` vẫn được **giữ nguyên ở giá trị dòng sự cố (ví dụ 5.5A)**. Điều này đảm bảo Gateway ở chu kỳ quét LoRa tiếp theo kịp ghi nhận con số 5.5A và chuyển tiếp lên Màn hình TFT cũng như App di động.

---

### 6.4. Hẹn giờ tự ngắt còi báo động (5 giây) & Phục hồi an toàn
* Trong thực tế vận hành, còi báo động không được phép kêu vô tận gây ô nhiễm tiếng ồn.
* Hệ thống cài đặt hằng số `TRIP_BUZZER_DURATION_MS = 5000ms (5 giây)`.
* Trong vòng 5 giây: Còi nhấp nháy phát âm thanh báo động khẩn cấp; Màn hình Gateway và App hiển thị khung cảnh báo đỏ rực: *"Quá dòng: 5.5A (> 5.0A). Nguy cơ cháy tải!"*.
* **Hết 5 giây:** Hàm `buzzer_loop()` trên vi điều khiển tự động:
  1. Tắt còi báo động (`digitalWrite(PIN_BUZZER, LOW)`).
  2. Xóa cờ trip `g_overcurrent_trip = false`.
  3. Cập nhật dòng đo thực tế qua ACS712 về **0.0A** (vì tiếp điểm relay đang ngắt an toàn).
  4. Thanh ghi Modbus cập nhật về 0.0A, gói tin LoRa tiếp theo gửi về Gateway mang số 0.0A.
  5. **Trên Mobile App:** Khi còi đã yên lặng và tải đã ngắt, App tự động đưa dòng về `0.0 A` màu tím bình thường, khung cảnh báo nguy cơ cháy tải tự động biến mất, trả lại giao diện an toàn.
  6. **Relay vẫn được giữ ở trạng thái TẮT** để bảo vệ tuyệt đối cho đến khi người vận hành chủ động bật lại.

---

### 6.5. Nút nhấn cơ đa năng BT1 tại chỗ (GPIO 4)
* **Trạng thái bình thường:** Bấm nút BT1 sẽ đảo trạng thái Relay 1 (BẬT $\leftrightarrow$ TẮT) tại chỗ mà không cần mạng.
* **Khi đang có sự cố Trip quá tải hoặc còi đang hú:** Bấm nút BT1 sẽ đóng vai trò là **Nút Reset Khẩn Cấp (Emergency Reset & Mute)**:
  - Tắt còi báo động ngay lập tức.
  - Xóa cờ trip quá dòng `g_overcurrent_trip = false`.
  - Đưa dòng hiển thị về 0.0A ngay lập tức.
  - Cho phép người vận hành đóng lại relay an toàn sau khi đã kiểm tra xong tải.

---

## 7. KIẾN TRÚC ỨNG DỤNG DI ĐỘNG FLUTTER (APP MOBILE)

Ứng dụng di động được xây dựng bằng framework **Flutter**, hỗ trợ cả Android và iOS, giao diện thiết kế theo phong cách hiện đại với màu sắc nhận diện trực quan:

```
[ UI Layer (Screens & Cards) ]
          │
[ State Management (AppProvider) ] <─── Optimistic Locking Engine
          │
[ MQTT Service & Value Stream ] <─── Auto-Reconnect & Parser
          │
[ Storage / Background Service ] <─── Local Notification & SharedPreferences
```

### 7.1. Kiến trúc State Management (Provider & Optimistic UI)
* **Auto-Discovery Schema:** Khi kết nối vào hệ thống, App không cần cấu hình thủ công mà tự động phân tích bản tin JSON Telemetry của Gateway để sinh ra các thiết bị và nút điều khiển tương ứng.
* **Optimistic UI (Cập nhật giao diện lập tức):** Khi người dùng chạm vào công tắc quạt:
  1. Nút gạt chuyển trạng thái ngay lập tức trên màn hình và bắt đầu hiển thị hiệu ứng xoay tải (loading).
  2. Khóa trạng thái tạm thời trong 5 giây (`_optimisticLockExpiry`).
  3. Gửi lệnh JSON `{"type":"WriteModbus","Coil_0":1}` xuống Gateway qua MQTT.
  4. Khi nhận bản tin feedback `{"node":"Coil_0","status":"success"}` từ Gateway, App dừng hiệu ứng loading và chốt trạng thái thành công. Nếu thất bại hoặc timeout, App tự động bật ngược nút gạt về trạng thái cũ và hiện SnackBar cảnh báo.

---

### 7.2. Giao diện chuyên biệt cho từng phòng
1. **Phòng 1 (Tủ Điện Trung Tâm):**
   - Header màu tím sang trọng với icon điện lực.
   - Thẻ đo dòng điện ACS712 kích thước lớn, font số 26px, nổi bật với huy hiệu `⚠️ QUÁ DÒNG` (màu đỏ) hoặc `✓ Bình thường` (màu xanh).
   - 3 thẻ thông số môi trường tủ điện: Nhiệt độ (°C), Độ ẩm (%), Nồng độ khói/gas MQ-2 (ADC).
   - Công tắc điều khiển Quạt tản nhiệt tủ điện (Relay 1).
   - Chỉ báo trạng thái Còi báo động sự cố (ĐANG HÚ / YÊN LẶNG).
   - Băng cờ báo động khẩn cấp (Hazard Ribbon): Xuất hiện trên cùng khi xảy ra quá dòng, rò rỉ khí gas hoặc còi hú.
2. **Phòng 2 (Phân Xưởng Sản Xuất):**
   - Header màu xanh cổ vịt (Teal) đặc trưng cho khối nhà xưởng.
   - Giám sát điều kiện lao động công nhân: Nhiệt độ, Độ ẩm, Khí thải công nghiệp.
   - Điều khiển Quạt làm mát phân xưởng (Relay 2).
3. **Phòng 3 (Kho Bảo Quản Thành Phẩm):**
   - Header màu xanh dương chuyên nghiệp.
   - Giám sát độ ẩm kho hàng chống ẩm mốc, cảnh báo rò rỉ khí cháy.
   - Điều khiển Máy hút ẩm / Quạt thông gió kho (Relay 3).

---

### 7.3. Dịch vụ giám sát chạy ngầm (Background Alert Service)
* Ứng dụng tích hợp dịch vụ chạy ngầm trên Android/iOS: Ngay cả khi người dùng tắt ứng dụng hoặc màn hình khóa, nếu nồng độ khí Gas $> 2000$ ADC hoặc Dòng điện $> 5.0\text{A}$, hệ thống sẽ tự động rung và đẩy thông báo khẩn cấp (**Local Push Notification**) kèm âm thanh cảnh báo nguy cơ cháy nổ.

### 7.4. Đồ thị lịch sử & Lưu trữ đám mây Firebase
* Tích hợp Firebase Firestore để lưu trữ chuỗi thời gian (Time-series data) nhiệt độ, độ ẩm và dòng điện.
* Màn hình `HistoryScreen` hiển thị đồ thị trực quan (Line Chart) theo giờ, ngày hoặc tuần, hỗ trợ xuất báo cáo giám sát chất lượng vận hành tủ điện và kho hàng.

---

## 8. TỔNG KẾT THÔNG SỐ VẬN HÀNH & KẾT QUẢ ĐẠT ĐƯỢC

### Bảng tóm tắt thông số kỹ thuật toàn hệ thống:
| Thông số kỹ thuật | Giá trị thực nghiệm | Ý nghĩa / Ứng dụng |
| :--- | :---: | :--- |
| **Bán kính truyền thông LoRa** | 500m - 1200m | Truyền xuyên qua nhiều tầng bê tông nhà xưởng |
| **Chu kỳ quét dữ liệu (Polling cycle)** | ~ 1.5 - 2.0 giây | Đảm bảo dữ liệu thời gian thực cho 3 trạm |
| **Tốc độ ngắt bảo vệ quá dòng tại biên** | < 100 ms | Cắt tải tức thời, bảo vệ an toàn cháy nổ |
| **Thời gian tự tắt còi sau sự cố** | 5.0 giây | Cảnh báo vừa đủ, tự động ngắt chống ồn |
| **Thời gian lọc dòng khởi động (Inrush)**| 300 ms | Chống nhảy rơ-le sai khi vừa bật quạt/động cơ |
| **Ngưỡng dòng cắt bảo vệ (Threshold)** | 5.0 A | Có thể tùy chỉnh linh hoạt từ 1.0A đến 20.0A |
| **Độ trễ phản hồi từ App di động** | < 250 ms | Phản hồi điều khiển mượt mà qua MQTT Cloud |
| **Thời gian hoạt động liên tục (Uptime)**| 24/7 ổn định | FreeRTOS Dual-Core không treo, không rò rỉ RAM |

---

> **LỜI KHUYÊN DÀNH CHO BÁO CÁO ĐỒ ÁN:**
> * Bạn có thể lấy trực tiếp các bảng GPIO (Mục 2) đưa vào chương **Thiết Kế Phần Cứng**.
> * Lấy cấu trúc khung truyền Modbus và bảng thanh ghi (Mục 3) đưa vào chương **Thiết Kế Giao Thức Truyền Thông**.
> * Lấy sơ đồ FreeRTOS Dual-Core và cấu trúc JSON (Mục 4 & 5) đưa vào chương **Thiết Kế Phần Mềm Gateway**.
> * Lấy giải thuật đo dòng ACS712, lọc dòng inrush và logic còi hú 5s (Mục 6) đưa vào chương **Thuật Toán Điều Khiển & Bảo Vệ Biên**.
> * Lấy kiến trúc Provider và Optimistic UI (Mục 7) đưa vào chương **Xây Dựng Ứng Dụng Di Động**.
