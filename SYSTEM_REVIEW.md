# SYSTEM REVIEW — Review chuyên sâu toàn hệ thống

> Trạng thái cuối: hoàn tất review tĩnh toàn bộ phạm vi source/config đã kiểm kê; giới hạn build và runtime được nêu cụ thể trong báo cáo.
> Phạm vi cuối: 4 project roots / 6 thành phần triển khai; 69 file và 19.974 dòng thuộc scope. Phụ lục A/B chứa inventory và các nhóm file loại trừ.

## Tiến độ review — checkpoint 1

- Phạm vi mã nguồn được đối chiếu với kiểm kê: **69/69 file, 19.974/19.974 dòng**. Danh sách và lý do loại trừ được đưa vào Phụ lục A và B của báo cáo này.
- Đã xác minh một số điểm trực tiếp trên source: queue chuyển MQTT raw write có item size 512 byte nhưng gửi/nhận địa chỉ con trỏ (modbus_config.cpp:373,376,408); topic telemetry mặc định Gateway là modbus/data (common.cpp:31), trong khi backend là modbus/values (backend/index.js:31); backend tắt xác thực chứng chỉ TLS khi không có CA (backend/index.js:45–46); app publish MQTT QoS 0 (mqtt_service.dart:264); UI lịch thay danh sách action thành một action khi lưu (schedule_screen.dart:656); lịch sử Firebase dùng HTTP GET trực tiếp (firebase_history_service.dart:24).
- Kiểm tra công cụ: node --check backend/index.js thành công; npm chỉ khai báo script start, không có script test. Dart SDK 3.7.2 và package_config Flutter tồn tại. Flutter launcher không trả kết quả trong thời gian chờ và đã được ngắt; chưa chạy Flutter test/build. PlatformIO chưa có command trong PATH; đang kiểm tra binary cài sẵn trước khi quyết định build offline.
- Chưa kết luận mức độ nghiêm trọng cuối cùng. Các phát hiện đang được đối chiếu thêm với handler, tác động và phương pháp kiểm thử an toàn.

## Tiến độ review — checkpoint 2

- Dart analyzer đã phân tích Flutter app: **0 errors, 3 warnings, 75 info/hints**. Các cảnh báo là unnecessary non-null assertions trong home_screen.dart (dòng 423, 1614, 1616); phần còn lại chủ yếu lint (print trong production, dấu ngoặc nhọn) và deprecated withOpacity. Analyzer sau đó thoát mã 1 vì cố ghi Dart telemetry session ở AppData và nhận Access denied; không có báo lỗi Dart compile trong phần output đã thu được.
- PlatformIO Core 6.2.0 cùng platform/toolchain ESP32 và package đã có trong cache. Bước tiếp theo là build offline cho Gateway và ba firmware slave; không upload thiết bị.
- Node.js syntax check cho backend đã thành công. package.json chỉ có script start, không có test script; không chạy backend vì sẽ kết nối broker/Firebase thật.

## Tiến độ review — checkpoint 3

- PlatformIO build Gateway đã được thử sau khi phát hiện Core/toolchain có sẵn. Build dừng trước biên dịch vì PlatformIO cần khóa package manager ở C:\\Users\\ADMIN\\.platformio\\platforms.lock nhưng thao tác bị từ chối quyền. Không có thiết bị nào được upload/điều khiển; không cài package và không đổi cấu hình/quyền hệ thống. Do trở ngại này, chưa thể kết luận firmware có build thành công.
- `platformio run --offline` không được Core 6.2.0 hỗ trợ; lần thử build thực tế sau đó bị chặn bởi quyền ghi global lock. Ba slave có cùng giới hạn global package manager và chưa được build riêng.
- Đang kiểm tra test Flutter hiện có theo chế độ không tải dependency; không chạy backend/service thật do chúng kết nối broker/Firebase ngoài máy.

## Tiến độ review — checkpoint 4

- Static syntax: Node kiểm tra cú pháp backend thành công; các script JavaScript nhúng trong Gateway SPA (3 khối) và trang cục bộ của từng slave (mỗi trang 1 khối) đều parse được bằng Node mà không thực thi.
- Flutter analyzer: 0 error, 3 warning và 75 info/hint. Analyzer kết thúc với exit code 1 do quyền ghi file telemetry trong AppData bị từ chối; không có lỗi compile Dart được báo trong kết quả.
- Kiểm thử: thư mục test Flutter không có test file. Đã thử chạy Flutter test ở chế độ không tải package; runner không xuất kết quả sau khoảng 40 giây và được ngắt. Backend không có npm test script. Không khởi động backend vì nó kết nối MQTT/Firebase.
- PlatformIO: build Gateway dừng trước biên dịch vì không ghi được global package-manager lock. Chưa build được 3 firmware slave. Không thay đổi quyền, cấu hình global, cài package, kết nối thiết bị hoặc upload firmware.
- Đã xác minh thêm: Flutter config sync bỏ qua snapshot rỗng nhưng thay toàn bộ danh sách thiết bị với snapshot không rỗng; Gateway chỉ đưa node đang valid vào snapshot config. Điều này có thể tạo trạng thái cũ hoặc mất node tạm thời khi slave chập chờn.
- Đã hoàn tất tổng hợp kiến trúc, luồng dữ liệu, vấn đề có bằng chứng, bảng điểm, lộ trình và đối chiếu phạm vi trong SYSTEM_REVIEW.md.

**Ngày review:** 11/12/2026  
**Trạng thái:** Review tĩnh trên toàn bộ phạm vi source/config đã kiểm kê hoàn tất; build firmware và xác minh runtime còn bị giới hạn như mô tả bên dưới.  
**Phạm vi đọc:** 69/69 file, 19.974/19.974 dòng vật lý thuộc phạm vi (100%). Đây là độ bao phủ đọc/kiểm tra source, không phải độ bao phủ test.

## Tóm tắt điều hành

Hệ thống giám sát và điều khiển ba cụm cảm biến/relay ESP32. Ba slave đo cảm biến và điều khiển đầu ra tại chỗ; Gateway ESP32 đọc/ghi Modbus RTU qua LoRa, chạy lịch và luật liên động, cung cấp web UI/API, đồng thời giao tiếp MQTT. Flutter giám sát/điều khiển; Node.js bridge lưu telemetry vào Firebase Realtime Database và gửi FCM.

Luồng chức năng chính đã có trong source, nhưng chưa đủ căn cứ để gọi là ổn định hoặc sẵn sàng vận hành thực tế. Phát hiện nghiêm trọng nhất là Gateway tạo FreeRTOS queue có item 512 byte nhưng gửi/nhận địa chỉ con trỏ, có thể gây đọc tràn và ghi đè stack khi xử lý lệnh MQTT. Các vấn đề lớn khác gồm xác thực/quản lý mật khẩu yếu, thiếu kiểm tra độ dài Modbus, chi phí compile công thức ở từng lần xử lý, topic backend mặc định không khớp, lịch bỏ lỡ thời điểm và UI lịch có thể xóa action còn lại.

**Kết luận triển khai:** Chưa nên đưa cấu hình hiện tại vào vận hành điều khiển thiết bị thật trước khi xử lý Critical/High, chạy build firmware trong môi trường có quyền phù hợp và kiểm thử giao thức/an toàn trên bench cô lập.

## 1. Phạm vi và phương pháp

### 1.1 Kiểm kê

Workspace có bốn project root chứa sáu thành phần triển khai:

| Thành phần | File | Dòng | Vai trò |
|---|---:|---:|---|
| Gateway ESP32 + web UI + dữ liệu LittleFS | 34 | 8.447 | Modbus/LoRa, config, linkage/schedule, web, MQTT |
| Flutter Android app | 25 | 7.668 | Dashboard, lệnh, lịch, cảnh báo, lịch sử |
| Node.js backend | 2 | 259 | MQTT bridge, Firebase RTDB, FCM, health endpoint |
| Slave1 — tủ điện | 2 | 1.326 | Dòng điện, nhiệt/ẩm/khí, relay/buzzer |
| Slave2 — phân xưởng | 2 | 1.108 | Nhiệt/ẩm/khí, relay/buzzer |
| Slave3 — kho | 2 | 1.122 | Nhiệt/ẩm/khí, relay/buzzer |
| Scripts .github của Gateway | 2 | 44 | Hook hỗ trợ hiện đại hóa Java, không thuộc runtime |
| **Tổng** | **69** | **19.974** | **100% file/dòng thuộc phạm vi đã đọc** |

