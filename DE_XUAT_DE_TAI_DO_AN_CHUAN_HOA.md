# BẢN ĐỀ XUẤT ĐỀ TÀI TỐT NGHIỆP (ĐÃ CHUẨN HÓA 100% THEO CODE THỰC TẾ)
## (Kính gửi Giảng viên Hướng dẫn xem duyệt)

---

### 1. TÊN ĐỀ TÀI CHÍNH THỨC
* **Tên đề tài tiếng Việt:**  
  **"Thiết kế hệ thống giám sát và cảnh báo an toàn nhà xưởng ứng dụng công nghệ không dây LoRa"**
* **Tên đề tài tiếng Anh (English Title):**  
  **"Design and Implementation of LoRa-based Workshop Environmental, Electrical Load Monitoring and Safety Alarm System"**

---

### 2. TÍNH CẤP THIẾT VÀ MỤC TIÊU ĐỀ TÀI

Trong các nhà xưởng và cơ sở sản xuất, việc đảm bảo an toàn vận hành đối mặt với 2 thách thức cốt lõi:
1. **Giám sát và bảo vệ quá dòng phụ tải (Smart Breaker / Smart Contactor):** Động cơ và phụ tải tủ điện khi vận hành liên tục rất dễ gặp sự cố quá tải, chập cháy, phát sinh dòng điện vượt mức định mức và phát nhiệt mạnh. Cần 01 điểm đo dòng tập trung chính xác bằng ACS712 kết hợp tiếp điểm Relay 1 để theo dõi dòng điện tiêu thụ liên tục và **tự động cắt tải bảo vệ tức thời (< 100ms)** khi phát hiện quá dòng, đồng thời hú còi báo động (tự ngắt sau 5 giây chống ô nhiễm tiếng ồn) và phát tín hiệu cảnh báo khẩn cấp đến người quản lý qua App di động.
2. **An toàn vi khí hậu và PCCC:** Mỗi phân xưởng, kho hàng có yêu cầu vi khí hậu khác nhau (nhiệt độ, độ ẩm cần duy trì hợp lý để bảo vệ máy móc, con người và chống ẩm mốc hàng hóa). Giám sát liên tục nhiệt ẩm (DHT11) và nồng độ khói khí gas (MQ-2) là điều kiện sống còn để phòng ngừa cháy nổ xưởng.

* **Mục tiêu của đề tài:**  
  Xây dựng hệ thống hoàn chỉnh gồm **01 Bộ điều khiển trung tâm (Gateway)** giao tiếp không dây hai chiều với **03 Trạm giám sát Slave** thông qua giao thức **LoRa Modbus RTU**, xử lý liên động tự động ngắt tải bảo vệ quá dòng tại biên (< 100ms), tự ngắt còi an toàn sau 5 giây, hẹn giờ độc lập qua chip RTC DS3231, hiển thị trực quan trên màn hình TFT 1.8 inch, lưu trữ dữ liệu lịch sử trên nền tảng Firebase và đồng bộ dữ liệu thời gian thực hai chiều lên Ứng dụng di động (Flutter App) cùng Web Server cấu hình nội bộ.

---

### 3. THIẾT KẾ PHẦN CỨNG CHUẨN HÓA (UNIVERSAL SLAVE PCB)
* **Khối xử lý trung tâm Slave:** Sử dụng vi điều khiển ESP32 WROOM-32 (38 chân) xử lý đa nhiệm, đọc kênh ADC1 chống nhiễu và giao tiếp UART phần cứng tốc độ cao.
* **Khối truyền thông & Định danh (DIP Switch 4-bit):** Module LoRa UART kết nối qua UART2 phần cứng (RX2: IO16, TX2: IO17) truyền nhận hai chiều tin cậy xuyên tường + Cụm DIP Switch 4-bit (Slave1: IO35, Slave2: IO32, Slave3: IO33, Slave4: IO25) để gạt chọn cứng địa chỉ trạm giúp cả 3 mạch Slave nạp chung 1 bộ firmware duy nhất. Vị trí Switch 4 tận dụng làm chế độ Tự kiểm tra phần cứng (Self-Test Mode) hoặc mở rộng công nghiệp.
* **Khối đầu vào cảm biến:** Tích hợp sẵn cổng cắm cảm biến nhiệt độ - độ ẩm DHT11 (IO27), IC đo dòng hiệu ứng Hall ACS712 (IO34 - ADC1) và cổng cảm biến khói Gas MQ-2 (SENSOR_VP / IO36 - ADC1).
* **Khối công suất đầu ra & Điều khiển tại chỗ:** Trên sơ đồ nguyên lý và PCB hỗ trợ sẵn 03 Relay (relay1: IO18, relay2: IO21, relay3: IO23) và 03 Nút bấm cơ (BT1: IO4, BT2: IO19, BT3: IO22). Khi vận hành thực tế ở 3 phòng, mỗi Slave kích hoạt 1 cặp Relay - Nút bấm tương ứng:
  - **Phòng 1:** Dùng BT1 - Relay 1 làm tiếp điểm đóng ngắt phụ tải điện chính / Khởi động từ bảo vệ tủ điện (kết hợp đo dòng ACS712 ngắt tải tức thời khi quá dòng, nút BT1 kiêm nút Reset sự cố & Mute còi).
  - **Phòng 2:** Dùng BT2 - Relay 2 điều khiển quạt làm mát / thông gió xưởng sản xuất.
  - **Phòng 3:** Dùng BT3 - Relay 3 điều khiển máy hút ẩm kho hàng.