Đã quét 11.802 file trong workspace; 11.733 file ngoài phạm vi bị loại theo nhóm: dependencies npm bên thứ ba; thư viện/platform/build/cache PlatformIO, Flutter, Gradle/NDK; file sinh tự động hoặc biên dịch; metadata IDE/VCS; binary/asset; tài liệu và dữ liệu không phải source; cấu hình máy cục bộ; Firebase client config sinh tự động; output phân tích trước đó. Cấu hình runtime JSON, manifest và project config được giữ trong scope. Thư mục test Flutter không có test file.

Hai hook scripts .github được tính vào 69 file và đã đọc nhưng không phải chức năng runtime. Không chạy hook vì không cần cho review và có thể tác động môi trường công cụ.

### 1.2 Công nghệ

- **Firmware:** ESP32 Arduino, C++, PlatformIO, FreeRTOS queues/semaphores, UART2, Modbus RTU/CRC16, LoRa, Wi-Fi, Preferences/NVS, LittleFS, DS3231, DHT11, MQ-2, ACS712, relay/buzzer, TFT.
- **Gateway web:** HTML/CSS/JavaScript SPA, AsyncWebServer, REST JSON.
- **Mobile:** Flutter/Dart, Provider, MQTT client, SharedPreferences, Firebase Messaging/notifications, HTTP RTDB API.
- **Backend:** Node.js, MQTT, Firebase Admin SDK/Realtime Database, FCM và HTTP health endpoint.
- **Build/config:** PlatformIO, Gradle Android/Kotlin DSL; runtime config JSON.

### 1.3 Giới hạn phương pháp

Đối chiếu source/config đã kiểm kê cùng static syntax/analyzer commands có sẵn. Không flash firmware, mở relay, thay đổi dữ liệu thật, kết nối broker/Firebase hoặc thao tác phần cứng. Kết luận lỗi source có bằng chứng trực tiếp; broker ACL, Firebase rules, firmware trên bo mạch, sensor và wiring thực tế chưa được xác minh.

## 2. Tổng quan kiến trúc và chức năng

### 2.1 Vai trò và mối liên hệ

- **Gateway (doantotnghie):** nguồn cấu hình chính cho Slave ID, node, Modbus address/type, công thức scale, quyền ghi, linkage và schedule. Poll slave, cập nhật trạng thái, chạy action qua queue ghi Modbus, lưu config trong NVS/LittleFS, phục vụ web UI và publish/subscribe MQTT.
- **Slave1/2/3:** firmware theo vị trí; đọc cảm biến, cập nhật coil/register, xử lý relay/buzzer và một số ngưỡng cục bộ; giao tiếp Gateway qua UART2/LoRa. Mỗi board có AP/dashboard riêng.
- **Flutter app:** đọc telemetry/config qua MQTT, phát lệnh/lịch, lưu state cục bộ, nhận push/local notification và đọc history trực tiếp từ RTDB.
- **Backend:** nhận MQTT telemetry/alert, ghi telemetry theo slave vào RTDB, tạo FCM; không nằm giữa đường điều khiển trực tiếp App ↔ Gateway.
- **Gateway SPA:** gọi REST API cùng host để cấu hình Wi-Fi/MQTT/node/linkage/schedule, xem trạng thái và đồng bộ thời gian.
- **LittleFS JSON:** định nghĩa slave, node, địa chỉ, type, scale, lịch và luật; là contract giữa Gateway, firmware và App.

### 2.2 Sơ đồ kiến trúc

~~~mermaid
flowchart LR
    subgraph Field["Tầng thiết bị"]
      S1["Slave1: tủ điện<br/>ACS712, DHT11, MQ-2<br/>Relay, buzzer"]
      S2["Slave2: phân xưởng<br/>DHT11, MQ-2<br/>Relay, buzzer"]
      S3["Slave3: kho<br/>DHT11, MQ-2<br/>Relay, buzzer"]
    end
    GW["Gateway ESP32<br/>Modbus, linkage, schedule<br/>NVS + LittleFS + DS3231<br/>Web API + SPA, MQTT"]
    Browser["Trình duyệt quản trị"]
    Broker["MQTT broker<br/>telemetry / command / alert"]
    App["Flutter Android<br/>dashboard / điều khiển / lịch"]
    Backend["Node.js bridge<br/>MQTT → RTDB / FCM"]
    RTDB["Firebase Realtime Database"]
    FCM["Firebase Cloud Messaging"]

    S1 <-->|"Modbus RTU qua UART2 / LoRa"| GW
    S2 <-->|"Modbus RTU qua UART2 / LoRa"| GW
    S3 <-->|"Modbus RTU qua UART2 / LoRa"| GW
    Browser <-->|"HTTP REST"| GW
    GW <-->|"MQTT data, config, schedule, write, alert"| Broker
    App <-->|"MQTT telemetry và lệnh"| Broker
    Backend <-->|"MQTT telemetry và alert"| Broker
    Backend -->|"ghi history"| RTDB
    App -->|"đọc history trực tiếp"| RTDB
    Backend -->|"push topic alerts"| FCM
    FCM --> App
~~~

### 2.3 Luồng dữ liệu đầu cuối

~~~mermaid
sequenceDiagram
    participant Sensor as Cảm biến/relay Slave
    participant Gateway as Gateway ESP32
    participant Broker as MQTT broker
    participant App as Flutter App
    participant Backend as Node backend
    participant DB as Firebase RTDB
    participant Web as Browser SPA

    Sensor->>Gateway: Modbus response qua LoRa
    Gateway->>Gateway: CRC, decode register/coil, scale, cập nhật state
    Gateway->>Broker: Publish telemetry/config/schedule/alert
    Broker->>App: Telemetry và feedback
    App->>Broker: WriteModbus hoặc cập nhật schedule
    Broker->>Gateway: Lệnh điều khiển
    Gateway->>Sensor: Modbus write qua queue
    Gateway->>Web: REST JSON khi SPA poll
    Backend->>Broker: Subscribe telemetry/alert
    Broker->>Backend: Dữ liệu và cảnh báo
    Backend->>DB: Ghi history
    App->>DB: HTTP GET history trực tiếp
    Backend-->>App: FCM notification
~~~


### 2.4 Chức năng hiện có và luồng hoạt động

1. **Khởi động/khôi phục:** Gateway mở NVS, khởi tạo RTC/display/Wi-Fi, mount LittleFS rồi đọc slaves.json, slave_1..3.json, linkage.json và schedule.json vào cấu trúc fixed-capacity. Slave phục hồi ngưỡng từ Preferences, đọc DIP ID, thiết lập sensor/relay/buzzer, UART/LoRa và AP local. App đọc cache từ SharedPreferences rồi khởi tạo MQTT.
2. **Đo tại slave:** Slave1 đọc ACS712, DHT11 và MQ-2; Slave2/3 đọc DHT11 và MQ-2. Giá trị vào register/coil map, float dùng 2 register theo ABCD. Firmware xử lý một số threshold/relay/buzzer cục bộ.
3. **Polling Modbus:** Gateway tạo FC1/2/3/4 theo block config, gửi qua LoRa, kiểm CRC cơ bản, giải mã coil/register theo node type/bit/scale và cập nhật state. Lỗi liên tiếp đánh dấu slave offline, rồi polling được thử lại sau khoảng nghỉ.
4. **Điều khiển App:** App gửi WriteModbus gồm node/value và tùy chọn slave name qua topicSub. Gateway tra slave/node, kiểm tra rw, enqueue WriteCmd; worker ghi coil/register và gửi feedback. UI writable không thay kiểm tra Gateway.
5. **Linkage:** Engine đọc rule từ linkage.json, tra node theo tên, so giá trị/operator/ngưỡng và điều kiện chu kỳ; action được enqueue Modbus write, alert được enqueue MQTT. Một số threshold đồng bộ về slave theo mapping tên node.
6. **Schedule:** Gateway đọc DS3231, chọn rule theo day mask, so on_time/off_time mỗi giây rồi enqueue ON/OFF action. App và web API đọc/ghi lịch; App đồng bộ qua MQTT.
7. **MQTT:** Gateway quản lý broker/auth/TLS/certificate/topics, publish telemetry theo NVS report interval hoặc trigger, và nhận command/config/schedule. App có foreground và background MQTT client. Backend subscribe telemetry/alert.
8. **Web quản trị Gateway:** API cho Wi-Fi/AP/MQTT, scan Wi-Fi, CA certificate, report interval, slaves/nodes, linkage/schedule, debug, reboot và thời gian. SPA hiển thị dashboard, node values, trạng thái kết nối và form quản trị.
9. **Trang local slave:** AP riêng có dashboard polling /api/status, hiển thị sensors/relay/alarm; /api/relay và /api/buzzer điều khiển tại chỗ.
10. **Dashboard App:** AppProvider kết hợp config Gateway và dữ liệu MQTT vào Device/Node models; màn hình home, device list, alerts, history, MQTT config và schedule. State/cache một phần được lưu cục bộ.
11. **Lịch sử:** Backend ghi telemetry lên RTDB khi topic bằng cấu hình MQTT_TOPIC, giữ khoảng 50 record/slave. HistoryScreen gọi FirebaseHistoryService lấy 50 record, tạo series/chart/table và nội dung CSV clipboard.
12. **Thông báo:** Backend chuyển alert thành FCM tới topic alerts; app nhận FCM và local notification. Foreground/background MQTT cũng nhận alert nên có thể trùng thông báo.
13. **Ngưỡng:** App gửi thay đổi node writable; Gateway ghi Modbus, cập nhật state và có thể chuyển threshold về slave. Firmware lưu ngưỡng trong NVS. Độ chính xác phụ thuộc register map, scale và tên node.

### 2.5 Chức năng chưa hoàn thiện/rủi ro semantics

- Gateway tách form (scale đọc) và in_form (biểu thức ghi) thành hai trường; cấu hình runtime mẫu có in_form như x*10 cho form x*0.1. Vì vậy formula_apply_inverse() chỉ đánh giá biểu thức in_form được truyền vào, không xem đây là lỗi đảo công thức. Mục cần tối ưu là expression hiện được compile/free lặp lại theo từng lần áp dụng.
- report_interval UI ghi linkage.json nhưng MQTT publisher đọc report_interval NVS; không thấy đường áp dụng giá trị linkage config vào publisher.
- off_time thiếu bị gán 00:00 nhưng vẫn có giờ OFF.
- Scheduler khớp đúng phút, không catch-up; lịch qua đêm có thể bỏ lỡ OFF khi day mask chỉ bật ngày bắt đầu.
- Sửa schedule trong App chỉ lưu một action, có thể bỏ action phụ.
- Gateway chỉ đưa node valid vào config snapshot; App return nếu snapshot rỗng nhưng thay danh sách thiết bị bằng snapshot không rỗng. Node tạm thời offline có thể mất khỏi cache/UI, còn response rỗng giữ config cũ.
- Hành động nhiệt/ẩm của Slave2/3 phụ thuộc Gateway linkage theo source; khi Gateway/LoRa mất, luật trung tâm không chạy. Cần xác nhận yêu cầu fail-safe trước khi coi là thiết kế đúng.
- Chưa tìm thấy automated test cho Flutter/backend/firmware; build firmware chưa xác minh vì PlatformIO bị chặn trước compile.

### 2.6 Chưa đủ căn cứ để kết luận

Cấu hình thật ngoài hiện trường; credential đã đổi chưa; MQTT broker/ACL/topic permissions; Firebase RTDB rules và FCM access; sơ đồ mạch, DIP resistor, isolation/relay rating, LoRa link; độ chính xác/cách hiệu chuẩn ACS712/DHT11/MQ-2; hành vi reboot/mất mạng/mất điện/RTC; giao diện trên browser/điện thoại thật; và build firmware. Không chạy pentest hoặc phần cứng.

## 3. Review kiến trúc và mã nguồn

### Điểm hợp lý

- Ranh giới Gateway/slave/app/cloud bridge rõ; backend không chen vào đường điều khiển thời gian thực.
- Gateway chia module config, Modbus, MQTT, Wi-Fi, RTC, display, linkage, schedule và web server.
- Slave duy trì một phần bảo vệ/đầu ra cục bộ.
- App tách Provider, models, services, screens; backend bridge nhỏ.
- JSON runtime cho phép cập nhật một số map/rule mà không biên dịch lại firmware.

### Điểm cần cải thiện

- Fixed arrays và tên node dạng string tạo contract phân tán giữa JSON, Gateway, firmware và App.
- Config tĩnh bị trộn với live-validity; mất kết nối tạm thời có thể thay đổi danh sách config.
- Kiểm tra frame length/function/byte count chưa đồng đều.
- Queue ownership sai; nhiều xQueueSend không kiểm tra kết quả.
- Mỗi slave gộp hardware, Modbus, web UI string và JS/CSS trong một main.cpp; ba file lặp nhiều nội dung.
- Gateway SPA 3.376 dòng trong một index.html; home_screen.dart 2.590 dòng làm khó unit test/review.
- Topic defaults nằm rải ở Gateway/App/backend mà không có contract validation.
- API ghi JSON trực tiếp lên LittleFS; thiếu parse/schema validation rồi atomic replace.
- Hard-coded default credentials và tên/mapping làm tăng chi phí triển khai nhiều site.

**Tái cấu trúc:** Nên tách protocol/frame validation, config contract, scheduler và UI sau khi xử lý lỗi Critical/High và bổ sung tests. Chưa có căn cứ để rewrite toàn hệ thống.

## 4. Tính ổn định

- **Mất kết nối:** Gateway có timeout/offline detection và retry polling; BackgroundAlertService có autoReconnect/timer 30 giây. Foreground reconnect chủ yếu khi app resume.
- **Mất command:** QoS0, queue send unchecked và không có durable command có thể làm mất lệnh khi disconnect/queue đầy.
- **Mất slave/LoRa:** Có CRC và ngưỡng lỗi liên tiếp nhưng thiếu response identity/FC/length validation; linkage trung tâm không thể chạy khi mất Modbus.
- **Mất dữ liệu:** Queue pointer sai có nguy cơ memory corruption; MQTT QoS0 mất telemetry; backend chỉ lưu đúng topic; API có thể ghi config lỗi/dở.
- **Tự phục hồi:** Có reconnect/reload flags và sync threshold nhưng chưa có test chứng minh end-to-end. Backend health không phản ánh MQTT/DB.
- **Treo/độ trễ:** RTU đợi cố định 500 ms trước khi đọc và gom response tối đa khoảng 200 ms mỗi transaction; polling tuần tự tăng latency theo số block/slave. Mutex dùng portMAX_DELAY có thể block task.
- **Lịch:** Khớp đúng phút; missed window không phát lại; enqueue thất bại không báo chuẩn.
- **An toàn sensor:** Threshold/calibration/fail-safe chưa bench test; không suy ra safety từ source.

## 5. Bảo mật

- **Xác thực:** Gateway Basic Auth có credential cố định trong source. Slave AP có mật khẩu mặc định dùng chung và endpoint status/relay/buzzer không xác thực.
- **Transport:** Gateway/slave HTTP cổng 80; Basic Auth chỉ Base64. MQTT mặc định plaintext 1883; backend tắt certificate validation nếu thiếu CA.
- **Secrets:** Wi-Fi/AP/MQTT password được trả lại qua API đã xác thực; một số form gửi password qua GET; SPA lưu Basic Auth token localStorage; serial log có đường in AP password. Giá trị nhạy cảm được lược khỏi báo cáo.
- **MQTT authorization:** Defaults dùng broker public, user/password rỗng và topic dễ đoán; app không enforce ACL. Rủi ro thực tế phụ thuộc cấu hình broker chưa kiểm chứng.
- **Firebase:** App GET RTDB không mang Firebase Auth token. Rules mở thì dữ liệu có thể đọc rộng; rules đóng thì history lỗi. Rules chưa kiểm tra.
- **DOM/input:** SPA đưa name/desc/SSID vào innerHTML không escape. SSID có thể do AP lân cận điều khiển; config node có thể do người có API access nhập.
- **API:** Một số endpoint đổi cấu hình dùng GET; body linkage/schedule không giới hạn rõ, dùng static String và ghi thẳng file.
- Chưa kiểm tra broker ACL, Firebase rules, traffic/TLS thật hoặc credential rotation.

## 6. Hiệu năng

- Với ba slave hiện tại, workload có thể phù hợp ESP32 nếu bus ổn; delay 500 ms + response collection 200 ms khiến chu kỳ tăng tuyến tính theo block.
- Telemetry JSON nối tay trong buffer 4096; không guard mọi lần ghi và không escape string.
- Fixed arrays giúp RAM dễ ước lượng nhưng không thấy budget heap/high-water hay load test.
- Flutter home screen lớn, gây khó profiling/rebuild tối ưu.
- Backend parse message và lặp qua từng slave; workload hiện có vẻ nhỏ nhưng chưa benchmark RTDB writes/retention.
- QoS0 giảm overhead nhưng không bảo đảm giao nhận. Không có latency/CPU/RAM/radio loss/soak benchmark nên không đưa số đo hiệu năng.

## 7. UI/UX