* **Khối âm thanh phản hồi & Cảnh báo (Buzzer):** Tích hợp 01 Còi Buzzer chip trên bo mạch (IO13) với các nhiệm vụ:
  1. Phát âm thanh báo động khẩn cấp tại chỗ khi xảy ra sự cố quá dòng, cháy khói hoặc quá nhiệt.
  2. Tích hợp bộ đếm tự động ngắt còi sau 5 giây (`TRIP_BUZZER_DURATION_MS = 5000ms`) để chống ô nhiễm tiếng ồn công nghiệp.
  3. Hỗ trợ tắt còi và reset sự cố tức thời bằng nút bấm cơ tại chỗ (BT1/BT2/BT3) hoặc điều khiển từ xa qua Mobile App.

#### Bảng phân bổ chân (Pinout) chuẩn xác theo sơ đồ nguyên lý phần cứng ESP32:
| Nhóm chức năng | Thiết bị kết nối | Chân ESP32 (GPIO) | Ghi chú kỹ thuật |
| :--- | :--- | :--- | :--- |
| **1. Cảm biến đầu vào** | • Cảm biến Gas/Khói MQ-2<br>• Cảm biến dòng ACS712<br>• Cảm biến nhiệt ẩm DHT11 | • SENSOR_VP (GPIO 36)<br>• IO34 (GPIO 34)<br>• IO27 (GPIO 27) | SENSOR_VP và IO34 thuộc ADC1 chống nhiễu (ACS712 lắp tại 01 điểm đo duy nhất ở Phòng 1). Chân Data DHT11 kết nối IO27. |
| **2. Điều khiển công suất** | • Relay 1 (Đóng ngắt / Bảo vệ quá tải Tủ điện P1)<br>• Relay 2 (Quạt làm mát Xưởng P2)<br>• Relay 3 (Máy hút ẩm Kho P3)<br>• Còi Buzzer chip trên mạch | • IO18 (GPIO 18)<br>• IO21 (GPIO 21)<br>• IO23 (GPIO 23)<br>• IO13 (GPIO 13) | Mỗi Slave kích hoạt 1 kênh Relay tương ứng làm tải chính. Relay 1 kết hợp ACS712 cắt tải tức thì khi quá dòng. Buzzer (IO13) báo động khẩn cấp với cơ chế tự ngắt sau 5 giây chống ồn. |
| **3. Nút bấm tại chỗ** | • Nút BT1 (Phòng 1: Bật/tắt tải & Reset quá tải & Mute còi)<br>• Nút BT2 (Phòng 2: Bật/tắt tải & Mute còi)<br>• Nút BT3 (Phòng 3: Bật/tắt tải & Mute còi) | • IO4 (GPIO 4)<br>• IO19 (GPIO 19)<br>• IO22 (GPIO 22) | Cấu hình INPUT_PULLUP, 1 chân nối GND. Nút BT1 đóng vai trò nút Emergency Reset sự cố quá dòng và Mute còi tại chỗ. |
| **4. LoRa & DIP Switch 4-bit** | • LoRa UART (RX2, TX2)<br>• Slave 1 (Switch 1)<br>• Slave 2 (Switch 2)<br>• Slave 3 (Switch 3)<br>• Slave 4 (Switch 4) | • IO16 (RX2), IO17 (TX2)<br>• IO35 (GPIO 35)<br>• IO32 (GPIO 32)<br>• IO33 (GPIO 33)<br>• IO25 (GPIO 25) | UART2 phần cứng tốc độ cao 9600 bps. Gạt Switch 1..3 chọn Phòng 1..3 (1 code chung duy nhất). Switch 4 (IO25) làm Self-Test Mode hoặc mở rộng Phòng 4. |

---