- Có các thao tác chính: dashboard, trạng thái, MQTT, nodes, linkage, schedule, alerts và history; có App và dashboard local.
- Nhãn thiết bị tiếng Việt, online/offline và widget relay đã có.
- Mapping hard-coded trong UI; home screen chia logic theo Slave1/2/3 nên khó thêm thiết bị.
- Sửa rule schedule có thể xóa action phụ.
- Thẻ dòng điện có thể ép số đo thành 0 khi relay/buzzer off và dòng vượt ngưỡng.
- MQTT port chỉ kiểm tra rỗng; nhập không phải số có thể throw lúc lưu.
- Basic Auth trong localStorage và innerHTML động ảnh hưởng bảo mật/độ tin cậy.
- Chưa usability test hoặc browser rendering trên thiết bị thật; nhận xét UI dựa trên source.

## 8. Kiểm thử và xác minh thực tế
### Kết quả công cụ

| Kiểm tra | Kết quả |
|---|---|
| Node syntax backend/index.js | Pass |
| npm scripts | Chỉ có start; không có test script |
| Static parse JS nhúng | Pass: 3 script Gateway SPA và 1 script mỗi slave page |
| Dart analyzer | 0 error, 3 warning, 75 info/hint; 3 warning là unnecessary non-null assertion tại home_screen.dart 423, 1614, 1616. Exit cuối 1 do Access denied khi ghi Dart telemetry vào AppData, không phải compile diagnostic |
| PlatformIO discovery | Core 6.2.0 và ESP32 toolchain/platform có trong cache |
| PlatformIO Gateway build | Dừng trước compile do Access denied mở global C:\Users\ADMIN\.platformio\platforms.lock |
| Build Slave1/2/3 | Chưa chạy riêng do cùng giới hạn global package-manager lock |
| Flutter tests | Thư mục test không có test file; flutter test --no-pub không xuất kết quả sau khoảng 40 giây, đã ngắt |
| Backend/MQTT/Firebase runtime | Không chạy để tránh kết nối dịch vụ/data thật |
| Hardware/Modbus/relay | Không chạy, không upload firmware |

Static parse chỉ xác minh cú pháp, không chứng minh runtime. Firmware build là **chưa xác minh**, không kết luận “lỗi compile code”. Tỷ lệ 100% ở đây là source/config đã đọc, không phải test coverage.

## 9. Danh sách vấn đề phát hiện

Mức độ: **Critical** có thể gây hỏng memory/điều khiển nghiêm trọng; **High** có rủi ro bảo mật hoặc điều khiển đáng kể; **Medium** ảnh hưởng chức năng/khả năng phục hồi hoặc phụ thuộc điều kiện; **Low** lỗi UX/vận hành giới hạn.

### SR-01 — Queue raw write sao chép sai kích thước, nguy cơ hỏng memory

- **Project:** Gateway. **Severity:** Critical.
- **Vị trí:** doantotnghie/src/modbus_config.cpp, prepare_data_write_modbus() 371–376; process_pending_writes() 406–411.
- **Vấn đề/nguyên nhân:** Queue item 512 byte nhưng producer gửi địa chỉ con trỏ js và consumer nhận vào địa chỉ con trỏ rj. FreeRTOS copy 512 byte từ/vào vùng chứa biến con trỏ.
- **Ảnh hưởng:** Lệnh raw MQTT có thể đọc ngoài vùng nhớ và ghi đè stack, gây crash/corruption hoặc điều khiển không dự đoán.
- **Bằng chứng/xác minh:** Đối chiếu xQueueCreate(5,512) với địa chỉ biến con trỏ được truyền; source-level proof, chưa chạy trên firmware.
- **Giải pháp:** Queue struct có length + mảng char cố định hoặc queue pointer với item size sizeof(pointer), ownership/free rõ ràng; thêm boundary/queue-full tests.

### SR-02 — Parser Modbus Gateway thiếu kiểm tra frame kỳ vọng

- **Project:** Gateway. **Severity:** High.
- **Vị trí:** doantotnghie/src/modbus_config.cpp, rtu_send_receive() 90–103; parse_block_response() 180–202, 220–248.
- **Vấn đề/nguyên nhân:** Chỉ yêu cầu tối thiểu 4 byte, kiểm CRC và exception bit; không validate slave ID, function code, byte count hay expected length. parse_block_response nhận resp_len nhưng không dùng.
- **Ảnh hưởng:** Frame ngắn/sai function có thể làm đọc ngoài buffer, đánh dấu node valid với giá trị sai hoặc nhận nhầm response.
- **Bằng chứng/xác minh:** Đọc resp[3 + offset] và các register kế tiếp không có check resp_len tương ứng.
- **Giải pháp:** Kiểm ID/FC/count/length/exception/CRC và bounds trước decode; chỉ cập nhật valid sau khi frame hợp lệ.

### SR-03 — Slave đọc request Modbus vượt độ dài tối thiểu

- **Project:** Slave1, Slave2, Slave3. **Severity:** High.
- **Vị trí:** handle_modbus_rtu() — Slave1/src/main.cpp 950–995 (guard 961, req[4]/req[5] 994); Slave2/src/main.cpp 770–814 (guard 781, req[4]/req[5] 814); slave3/src/main.cpp 775–819 (guard 786, req[4]/req[5] 819).
- **Vấn đề/nguyên nhân:** Handler chấp nhận len >= 4, nhưng FC1/FC3 đọc req[4]/req[5], FC16 dùng req[6] và payload mà chưa xác minh độ dài theo function/count.
- **Ảnh hưởng:** Frame hỏng/bị cắt có thể làm firmware đọc ngoài buffer hoặc xử lý sai địa chỉ/count.
- **Bằng chứng/xác minh:** So sánh guard len với index thực tế được dùng trong các handler FC.
- **Giải pháp:** Parser chung xác minh CRC, function, chính xác length, byte count, range và exception trước thao tác.

### SR-04 — Compile lại expression cho từng lần áp dụng

- **Project:** Gateway. **Severity:** Low.
- **Vị trí:** doantotnghie/src/formula_engine.cpp, formula_apply() 9–20; doantotnghie/src/modbus_config.cpp, parse_block_response() 197–239 và write_node_rtu() 278.
- **Vấn đề/nguyên nhân:** Mỗi lần formula_apply() gọi te_compile(), evaluate rồi te_free(); việc đọc sensor gọi theo từng node/poll.
- **Ảnh hưởng:** Tạo overhead xử lý và heap allocation lặp lại trên ESP32; mức ảnh hưởng chưa được benchmark, không có bằng chứng đây là bottleneck hiện tại.
- **Bằng chứng/xác minh:** Đường compile/free trong formula_apply và các call sites trong Modbus read/write.
- **Giải pháp:** Đo chu kỳ/heap trước; nếu đáng kể, compile/cache expression một lần khi load config và giải phóng khi reload, hoặc biểu diễn scale tuyến tính bằng hệ số cố định.

### SR-05 — Gateway dùng credential quản trị cố định qua HTTP

- **Project:** Gateway. **Severity:** High.
- **Vị trí:** doantotnghie/src/web_server.cpp, hằng WEB_USERNAME/WEB_PASSWORD 21–24, is_authenticated() 120–124; doantotnghie/src/wifi_manager.cpp, init_wifi() 6–45.
- **Vấn đề/nguyên nhân:** Credential quản trị cố định trong source; server dùng cổng 80 và Basic Auth qua HTTP. Wi-Fi manager có đường in AP password ra serial. Giá trị secret được lược khỏi báo cáo.
- **Ảnh hưởng:** Có thể lộ credential qua source, network/serial log; truy cập quản trị cho phép đổi cấu hình, relay, lịch và reboot.
- **Bằng chứng/xác minh:** Hằng credential, port và log call nằm trực tiếp trong source.
- **Giải pháp:** Bỏ mật khẩu mặc định dùng chung; provisioning/rotation unique per device; không log secret; bảo vệ management bằng TLS hoặc mạng quản trị cô lập.

### SR-06 — Slave AP mặc định chung và API điều khiển không xác thực

- **Project:** Slave1/2/3. **Severity:** High.
- **Vị trí:** Slave1/src/main.cpp, hằng AP_PASSWORD 11–12, init_web_server() routes 1135–1160, setup() 1173–1239; Slave2/src/main.cpp, 11–12, init_web_server() 927–955, setup() 964–1024; slave3/src/main.cpp, 11–12, init_web_server() 943–969, setup() 980–1042.
- **Vấn đề/nguyên nhân:** Ba AP dùng cùng mật khẩu mặc định; /api/status, /api/relay, /api/buzzer không kiểm tra auth/token. Không ghi giá trị password vào đây.
- **Ảnh hưởng:** Người truy cập được AP có thể xem sensor/threshold và đổi relay/mute alarm.
- **Bằng chứng/xác minh:** Route trực tiếp trả state/đổi output, không có kiểm tra xác thực.
- **Giải pháp:** Credential riêng, rotate bắt buộc, auth/authorization endpoint, chống replay nếu cần, giới hạn AP và audit control.

### SR-07 — Password truyền qua GET, trả lại và token lưu localStorage

- **Project:** Gateway web + SPA. **Severity:** High.
- **Vị trí:** doantotnghie/data/index.html, doLogin() 2031–2041, saveWifi() 2321–2324, saveMqtt() 2351–2365; doantotnghie/src/web_server.cpp, get_wifi_config() 309–315, get_ap_config() 321–327, get_mqtt_config_api() 388–409, route registrations 1116–1119 và 1163–1164.
- **Vấn đề/nguyên nhân:** Basic Auth token nằm localStorage; Wi-Fi/MQTT password nằm trong GET query; config API trả Wi-Fi/AP/MQTT password dạng JSON. Các endpoint yêu cầu auth nhưng transport là HTTP.
- **Ảnh hưởng:** Query có thể vào history/log; browser compromise hoặc XSS có thể lấy token/secret.
- **Bằng chứng/xác minh:** fetch URLs, handlers trả password, doLogin lưu localStorage.
- **Giải pháp:** POST body + TLS; không trả password đã lưu, chỉ configured flag; bỏ localStorage token, dùng session ngắn hạn phù hợp.

### SR-08 — Backend tắt xác minh TLS certificate khi thiếu CA

- **Project:** Node backend. **Severity:** High.
- **Vị trí:** doantotnghie/backend/index.js, mqttOptions 38–46.
- **Vấn đề/nguyên nhân:** Không tìm thấy ca.crt thì rejectUnauthorized=false.
- **Ảnh hưởng:** Nếu URI là mqtts, client có thể tin broker giả/MITM; mqtt thường vốn không mã hóa.
- **Bằng chứng/xác minh:** Nhánh thiếu CA gán false; không kết nối broker thật.
- **Giải pháp:** Fail closed với TLS, xác minh CA/hostname, tách rõ mqtt và mqtts, test cert lỗi trong môi trường staging.


### SR-09 — MQTT defaults anonymous/plaintext, topic dễ đoán

- **Project:** Gateway/App/backend integration. **Severity:** High nếu deployment giữ default; cấu hình thật chưa kiểm tra.
- **Vị trí:** doantotnghie/src/common.cpp, init_nvs() 25–39; doantotnghie/doantotnghiep/lib/models/mqtt_config.dart 15–24; doantotnghie/backend/index.js 30–36.
- **Vấn đề/nguyên nhân:** Defaults dùng broker công khai, port 1883, user/password rỗng, TLS false và topics dễ đoán; source không thể hiện ACL.
- **Ảnh hưởng:** Nếu broker không có ACL riêng và thiết bị giữ defaults, bên khác có thể đọc telemetry hoặc publish command.
- **Bằng chứng/xác minh:** So sánh defaults source; broker ACL chưa biết.
- **Giải pháp:** Broker riêng, TLS bắt buộc, credential theo thiết bị, ACL theo topic, startup validation cảnh báo anonymous/plaintext.

### SR-10 — Telemetry JSON có thể ghi ngoài buffer và sai JSON

- **Project:** Gateway. **Severity:** High khi cấu hình lớn/ký tự đặc biệt.
- **Vị trí:** doantotnghie/src/mqtt_server.cpp, build_publish_payload() 281–363; mqtt task dùng buffer 4096 tại 427–429.
- **Vấn đề/nguyên nhân:** append() có check nhưng buf[pos++] trực tiếp không check; chuỗi tên/text không JSON-escape.
- **Ảnh hưởng:** Cấu hình nhiều node có thể ghi vượt buffer; quote/control character làm payload invalid hoặc đổi cấu trúc, khiến telemetry mất hoặc Gateway crash.
- **Bằng chứng/xác minh:** Ghi trực tiếp tại 292, 308, 311, 324–328, 350, 360–361; config giới hạn nhiều slave/node nhưng có thể cấu hình lớn.
- **Giải pháp:** Serializer an toàn, sizing/overflow check, escape strings và test cấu hình biên.

### SR-11 — Web body static, không giới hạn và ghi config trực tiếp

- **Project:** Gateway. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/web_server.cpp, callback body của POST /api/linkage trong init_web_server() 1184–1197; callback POST /api/schedule 1236–1252.
- **Vấn đề/nguyên nhân:** static String dùng chung mỗi endpoint, không cap tổng body; nối heap string; ghi thẳng LittleFS mode w mà chưa parse/validate.
- **Ảnh hưởng:** Request đồng thời/lớn có thể trộn body hoặc làm cạn/phân mảnh heap; payload lỗi có thể thay config tốt và engine không tải được.
- **Bằng chứng/xác minh:** Static body, append không giới hạn, trả success sau write.
- **Giải pháp:** Context riêng theo request, body limit, schema validation, temp file + atomic replace, báo lỗi write/parse.

### SR-12 — RTDB history không có Firebase Auth token

- **Project:** Flutter. **Severity:** Medium, phụ thuộc Firebase rules.
- **Vị trí:** doantotnghie/doantotnghiep/lib/services/firebase_history_service.dart, dbUrl 12, fetchHistory() 16–29.
- **Vấn đề/nguyên nhân:** HTTP GET trực tiếp vào RTDB không gắn Firebase Auth.
- **Ảnh hưởng:** Rules mở có thể cho đọc rộng; rules đóng thì history không tải. URL project không phải credential.
- **Bằng chứng/xác minh:** http.get chỉ có URL query; chưa xem được rules.
- **Giải pháp:** Auth + rules theo user/device hoặc proxy backend xác thực; không mở read rộng chỉ để UI chạy.

### SR-13 — Topic telemetry backend không khớp mặc định Gateway/App

- **Project:** Gateway + backend. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/common.cpp, init_nvs() 25–33; doantotnghie/backend/index.js, mqttTopic 30–31 và message handler kiểm topic 180–181.
- **Vấn đề/nguyên nhân:** Gateway/App mặc định modbus/data; backend modbus/values và chỉ ghi DB khi topic match chính xác.
- **Ảnh hưởng:** App có live data nhưng RTDB history trống nếu MQTT_TOPIC không set theo Gateway.
- **Bằng chứng/xác minh:** Đối chiếu defaults và điều kiện equality; env deployment chưa xác minh.
- **Giải pháp:** Một contract config chung, startup check và integration test topic-to-history.

### SR-14 — report_interval UI không điều khiển publisher

- **Project:** Gateway. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/linkage_engine.cpp, linkage_load() 18–40; doantotnghie/data/index.html, lnkSave() 2987–2991; doantotnghie/src/mqtt_server.cpp publish loop 409–420; doantotnghie/src/common.cpp, get_report_interval()/save_report_interval() 97–103.
- **Vấn đề/nguyên nhân:** UI lưu report_interval trong linkage.json, loader ghi cfg.report_interval, còn publisher đọc get_report_interval() từ NVS. Không thấy đường nối hai biến.
- **Ảnh hưởng:** Người dùng đổi chu kỳ trên linkage page nhưng tần suất publish không thay đổi.
- **Bằng chứng/xác minh:** Search toàn bộ reference cho thấy hai source lưu/đọc riêng.
- **Giải pháp:** Chỉ dùng một nguồn cấu hình, hiển thị giá trị có hiệu lực và test sau save/reboot.

### SR-15 — Schedule có thể bỏ OFF hoặc OFF lúc 00:00 ngoài ý muốn

- **Project:** Gateway. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/schedule_engine.cpp, schedule_load() 10–71; schedule_run() 122–170.
- **Vấn đề/nguyên nhân:** off_time thiếu/empty gán 00:00 nhưng has_off=true; chỉ trigger đúng giờ/phút; day mask check trước nhánh OFF.
- **Ảnh hưởng:** Rule thiếu off_time có thể tắt lúc nửa đêm; thời điểm bị lỡ do stall/reboot không catch-up; lịch qua đêm có thể không OFF ngày sau khi mask chỉ bật ngày đầu.
- **Bằng chứng/xác minh:** Đọc parse và schedule_run; chưa chạy RTC thật.
- **Giải pháp:** offTime optional đúng nghĩa, tính interval qua ngày, catch-up policy rõ, dedup và kiểm tra queue result.

### SR-16 — Edit schedule làm mất action phụ

- **Project:** Flutter. **Severity:** Medium.
- **Vị trí:** doantotnghie/doantotnghiep/lib/screens/schedule_screen.dart, _showAddEditDialog() 354–656, edit branch 650–656.
- **Vấn đề/nguyên nhân:** Khi edit, code gán rule.actions = [newAction].
- **Ảnh hưởng:** Rule đa action mất tất cả action còn lại sau khi chỉnh.
- **Bằng chứng/xác minh:** Gán list một phần tử ngay trong edit branch.
- **Giải pháp:** Sửa action đã chọn, hỗ trợ add/edit/delete danh sách và test round-trip rule nhiều action.