### 4. CHI TIẾT VẬN HÀNH TẠI 03 PHÒNG CHỨC NĂNG

| Phòng / Khu vực | Cảm biến kết nối | Tải & Nút bấm | Kịch bản tự động hóa & Bảo vệ biên |
| :--- | :--- | :--- | :--- |
| **PHÒNG 1: TỦ ĐIỆN TỔNG & PHÂN PHỐI**<br>*(Gạt Switch 1: IO35)*<br>Cấp nguồn chính toàn xưởng. Nguy cơ: quá dòng, chập cháy, nhiệt tủ cao. | • Đo dòng ACS712 (IO34): Điểm đo dòng DUY NHẤT toàn xưởng, kết hợp Relay 1 bảo vệ quá dòng.<br>• Nhiệt/Ẩm DHT11 (IO27): Giám sát nhiệt ẩm khoang tủ.<br>• Báo khói Gas MQ-2 (IO36): Cảnh báo chập cháy sinh khói. | • Relay 1 (IO18): Tiếp điểm đóng ngắt phụ tải điện chính / Khởi động từ bảo vệ tủ điện (kết hợp ACS712).<br>• Nút BT1 (IO4): Bật/tắt tải tại chỗ, kiêm nút Reset sự cố quá tải & Tắt còi khẩn cấp. | **• Bảo vệ quá dòng thông minh (Smart Breaker):** Dòng điện ACS712 vượt ngưỡng định mức (> 5.0A, ví dụ 5.5A) $\rightarrow$ Tự động cắt tiếp điểm Relay 1 ngắt tải tức thì trong < 100ms để bảo vệ phụ tải và chống cháy nổ; Còi Buzzer hú báo động và tự động ngắt sau 5 giây (chống ồn); Màn hình TFT Gateway và App điện thoại hiện cảnh báo quá dòng đỏ rực. Hết 5 giây (hoặc khi bấm nút BT1 Reset), dòng tự động đưa về 0.0A an toàn.<br>**• Nhiệt độ tủ > 45°C:** Kích hoạt cảnh báo quá nhiệt tủ điện và còi báo.<br>**• Phát hiện khói Gas (MQ-2):** Hú còi báo động khẩn cấp + Đẩy cảnh báo cháy nổ đỏ về App điện thoại. |
| **PHÒNG 2: PHÂN XƯỞNG SẢN XUẤT**<br>*(Gạt Switch 2: IO32)*<br>Nơi công nhân làm việc, vận hành máy. Cần làm mát, thoáng khí, an toàn PCCC. | • Nhiệt/Ẩm DHT11 (IO27): Vi khí hậu xưởng.<br>• Báo khói Gas MQ-2 (IO36): Cháy xưởng.<br>• Đo dòng ACS712: BỎ TRỐNG (Không lắp). | • Relay 2 (IO21): Quạt hút / Hệ thống làm mát xưởng sản xuất.<br>• Nút BT2 (IO19): Bật/tắt tại chỗ & Mute còi. | **• Nhiệt độ phòng > 32°C:** Tự động kích hoạt quạt làm mát qua Relay 2 (IO21).<br>**• Hết ca làm việc (17h30):** Bộ máy hẹn giờ Gateway tự ngắt Relay 2 tiết kiệm điện.<br>**• Phát hiện khói:** Hú còi báo động xưởng + Cảnh báo tức thời về điện thoại. |
| **PHÒNG 3: KHO HÀNG HÓA & VẬT TƯ**<br>*(Gạt Switch 3: IO33)*<br>Kho chứa nguyên vật liệu, thành phẩm. Yêu cầu chống ẩm mốc và phát hiện cháy sớm. | • Nhiệt/Ẩm DHT11 (IO27): Giám sát ẩm mốc.<br>• Báo khói Gas MQ-2 (IO36): Cháy kho kín.<br>• Đo dòng ACS712: BỎ TRỐNG (Không lắp). | • Relay 3 (IO23): Máy hút ẩm / Quạt thông gió kho.<br>• Nút BT3 (IO22): Bật/tắt tại chỗ & Mute còi. | **• Độ ẩm không khí > 75%:** Tự động bật máy hút ẩm qua Relay 3 (IO23) chống ẩm mốc.<br>**• Ban đêm (21h - 05h):** Chạy chu kỳ hút ẩm sương đêm theo lịch RTC Gateway.<br>**• Phát hiện khói:** Ngắt máy hút ẩm, kích còi báo động khẩn cấp. |

---