### SR-17 — App config sync giữ thiết bị cũ hoặc xóa node tạm thời

- **Project:** Gateway + Flutter. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/mqtt_server.cpp, config publish loop 500–512; doantotnghie/doantotnghiep/lib/providers/app_provider.dart, _handleConfigSync() 854–857, 926–1068.
- **Vấn đề/nguyên nhân:** Gateway serialize node chỉ khi valid; App return sớm khi slaves rỗng nhưng với snapshot không rỗng thì dựng newDevices từ nodes có trong đó và thay _devices.
- **Ảnh hưởng:** Node offline tạm thời có thể biến mất; response rỗng giữ cache cũ.
- **Bằng chứng/xác minh:** if (!node.valid) continue; nhánh return khi slaves.empty; _devices = newDevices.
- **Giải pháp:** Tách config tĩnh khỏi live validity; snapshot version/complete flag; chỉ xóa khi snapshot complete xác nhận deletion.

### SR-18 — UI có thể che số đo dòng vượt ngưỡng

- **Project:** Flutter. **Severity:** Medium.
- **Vị trí:** doantotnghie/doantotnghiep/lib/screens/home_screen.dart, HomeScreen._buildSlave1CabinetCard() 233–278, logic displayCurrent/isOverCurrent 272–278.
- **Vấn đề/nguyên nhân:** Relay và buzzer off nhưng currentVal lớn hơn limit thì displayCurrent bị gán 0; isOverCurrent còn yêu cầu relay hoặc buzzer on.
- **Ảnh hưởng:** Người vận hành có thể không thấy số đo bất thường sau trip hoặc khi relay/buzzer state stale.
- **Bằng chứng/xác minh:** Điều kiện gán 0 và gating alarm trong source.
- **Giải pháp:** Luôn hiển thị raw measurement/quality; tách alarm logic khỏi presentation; test mọi tổ hợp relay/buzzer/current.

### SR-19 — Lệnh QoS 0 và reconnect foreground hạn chế

- **Project:** Flutter. **Severity:** Medium.
- **Vị trí:** doantotnghie/doantotnghiep/lib/services/mqtt_service.dart, MqttService.connect() 35–98 và writeNode() 246–265; doantotnghie/doantotnghiep/lib/providers/app_provider.dart, didChangeAppLifecycleState() 44–49; doantotnghie/doantotnghiep/lib/services/background_alert_service.dart reconnect 160, 233–237.
- **Vấn đề/nguyên nhân:** Lệnh/subscribe foreground dùng QoS 0; foreground reconnect chủ yếu khi resume, trong khi background có autoReconnect và timer riêng.
- **Ảnh hưởng:** Lệnh/feedback có thể mất khi mạng gián đoạn; app foreground có thể offline cho đến khi resume. Hai client có thể nhận alert trùng.
- **Bằng chứng/xác minh:** QoS enum và các nhánh reconnect; không chạy broker.
- **Giải pháp:** Command ID/ack/timeout, QoS policy phù hợp, dedup alert và kiểm tra chuyển foreground/background.

### SR-20 — Điều khiển nhiệt/ẩm Slave2/3 phụ thuộc Gateway

- **Project:** Slave2, Slave3, Gateway. **Severity:** Medium nếu cần fail-safe tại chỗ.
- **Vị trí:** Slave2/src/main.cpp, read_sensors() 709–760; slave3/src/main.cpp, read_sensors() 712–760; doantotnghie/src/linkage_engine.cpp, execute_actions() 162–182 và linkage_run() 184–219.
- **Vấn đề/nguyên nhân:** Local firmware xử lý alarm gas; ngưỡng nhiệt/ẩm hiện có nhưng hành động tương ứng theo source nằm trong linkage trung tâm Gateway.
- **Ảnh hưởng:** Khi Gateway/LoRa mất, điều khiển nhiệt/ẩm trung tâm không chạy; nếu là yêu cầu an toàn thì thiếu fallback.
- **Bằng chứng/xác minh:** Đối chiếu local sensor logic với linkage actions; yêu cầu nghiệp vụ chưa có.
- **Giải pháp:** Xác nhận hazard requirements; đặt fail-safe cần thiết ở slave hoặc định nghĩa rõ đây là chức năng supervisory, rồi kiểm thử mất Gateway.

### SR-21 — MQTT port form có thể ném FormatException

- **Project:** Flutter. **Severity:** Low.
- **Vị trí:** doantotnghie/doantotnghiep/lib/screens/mqtt_config_screen.dart validators 74–85, _save() 178–184.
- **Vấn đề/nguyên nhân:** Chỉ kiểm tra rỗng; int.parse trực tiếp, không kiểm port range.
- **Ảnh hưởng:** Ký tự không phải số làm thao tác save throw; số ngoài 1–65535 vẫn có thể lưu.
- **Bằng chứng/xác minh:** Validator và int.parse.
- **Giải pháp:** int.tryParse, kiểm tra 1–65535 và hiển thị lỗi field.

### SR-22 — Health endpoint luôn báo UP

- **Project:** Node backend. **Severity:** Low/Medium.
- **Vị trí:** doantotnghie/backend/index.js HTTP health server 237–245.
- **Vấn đề/nguyên nhân:** Luôn trả 200/UP, không kiểm tra MQTT hoặc Firebase.
- **Ảnh hưởng:** Hosting/monitoring có thể coi bridge khỏe dù ingestion đã dừng.
- **Bằng chứng/xác minh:** Handler trả object tĩnh; chưa chạy service.
- **Giải pháp:** Tách liveness/readiness; readiness kiểm broker và last successful DB write với timeout.

### SR-23 — DOM XSS tiềm ẩn qua config và SSID

- **Project:** Gateway SPA. **Severity:** Medium.
- **Vị trí:** doantotnghie/data/index.html, loadDashSlaves() 2171–2196; scanWiFi()/doWiFiScanPoll() 2251–2305; viewNodes() 2624–2668.
- **Vấn đề/nguyên nhân:** name/desc/SSID nối thẳng vào innerHTML. SSID do AP lân cận đặt; config do người có API access nhập.
- **Ảnh hưởng:** Markup độc hại chạy trong origin quản trị, có thể thao tác UI/đọc token localStorage.
- **Bằng chứng/xác minh:** Template literal chèn trường động, không escape.
- **Giải pháp:** textContent/createElement, escape theo ngữ cảnh nếu bắt buộc HTML, CSP nghiêm và bỏ token khỏi localStorage.

### SR-24 — DIP inputs phụ thuộc pull resistor ngoài

- **Project:** Slave1/2/3. **Severity:** Medium có điều kiện.
- **Vị trí:** pinMode(PIN_DIP_SW*, INPUT): Slave1/src/main.cpp setup() 1173–1204; Slave2/src/main.cpp setup() 964–994; slave3/src/main.cpp setup() 980–1010.
- **Vấn đề/nguyên nhân:** Không bật pull-up/down nội bộ; mức ổn định phụ thuộc mạch ngoài.
- **Ảnh hưởng:** Nếu board thiếu bias resistor, DIP ID có thể dao động, tạo địa chỉ trùng/mất Modbus.
- **Bằng chứng/xác minh:** GPIO config source; không có schematic/bench xác nhận điện trở ngoài.
- **Giải pháp:** Đối chiếu schematic, đo board, cấu hình bias rõ và debounce/sample ổn định.

### SR-25 — Không xử lý queue full cho action/alert

- **Project:** Gateway. **Severity:** Medium.
- **Vị trí:** doantotnghie/src/schedule_engine.cpp, sched_execute() 99–119, enqueue 111–113; doantotnghie/src/linkage_engine.cpp, enqueue_rule_alert() 130–159 và execute_actions() 162–182.
- **Vấn đề/nguyên nhân:** Một số xQueueSend không kiểm tra pdPASS/retry; log có thể báo write dù command không enqueue.
- **Ảnh hưởng:** Burst action/queue nghẽn có thể làm mất lịch/alert âm thầm.
- **Bằng chứng/xác minh:** Giá trị trả về của enqueue bị bỏ qua.
- **Giải pháp:** Kiểm kết quả, drop counter/feedback, sizing có căn cứ, saturation test.

### SR-26 — UI/firmware lặp lại làm tăng nguy cơ lệch

- **Project:** Gateway SPA, Flutter, ba slave. **Severity:** Medium về bảo trì.
- **Vị trí:** doantotnghie/data/index.html, SPA loadDashSlaves()/scanWiFi()/viewNodes() 2171–2668; doantotnghie/doantotnghiep/lib/screens/home_screen.dart, HomeScreen.build() 15, _buildSlave1CabinetCard() 233, _buildSlave2WorkshopCard() 875, _buildSlave3WarehouseCard() 1424; Slave1/src/main.cpp PAGE_INDEX 16 và init_web_server() 1130; Slave2/src/main.cpp PAGE_INDEX 16 và init_web_server() 927; slave3/src/main.cpp PAGE_INDEX 16 và init_web_server() 943.
- **Vấn đề/nguyên nhân:** Mapping UI hard-code theo slave; mỗi firmware nhúng page/CSS/JS và handler tương tự trong main.cpp.
- **Ảnh hưởng:** Bản vá auth/protocol/validation phải lặp, dễ sai khác giữa các board.
- **Bằng chứng/xác minh:** Cấu trúc file và nội dung trùng lặp được đọc.
- **Giải pháp:** Tách asset/protocol module chung, chia Flutter feature widgets, giữ khác biệt board trong profile; chưa cần rewrite.

### SR-27 — Regression tests vắng và build firmware chưa xác minh

- **Project:** Toàn hệ thống. **Severity:** Medium.
- **Vị trí:** doantotnghie/doantotnghiep/test/ (0 test file; không có function để trỏ); doantotnghie/backend/package.json, scripts 6–8; các project PlatformIO qua các platformio.ini đã liệt kê ở Phụ lục A.
- **Vấn đề/nguyên nhân:** Không thấy automated tests; build firmware dừng trước compile do global lock; Flutter runner không trả output rồi được ngắt.
- **Ảnh hưởng:** Lỗi protocol/schedule/UI có thể lọt; chưa có bằng chứng build release tái lập.
- **Bằng chứng/xác minh:** Inventory thư mục test, npm scripts và log ở mục 8.
- **Giải pháp:** Unit tests parser/formula/schedule và JSON round-trip; CI build từng PlatformIO env và Flutter analyze/test; lưu log/version.


## 10. Bảng chấm điểm hệ thống

Thang 100, điểm dựa trên các bằng chứng source ở trên; không phải benchmark hay chứng nhận an toàn.

| Hạng mục | Điểm | Căn cứ |
|---|---:|---|
| Kiến trúc | 65 | Ranh giới Gateway/slave/app/backend rõ; trừ vì contract phân tán, fixed arrays và phụ thuộc Gateway trung tâm |
| Chất lượng code | 50 | Có module boundaries; trừ vì queue ownership, weak validation, file monolith và unchecked enqueue |
| Hoàn thiện chức năng | 60 | Có dashboard/control/history/schedule/linkage; còn lệch config/topic, action loss và sync không đầy đủ |
| Ổn định | 35 | Có timeout/offline/reconnect ở vài lớp; có queue Critical, parser, missed schedule, QoS0; runtime/build chưa xác minh |
| Bảo mật | 25 | Có auth Gateway cơ bản; credential cố định, HTTP, slave API không auth, MQTT defaults plaintext, TLS verify off |
| Hiệu năng | 55 | Workload nhỏ có thể phù hợp; RTU delay cố định, JSON thủ công, chưa có CPU/RAM/latency benchmark |
| UI/UX | 65 | Nhiều màn chức năng và trạng thái; lịch mất action, dòng điện có thể bị che, validation chưa tốt |
| Khả năng mở rộng | 40 | Có config JSON và MQTT; fixed-capacity, hard-coded mapping, serial polling/topic contracts giới hạn |
| Khả năng bảo trì | 45 | Gateway có module; SPA, home screen, slave main.cpp lớn/lặp; automated tests vắng |
| Sẵn sàng triển khai | 25 | Chưa xác nhận build firmware, hardware/cloud rules chưa kiểm tra, còn Critical/High |
| **Trung bình** | **46,5 ≈ 47/100** | Trung bình số học 10 tiêu chí; confidence trung bình/thấp do thiếu runtime/hardware/deployment evidence |

Không chấm chính xác độ đo sensor, SLA, throughput hoặc safety integrity vì chưa có dữ liệu đo và tiêu chuẩn yêu cầu.

## 11. Lộ trình cải tiến

### P0 — Trước mọi vận hành điều khiển thật

1. Sửa queue raw write (SR-01), thêm test boundary/queue full.
2. Sửa kiểm tra Modbus frame Gateway/slave (SR-02, SR-03).
3. Loại credential mặc định, bảo vệ slave APIs, không gửi/trả/lưu/log secret không cần thiết (SR-05–SR-07).
4. TLS fail-closed, broker riêng, xác thực và ACL theo device/topic (SR-08, SR-09).
5. Xác minh scale/form và ngưỡng vật lý trên bench an toàn; tối ưu compile expression chỉ sau khi có benchmark.
6. Kiểm tra hardware fail-safe, DIP bias, relay rating và wiring trước nối tải thật.

**Phụ thuộc:** Sửa memory/protocol trước integration test; xử lý bảo mật và ngưỡng trước khi nối relay thật. Không dùng production broker/data trong test.

### P1 — Tính đúng đắn điều khiển và dữ liệu

1. Dùng serializer an toàn và giới hạn/validate API body (SR-10, SR-11).
2. Đồng bộ topic Gateway/App/backend và validate lúc khởi động (SR-13).
3. Hợp nhất nguồn report_interval (SR-14).
4. Sửa time window/day mask/off_time và xử lý enqueue lỗi (SR-15, SR-25).
5. Bảo toàn schedule actions khi edit (SR-16).
6. Tách config snapshot khỏi online/valid state (SR-17).
7. Bổ sung ack/command ID/timeout phù hợp và dedup alerts (SR-19).
8. Chốt Firebase Auth/rules cho history (SR-12).
9. Sửa hiển thị dòng và validation port (SR-18, SR-21).

**Phụ thuộc:** Cần schema fixtures trước khi đồng bộ App/Gateway/backend; cần test parser/formula trước khi bench link thiết bị.

### P2 — Quan sát, hiệu năng, vận hành

1. Health/readiness phản ánh MQTT và persistence (SR-22).
2. Đo polling latency, queue high-water, free heap, Wi-Fi/LoRa loss; tối ưu sau khi có baseline.
3. Hiệu chuẩn sensor, kiểm hysteresis/debounce và sensor failure.
4. Soak test disconnect/reboot trên bench không nối tải thật.
5. Kiểm UI trên màn hình thật, bổ sung loading/error/empty states.

### P3 — Tái cấu trúc có kiểm soát

1. Tách parser/serializer Modbus và contract types dùng chung hoặc sinh từ schema.
2. Tách web assets khỏi slave main.cpp; chia Gateway SPA thành module.
3. Chia Flutter home screen thành feature widgets và giảm hard-coded mappings.
4. Thêm static analysis C++ và CI build/test riêng từng project.

**Không cần thiết hiện tại:** rewrite toàn hệ thống hoặc tối ưu hiệu năng khi chưa có số đo. Giữ kiến trúc tổng thể nếu các contract, bảo mật và test được củng cố.

## 12. Kết luận tổng thể

- **Đã ổn định chưa?** Chưa thể xác nhận. Source có lỗi queue Critical và rủi ro parser/schedule; reconnect/offline handling chỉ mới có một phần, chưa có runtime test.
- **Đủ triển khai thực tế chưa?** Chưa. Phải xử lý command integrity, giao thức, quản trị credentials/TLS và kiểm chứng build/hardware.
- **Điểm mạnh:** Kiến trúc đã có đủ lớp thiết bị, Gateway, App và cloud; Gateway kiểm tra quyền ghi và có timeout/offline/reload logic cơ bản.
- **Điểm yếu lớn:** Độ tin cậy đường điều khiển và bảo mật management; contract config/topic rải rác; tests/build chưa tái lập được trong phiên review.
- **Cần tái cấu trúc?** Có, theo module sau khi xử lý Critical/High; chưa có căn cứ rewrite.
- **Nên bắt đầu:** Queue raw write, Modbus frame validation, auth/secrets/TLS; sau đó thêm test contract rồi sửa schedule/config sync/topic mismatch.

## 13. Phạm vi hoàn thành và chưa kiểm chứng