### 5. BỘ ĐIỀU KHIỂN TRUNG TÂM (GATEWAY) VÀ HỆ THỐNG PHẦN MỀM
* **Khối thu phát tập trung FreeRTOS Dual-Core:** Gateway ESP32 đóng vai trò LoRa Master, thu nhận dữ liệu không dây từ 03 Slave với khung bản tin Modbus RTU công nghiệp kiểm tra toàn vẹn CRC16. Phân tách rõ ràng Core 1 xử lý thời gian thực Modbus và Core 0 xử lý WiFi/MQTT/Web.
* **Màn hình hiển thị tại chỗ TFT 1.8 inch ST7735:** Hiển thị trực quan thời gian thực từ RTC, địa chỉ IP WiFi, trạng thái MQTT Broker và tình trạng kết nối Online/Offline của từng Slave.
* **Hẹn giờ độc lập tại chỗ:** Tích hợp chip thời gian thực (RTC DS3231) đảm bảo bộ máy Hẹn giờ (Schedule Engine) chạy độc lập chính xác 100% theo ca kíp nhà xưởng mà không phụ thuộc vào kết nối Internet.
* **Bảo vệ liên động tại biên (Edge Linkage):** Bộ máy liên động Linkage Engine xử lý trực tiếp tại biên: Tự động ngắt tiếp điểm Relay 1 cắt tải tức thời (< 100ms) khi dòng ACS712 vượt ngưỡng định mức (> 5.0A), đồng thời hú còi cảnh báo 5 giây tự tắt và khóa lưu dòng đỉnh sự cố (Peak Hold) cho màn hình và App; Kích hoạt quạt làm mát xưởng khi quá nhiệt và báo động khẩn cấp khi có khói gas MQ-2.
* **Giao diện Web Server cấu hình nội bộ (Web Portal):** Tích hợp máy chủ Web nội bộ lưu trữ trực tiếp trong bộ nhớ Flash LittleFS của Gateway, cho phép kỹ thuật viên dùng trình duyệt web để: (1) Cài đặt ngưỡng cảnh báo; (2) Cấu hình quy tắc liên động và lịch hẹn giờ ca kíp; (3) Giám sát trạng thái Online/Offline và tỷ lệ gói tin LoRa của 03 Slave mà **KHÔNG CẦN CẮM DÂY NẠP LẠI CODE**.
* **Ứng dụng di động (Flutter App):** Thiết kế giao diện chuyên biệt cho từng phòng, điều khiển bật/tắt thủ công (Manual Override) với Optimistic UI, tự động đưa dòng về 0.0A và xóa cảnh báo khi an toàn, nhận thông báo đẩy khẩn cấp (Push Notification) kèm chuông báo động đỏ khi có sự cố cháy nổ hoặc quá dòng.

---

### 6. KHẢ NĂNG THỰC NGHIỆM VÀ DEMO TRÊN BÀN BẢO VỆ
* **Mô hình phần cứng trực quan:** Lắp đặt mô hình 03 phòng bằng khung mica/hộp kỹ thuật độc lập, các Slave truyền dữ liệu không dây LoRa về Gateway mà không cần kéo dây tín hiệu.
* **Điều khiển thủ công & Đồng bộ 2 chiều:** Thử nghiệm bấm nút cơ học tại chỗ $\rightarrow$ Relay lập tức chuyển mạch, đồng thời công tắc trên App Flutter tự động đảo trạng thái theo thời gian thực.
* **Kịch bản biểu diễn hoàn chỉnh:**
  1. **Bài test ngắt bảo vệ quá dòng thông minh:** Bật Relay 1, tăng tải dòng điện qua ACS712 vượt ngưỡng 5.0A (lên 5.5A) $\rightarrow$ Tiếp điểm Relay 1 nhảy cạch ngắt tải tức thì trong < 100ms $\rightarrow$ Còi Buzzer hú báo động và tự động tắt sau đúng 5 giây $\rightarrow$ Màn hình TFT Gateway và App Flutter hiện cảnh báo quá dòng đỏ rực $\rightarrow$ Hết 5 giây còi tắt và dòng tự động đưa về 0.0A an toàn (hoặc bấm nút BT1 để Reset sự cố ngay).
  2. **Bài test vi khí hậu xưởng P2:** Thổi nhiệt vào DHT11 $\rightarrow$ Quạt làm mát Relay 2 tự quay.
  3. **Bài test an toàn PCCC kho P3:** Xịt khói vào MQ-2 $\rightarrow$ Tự ngắt máy hút ẩm Relay 3, còi hú và App điện thoại reo chuông báo động đỏ.
  4. **Bài test đồng bộ 2 chiều:** Bấm nút BT1/BT2/BT3 tại chỗ hoặc bấm công tắc trên App Flutter $\rightarrow$ Relay đảo trạng thái tức thời.