- **Đọc source/config:** 69/69 file, 19.974/19.974 dòng (100% scope); Đối chiếu inventory và danh sách file tại Phụ lục A.
- **Project roots:** 4; **deployable components:** 6; thêm 2 hook scripts.
- **Static checks:** backend JS syntax pass; embedded JS parse pass; Dart analyzer có 0 errors nhưng process kết thúc do telemetry permission, với 3 warnings và 75 info/hints.
- **Firmware build:** 0/4 project được xác nhận compile thành công. Gateway dừng trước compile tại global package lock; ba slave chưa build riêng vì cùng giới hạn môi trường.
- **Automated test:** không có backend test script/Flutter test file trong scope; Flutter test runner không trả output và bị ngắt. Không có unit/integration/soak result.
- **Runtime/hardware/cloud:** chưa kiểm tra broker, Firebase rules, browser thật, calibration, wiring, relay load, LoRa link, flash/OTA hoặc deployment secrets.
- **Files excluded:** 11.733 file ngoài scope, chủ yếu dependency bên thứ ba, cache/build/generated, VCS/IDE, binary/assets, tài liệu và config máy cục bộ; không tính là source runtime cần review.
- **Files changed:** chỉ SYSTEM_REVIEW.md; không sửa source/config, xóa file, cài đặt/chỉnh quyền, hoặc kết nối service/thiết bị.
- **Coverage đọc source:** 100% scope được xác định. **Coverage xác minh vận hành:** chưa đầy đủ; giới hạn được ghi cụ thể ở mục 8 và 13.



## Phụ lục A — Danh sách file source/config đã đọc

Danh sách lấy từ inventory đã hoàn tất; mỗi file dưới đây đã được đọc toàn bộ.

### Flutter Android
- doantotnghie/doantotnghiep/analysis_options.yaml — 28 dòng
- doantotnghie/doantotnghiep/devtools_options.yaml — 3 dòng
- doantotnghie/doantotnghiep/pubspec.yaml — 116 dòng
- doantotnghie/doantotnghiep/android/build.gradle.kts — 21 dòng
- doantotnghie/doantotnghiep/android/gradle.properties — 3 dòng
- doantotnghie/doantotnghiep/android/settings.gradle.kts — 26 dòng
- doantotnghie/doantotnghiep/android/app/build.gradle.kts — 47 dòng
- doantotnghie/doantotnghiep/android/app/src/main/AndroidManifest.xml — 72 dòng
- doantotnghie/doantotnghiep/lib/main.dart — 106 dòng
- doantotnghie/doantotnghiep/lib/models/mqtt_config.dart — 56 dòng
- doantotnghie/doantotnghiep/lib/models/node_config.dart — 91 dòng
- doantotnghie/doantotnghiep/lib/models/schedule_model.dart — 66 dòng
- doantotnghie/doantotnghiep/lib/providers/app_provider.dart — 1117 dòng
- doantotnghie/doantotnghiep/lib/screens/alert_screen.dart — 294 dòng
- doantotnghie/doantotnghiep/lib/screens/device_list_screen.dart — 565 dòng
- doantotnghie/doantotnghiep/lib/screens/history_screen.dart — 466 dòng
- doantotnghie/doantotnghiep/lib/screens/home_screen.dart — 2590 dòng
- doantotnghie/doantotnghiep/lib/screens/mqtt_config_screen.dart — 214 dòng
- doantotnghie/doantotnghiep/lib/screens/schedule_screen.dart — 713 dòng
- doantotnghie/doantotnghiep/lib/services/background_alert_service.dart — 281 dòng
- doantotnghie/doantotnghiep/lib/services/firebase_history_service.dart — 75 dòng
- doantotnghie/doantotnghiep/lib/services/mqtt_service.dart — 295 dòng
- doantotnghie/doantotnghiep/lib/services/notification_service.dart — 64 dòng
- doantotnghie/doantotnghiep/lib/services/storage_service.dart — 76 dòng
- doantotnghie/doantotnghiep/lib/utils/alert_formatter.dart — 283 dòng

### Gateway
- doantotnghie/platformio.ini — 32 dòng
- doantotnghie/data/index.html — 3376 dòng
- doantotnghie/data/linkage.json — 302 dòng
- doantotnghie/data/schedule.json — 34 dòng
- doantotnghie/data/slave_1.json — 11 dòng
- doantotnghie/data/slave_2.json — 9 dòng
- doantotnghie/data/slave_3.json — 10 dòng
- doantotnghie/data/slaves.json — 53 dòng
- doantotnghie/src/common.cpp — 146 dòng
- doantotnghie/src/common.h — 49 dòng
- doantotnghie/src/config_loader.cpp — 205 dòng
- doantotnghie/src/config_loader.h — 6 dòng
- doantotnghie/src/config_types.h — 106 dòng
- doantotnghie/src/display_manager.cpp — 222 dòng
- doantotnghie/src/display_manager.h — 4 dòng
- doantotnghie/src/formula_engine.cpp — 46 dòng
- doantotnghie/src/formula_engine.h — 8 dòng
- doantotnghie/src/linkage_engine.cpp — 434 dòng
- doantotnghie/src/linkage_engine.h — 14 dòng
- doantotnghie/src/linkage_types.h — 36 dòng
- doantotnghie/src/main.cpp — 162 dòng
- doantotnghie/src/modbus_config.cpp — 596 dòng
- doantotnghie/src/modbus_config.h — 38 dòng
- doantotnghie/src/mqtt_server.cpp — 622 dòng
- doantotnghie/src/mqtt_server.h — 22 dòng
- doantotnghie/src/rtc_manager.cpp — 333 dòng
- doantotnghie/src/rtc_manager.h — 13 dòng
- doantotnghie/src/schedule_engine.cpp — 191 dòng
- doantotnghie/src/schedule_engine.h — 10 dòng
- doantotnghie/src/schedule_types.h — 33 dòng
- doantotnghie/src/web_server.cpp — 1257 dòng
- doantotnghie/src/web_server.h — 5 dòng
- doantotnghie/src/wifi_manager.cpp — 53 dòng
- doantotnghie/src/wifi_manager.h — 9 dòng

### Node backend
- doantotnghie/backend/index.js — 245 dòng
- doantotnghie/backend/package.json — 14 dòng

### Slave1
- Slave1/platformio.ini — 26 dòng
- Slave1/src/main.cpp — 1300 dòng

### Slave2
- Slave2/platformio.ini — 26 dòng
- Slave2/src/main.cpp — 1082 dòng

### Slave3
- slave3/platformio.ini — 22 dòng
- slave3/src/main.cpp — 1100 dòng

### Workspace hooks
- doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.ps1 — 17 dòng
- doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.sh — 27 dòng

## Phụ lục B — Nhóm file ngoài phạm vi

| Lý do loại trừ | Số file |
|---|---:|
| Mã nguồn platform/plugin sinh tự động | 7 |
| File build CMake/NDK sinh tự động | 387 |
| Dependencies npm bên thứ ba | 6192 |
| Metadata IDE và cấu hình debug IntelliSense/PlatformIO | 13 |
| Build/cache PlatformIO và thư viện tải về | 3170 |
| Đường dẫn Android SDK sinh theo máy | 1 |
| Metadata quản lý phiên bản | 62 |
| Cache/build output Gradle | 17 |
| Output phân tích tạo từ yêu cầu trước | 6 |
| Cấu hình Firebase client sinh tự động | 1 |
| Asset/artifact nhị phân | 11 |
| Build output đã biên dịch hoặc sinh tự động | 1656 |
| Manifest Flutter web sinh tự động | 1 |
| File platform Flutter sinh tự động | 1 |
| Cấu hình Gradle wrapper sinh tự động | 1 |
| Metadata IDE | 10 |
| Tài liệu hoặc asset không phải code | 39 |
| Lockfile/wrapper artifact sinh tự động | 4 |
| Tool cache Dart/Flutter | 52 |
| Platform scaffold hoặc test/asset mẫu Flutter sinh tự động | 102 |

Đối chiếu danh sách tại Phụ lục A: **69/69 file**, **19.974/19.974 dòng**. Tổng file ngoài scope: **11.733**.


## Tiến độ review — hoàn tất

- Đối chiếu cuối xác nhận đủ 69/69 file và 19.974/19.974 dòng trong scope; Phụ lục A có 69 đường dẫn. Tổng 11.733 file ngoài phạm vi, tổng số lý do loại trừ ở Phụ lục B khớp 11.733.
- Báo cáo có 27 issue record, hai sơ đồ Mermaid, điểm số và lộ trình ưu tiên. Tất cả đánh giá runtime/hardware chưa thực hiện được đều được ghi là chưa kiểm chứng.
- Tài liệu review duy nhất được tạo/cập nhật trong lượt này là SYSTEM_REVIEW.md; không sửa mã nguồn hoặc cấu hình sản phẩm.






- Rà soát công thức cuối cùng đối chiếu riêng form và in_form trong cả config JSON lẫn code; đã ghi rõ biểu thức ghi dùng trường in_form và thay nhận định sai về inverse bằng ghi nhận overhead compile expression lặp lại.
