# File-by-file analysis

Analysis notes are recorded only after complete file review.

## Nhóm 1 — cấu hình Gateway, dịch vụ backend và vòng đời firmware

### `doantotnghie/platformio.ini` (32 dòng)
ESP32 DevKit/Arduino, LittleFS với phân vùng `default.csv`, serial 115200. Bật ArduinoJson double precision và mức log core 1. Thư viện trực tiếp: ArduinoJson, eModbus, tinyexpr, ESPAsyncWebServer/AsyncTCP, PubSubClient, EByte LoRa E32, Adafruit GFX/ST7735/RTC. Đây là cấu hình build cho Gateway, không phải thư viện vendored.

### `doantotnghie/backend/package.json` (14 dòng)
Backend Node tên `mqtt-firebase-bridge`, entry `index.js`, lệnh `npm start`. Phụ thuộc runtime `dotenv`, `firebase-admin`, `mqtt`; không có test/build script.

### `doantotnghie/backend/index.js` (245 dòng)
Tiến trình bridge đọc credential Firebase Admin từ environment; thoát ngay nếu thiếu project ID/email/private key. Kết nối MQTT tới broker/topic cấu hình qua env (mặc định HiveMQ và `modbus/values`), subscribe topic telemetry gốc, wildcard con và `modbus/alert`. CA `ca.crt` bật xác thực TLS; khi không có CA, `rejectUnauthorized=false`, vì vậy MQTT/TLS không xác thực chứng chỉ trong nhánh dự phòng. Payload cảnh báo được phân loại theo tên alarm, gắn nhãn tiếng Việt, chuyển thành FCM notification/data rồi gửi tới topic FCM `alerts`. Chỉ payload ở đúng topic telemetry gốc được ghi Realtime Database dưới `telemetry/<slave>/<Date.now()>`; mỗi node slave nhận Firebase server timestamp và `receivedAt`; tiến trình dọn bản ghi cũ, giữ 50 key mới nhất. Có health endpoint HTTP trả JSON `UP` ở PORT hoặc 8080. Lỗi parse/lưu được bắt ở handler; lỗi gửi FCM được bắt riêng. Đầu vào là JSON MQTT và env; đầu ra là FCM, Firebase RTDB và health HTTP. Phụ thuộc dữ liệu với topic/JSON do Gateway phát và topic alert do firmware phát.

### `doantotnghie/src/main.cpp` (162 dòng)
`setup()` khởi động NVS, RTC, màn hình, Wi‑Fi STA+AP, LittleFS; cấp phát `AppConfig`, nạp cấu hình Modbus, linkage và schedule từ lưu trữ; sau đó mở web server, MQTT task và Modbus task, rồi đồng bộ ngưỡng linkage xuống slave. `loop()` chạy RTC backup, reload linkage/schedule theo cờ, xử lý cập nhật ngưỡng đang chờ, linkage automation và schedule. Serial CLI hỗ trợ `write:<node>,<value>`, `reload`, `status`, và đọc/đặt lại/đặt giờ RTC. Khi init NVS, mount FS, cấp phát cấu hình hoặc Modbus thất bại, setup return sớm. Các thành phần được điều phối qua `common`, managers/engines và global config/flags.

### Nhóm dữ liệu vận hành Gateway — 6 JSON (419 dòng)

- `doantotnghie/data/slaves.json` mô tả ba slave Modbus RTU trên Serial2, ID 1–3, 9600 8N1, timeout 2 giây, poll delay 20 ms, max block 60 và thời gian chờ trước khi poll 500 ms.
- `slave_1.json`, `slave_2.json`, `slave_3.json` ánh xạ coil/holding register cho relay, buzzer, cảm biến dòng/nhiệt/ẩm/khí và các ngưỡng. Địa chỉ `addr1`/`addr2`, kiểu đọc (`type`), số thập phân, quyền ghi (`rw`) và công thức quy đổi (`form`, `in_form`) định hình cách gateway đọc/ghi và trình bày node. Tên node gắn chặt với linkage, lịch, app và payload telemetry.
- `linkage.json` đặt chu kỳ báo cáo 2 giây và 13 luật bật sẵn cho 3 phòng: điều khiển relay/buzzer theo độ ẩm, nhiệt, khí và dòng; một số luật phát alert lên `modbus/alert`. Luật an toàn tắt còi khi giá trị khí xuống ngưỡng hồi tiếp, cùng với bật/tắt tải theo ngưỡng khác. Các điều kiện dùng tên node như `Humidity2`, `Gas_1`, `Current`; action nhắm slave ID và node đích. `alert_payload` là JSON nhúng dưới dạng chuỗi.
- `schedule.json` có hai lịch bật: hút ẩm kho 3 từ 21:00 đến 05:00 mỗi ngày, và thông gió xưởng 2 từ 07:30 đến 17:30 thứ 2–7; action bật coil tương ứng. Khung lịch qua nửa đêm cần được xử lý đúng bởi engine.

Các JSON này là dữ liệu mặc định/được chép vào LittleFS, đồng thời cùng schema node được cấu hình trên firmware slave; sai lệch tên node, ID hoặc register có thể làm linkage, lịch và điều khiển app nhắm nhầm/không tìm thấy điểm dữ liệu.

### Nhóm cấu hình chung và nạp cấu hình Modbus (5 file, 512 dòng)

- `common.h/.cpp` là wrapper NVS Preferences cho Wi‑Fi/AP, MQTT, report interval, configured flag và CA certificate. Khởi tạo namespace `config`, nạp giá trị mặc định (AP SSID `Modbus_Gateway`, mặc định broker HiveMQ:1883, topic `modbus/data`/`modbus/write`, report 2000 ms); report interval được kẹp 500–60000 ms. Chứng chỉ lưu trong namespace riêng `mqtt_certs`. `load_config_param()` hiện chỉ ghi log.
- `config_types.h` định nghĩa giới hạn cố định 1 port, 4 slave/port, 15 node/slave, 8 block/slave, 8 node/block; cấu trúc node/block/slave/port/AppConfig và kiểu dữ liệu Modbus (bit, số nguyên, float/long với bốn byte-order, text).
- `config_loader.cpp` đọc `/slaves.json` và `/slave_<id>.json` từ LittleFS bằng ArduinoJson; map trường địa chỉ/protocol và metadata vào cấu trúc, đặt giá trị ban đầu, tự tăng kích thước register cho float/long nếu size=1. Sau đó sắp node theo function code/địa chỉ và gộp register thành block liền/kề hoặc cách nhau không quá `max_block`, bị giới hạn bởi số block và node/block. `config_load()` xóa cấu trúc trước khi parse; `config_print()` log cấu hình.

Điểm cần kiểm tra khi đối chiếu các mô-đun: `parse_slaves()` lưu một protocol chung trên port rồi ghi đè theo từng entry; cấu hình hiện tại đều RTU nên chạy đồng nhất, nhưng trộn TCP/RTU trong cùng file không được mô hình hóa đúng. `config_print()` vẫn ghi `MB_TCP` và IP/port ở header kể cả khi file khai báo RTU. Những giới hạn mảng cố định khiến cấu hình vượt capacity bị cắt/bỏ qua.

### Nhóm biểu thức, lịch, Wi‑Fi và giao diện RTC

- `formula_engine.h/.cpp`: bọc tinyexpr với biến `x`; áp công thức xuôi hoặc biên dịch/eval/release biểu thức. Công thức rỗng trả raw; lỗi compile trả NaN hoặc nullptr. Hàm inverse hiện gọi lại cùng `formula_apply`, không tự suy ra phép nghịch đảo. `te_x` là biến toàn cục dùng chung nên các lần evaluate đồng thời/handle cùng lúc có nguy cơ tranh chấp.
- `schedule_types.h` khai báo tối đa 8 schedule, 4 action/rule, ngày bitmask T2–CN, thời điểm ON/OFF và cờ chống chạy lặp trong ngày. `schedule_engine.h/.cpp` nạp `/schedule.json` dưới mutex, chuyển ngày thành bitmask, parse HH:MM/action, tìm node writable theo slave ID và đẩy `WriteCmd` vào Modbus queue. Vòng kiểm tra chạy mỗi giây, lấy giờ DS3231, chỉ phát lệnh đúng phút; OFF ép mọi action về 0. Giới hạn có bằng chứng: thiếu `off_time` vẫn thành 00:00 vì `has_off` luôn true; bỏ lỡ phút chính xác (boot giữa lịch hoặc loop bị nghẽn) thì không bù; trạng thái ngày dựa `day()` nên đổi tháng cùng ngày có thể giữ cờ cũ. Giá trị trả từ `xQueueSend` không được kiểm tra.
- `wifi_manager.h/.cpp` bật đồng thời AP+STA, tắt Wi‑Fi sleep; kết nối STA tối đa 20 giây nếu đã lưu SSID, sau đó luôn phát AP với IP cấu hình hoặc mặc định. API cung cấp trạng thái/IP/SSID/RSSI/disconnect. Log AP hiện in cả mật khẩu.
- `rtc_manager.h` là hợp đồng API DS3231: init, đọc giờ dạng DateTime/chuỗi, set DateTime/epoch và loop sao lưu mốc an toàn NVS; phần thực thi được đọc ở nhóm RTC kế tiếp.

### `doantotnghie/src/rtc_manager.cpp` (333 dòng)
Quản lý DS3231 trên I²C GPIO 21/22 ở 100 kHz, khôi phục bus bằng 9 xung SCL, kiểm tra địa chỉ 0x68 và EEPROM phụ 0x57, tạo mutex, đọc thanh ghi chẩn đoán/cờ OSF và kiểm tra mốc năm 2024–2099. Thứ tự khôi phục giờ: DS3231 hợp lệ → Unix epoch trong NVS namespace `rtctime` → compile time; đồng bộ POSIX timer của ESP32 và lưu NVS. Đọc giờ ưu tiên chip, fallback system timer UTC được chuyển thành DateTime rồi fallback cuối bằng mốc `millis()`. Ghi giờ cập nhật DS3231 nếu có, xác thực sai số tối đa 2 giây, đồng bộ timer/NVS; `rtc_set_epoch()` cộng 7 giờ vào UTC đầu vào để hiển thị theo giờ Việt Nam. `rtc_loop()` backup mỗi 10 phút khi mốc hợp lệ. Hạn chế: `rtc_set_datetime()` trả true kể cả khi chỉ ghi NVS; buffer `s_last_dt/s_last_ms` dùng chung không có mutex ở nhánh fallback; nếu `rtc_init()` không tìm thấy chip thì vẫn trả true sau khi nạp giờ dự phòng.

### Nhóm TFT và kiểu dữ liệu linkage (4 file, 276 dòng)
`display_manager.cpp` khởi tạo ST7735 128×160 bằng software SPI (GPIO 5/33/12/23/18), vẽ header/time/date, Wi‑Fi và IP, MQTT, trạng thái tối đa 4 slave. Task ưu tiên thấp trên core 0 cập nhật giờ mỗi giây, trạng thái mỗi 2 giây; khi đọc slave dùng `g_cfg_mutex`. Phần hiển thị phụ thuộc RTC, Wi‑Fi, MQTT và cờ kết nối Modbus. Cache ngày chỉ so sánh số ngày (không so tháng/năm), nên ngày hiển thị có thể không redraw khi qua tháng/năm mà số ngày trùng.

`linkage_types.h` giới hạn 20 rule/4 action, khai báo điều kiện node/toán tử/ngưỡng, lịch định kỳ tùy chọn, trạng thái cạnh điều kiện, lệnh ghi và cấu hình alert/report interval. `linkage_engine.h` công bố nạp/chạy luật, đồng bộ ngưỡng xuống slave, hàng đợi cập nhật và cờ reload.

### `doantotnghie/src/linkage_engine.cpp` (434 dòng)
Nạp `linkage.json` (report interval, tối đa 20 rule/4 action), đọc node điều kiện hợp lệ dưới `g_cfg_mutex`, so sánh sáu toán tử. Rule thường chạy action + alert khi condition chuyển false→true; rule periodic có thể gửi alert lặp theo interval nhưng chỉ ghi action ở cạnh tăng. Action dò slave theo ID và node theo tên, chỉ ghi node writable qua `modbusWriteQueue`. Alert payload JSON được bổ sung alarm (mặc định tên rule), slave, node, value, threshold rồi đẩy `mqttAlertQueue`. Đồng bộ ngưỡng ánh xạ cứng các tên cảm biến sang `Current_Limit`, `Gas_Limit`, `Temp_Limit`, `Hum_Limit`; nếu slave offline đánh dấu sync-pending, nếu online chỉ queue khi khác hiện giá trị. Khi app ghi register ngưỡng, queue nội bộ cập nhật mọi rule enabled cùng sensor và toán tử `>`/`>=`, rồi read-modify-write lại `linkage.json`.

Liên kết cấu hình tương ứng với các file JSON đã đọc: node điều kiện và action phải trùng tên; slave sync dùng Modbus `slave_id`, trong khi action thường dùng `slave.id`, hai ID chỉ đồng nhất ở cấu hình hiện tại. Queue alert/write đều có thể đầy và một số nhánh bỏ qua kết quả gửi; cập nhật ngưỡng theo sensor/toán tử cập nhật tất cả rule khớp nên nhiều rule cùng sensor có thể bị gộp ngưỡng. `report_interval` được parse tại đây nhưng cần xem mô-đun MQTT để xác định nơi dùng.

### Nhóm RTU/Modbus lõi — `modbus_config.h/.cpp` (634 dòng)
`modbus_config.h` quy định Serial2 RX=GPIO26/TX=GPIO27, timeout mặc định 5 giây, mã FC05/0F/06/10, `WriteCmd` và globals config/queue/trạng thái.

`modbus_config.cpp` tự tạo CRC16 Modbus, dựng frame RTU FC1–4, chờ LoRa 500 ms, chờ byte đầu theo timeout rồi gom phản hồi tới 200 ms im lặng; kiểm tra CRC và exception. Chuyển đổi bốn byte-order float/int32, decode bit/signed/unsigned/float/long/text, áp `form`, cập nhật `valid` và deadband publish. Ghi node map `in_form`, phân loại coil/register/float/long, tạo FC05/06/10 và xác nhận theo response. MQTT `WriteModbus` tìm node theo tên (có thể lọc theo slave), từ chối node read-only, đưa vào write queue và trả feedback. Worker ưu tiên xử lý lệnh giữa các block polling, cập nhật RAM, publish trigger và queue cập nhật linkage nếu ghi ngưỡng. Poll task trên core 1 quản lý reload, Wi‑Fi scan, từng port/slave/block, count lỗi/đọc, đánh dấu offline sau 3 lỗi liên tiếp, invalid các node khi offline và phát trigger khi online. Khởi tạo tạo config mutex/write/raw/feedback queue, bật Serial2 và task.

Rủi ro/điểm cần xác minh: raw queue được tạo với item size 512 nhưng `xQueueSend(modbusRawQueue, &js, 0)` truyền địa chỉ biến con trỏ `js`, còn consumer nhận `char*`; FreeRTOS sẽ cố đọc 512 byte từ vùng chứa con trỏ trên stack thay vì queue đúng một pointer (hành vi không an toàn). Response CRC hợp lệ chưa được kiểm tra đủ slave/function/byte-count/register length trước khi parser dùng offset; response sai cấu trúc có thể đọc quá phần payload. Poll có delay cố định 500 ms trước mỗi response và 200 ms quiet window. `process_pending_writes()` giả định mutex đã khởi tạo; hàng đợi và feedback nhiều chỗ bỏ qua lỗi enqueue. Việc offline chỉ tăng khi block lỗi; một block thành công reset bộ đếm lỗi của cả slave.

### Nhóm MQTT Gateway — `mqtt_server.h/.cpp` (644 dòng)
MQTT chạy task core 0 dùng PubSubClient, `WiFiClient` hoặc `WiFiClientSecure`, cert CA từ NVS ở port 8883. Reconnect 10 giây, subscribe base command topic cùng `/schedule`, `/config`; publish telemetry theo report interval hoặc trigger; đọc lịch từ LittleFS và cấu hình slave/node từ runtime; gửi feedback và alert từ queue. Callback ghi schedule/config mới vào LittleFS, đặt reload/publish flags; lệnh còn lại chuyển sang Modbus raw write. Khi ghi slave config, code chuẩn hóa trường slave và ghi node files; khi publish config chỉ xuất node đang valid và một tập trường rút gọn.

Telemetry JSON dùng tên slave làm key, có `status`, các node valid, text/long/số làm giá trị; `last_pub_value` áp dụng deadband. Alert JSON được publish đúng topic trong queue linkage. Queue feedback nhận kết quả ghi từ Modbus. MQTT sẽ disconnect khi STA mất kết nối hoặc dừng trong lúc scan Wi‑Fi.

Đối chiếu mặc định phát hiện lệch topic: Gateway mặc định publish `modbus/data` (`common.cpp`), bridge backend mặc định subscribe `modbus/values` (`backend/index.js`); cần cấu hình để khớp mới chuyển telemetry được. `build_publish_payload()` tự ghép JSON, không escape slave/node/text và chỉ kiểm tra biên trong helper `append`, còn ký tự thêm trực tiếp vào buffer không có kiểm tra riêng. Nhánh callback phụ thuộc queue Modbus đã sẵn sàng. Config publish chỉ gửi node `valid`, nên danh sách node lúc slave chưa đọc thành công có thể rỗng; config nhận vào cũng ghi schema rút gọn, cần đối chiếu với app để bảo toàn địa chỉ và công thức.

### Nhóm web server Gateway — `web_server.h/.cpp` (1.262 dòng)
Phục vụ `index.html.gz` nếu có, nếu không thì `index.html` từ LittleFS. Handler dùng HTTP Basic Auth (`WEB_USERNAME/WEB_PASSWORD`) cho hầu hết API: dashboard, scan Wi‑Fi, get/save STA/AP, reboot, time set, report interval, MQTT config, chứng chỉ CA, CRUD slave/node, giá trị slave, reload/debug, linkage và schedule. GET `/api/time` chỉ trả giờ. API ghi schedule đặt reload và MQTT republish; linkage đặt cờ reload. File này nối trực tiếp frontend LittleFS với NVS/RTC/Modbus/Linkage/Schedule/MQTT. `is_mqtt_connected()` trong header là declaration trùng giao diện MQTT module.

Các body callback schedule/linkage dùng `static String` dùng chung và nối body theo chunk mà không giới hạn kích thước; nhiều request đồng thời có thể dùng chung state/chiếm heap. Ghi linkage không cùng cơ chế khóa như ghi schedule. Hầu hết route tự gọi Basic Auth, do đó cần bảo đảm frontend gửi thông tin xác thực; riêng GET time không cần xác thực và chỉ lộ thời gian hệ thống.

### `doantotnghie/data/index.html` (3.376 dòng)
Single-page quản trị local của Gateway: màn đăng nhập, dashboard, Network STA/AP, MQTT/TLS/CA, Reporting/deadband, Linkage, Edge Computing slave/node, Schedule và System. JavaScript dùng Basic Auth cho `/api/*`, tự tải dashboard mỗi 5 giây, live node mỗi 2 giây, trạng thái slave mỗi 5 giây khi mở Edge; đồng hồ client cập nhật theo `/api/time`. CRUD slave/node đi qua REST query parameters; reporting cấu hình interval/deadband; linkage và schedule gửi JSON qua POST; MQTT, Wi‑Fi/AP và cert qua các API tương ứng. Phần giao diện schedule lọc node writable, cấu hình ngày/ON/OFF/action và lưu schema phù hợp `schedule_engine`.

Frontend khớp phần lớn route của `web_server.cpp`, nhưng truyền Wi‑Fi/MQTT credentials trong query string GET (`saveconfig`, `saveapconfig`, `savemqtt`), vì vậy thông tin có thể xuất hiện trong browser history/proxy/server logs. Basic Auth header được lưu lâu dài dạng Base64 trong localStorage 24 giờ. Một số dữ liệu backend được ghép vào `innerHTML` mà không escape (slave/node/rule/schedule name, mô tả, node, toast text), tạo bề mặt DOM-XSS nếu cấu hình có nội dung không tin cậy. API schedule/linkage yêu cầu body có kích thước tùy ý; UI cũng không áp giới hạn số action tương ứng firmware. `deleteSchedule()` không kiểm tra HTTP status/`success` trước khi báo thành công; thời gian đồng hồ client tăng bằng setInterval nên có thể trôi nhẹ giữa các lần sync.

### Các firmware Slave — cấu hình build và automation hook

- `Slave1/platformio.ini`, `Slave2/platformio.ini`, `slave3/platformio.ini` cùng build Arduino trên ESP32 DOIT DevKit v1; monitor/upload 115200, flash mode `dout`, 40 MHz; thư viện ArduinoJson/eModbus/ESPAsyncWebServer/AsyncTCP/DHT sensor/Adafruit Unified Sensor. Cấu hình Slave3 không khai báo flash mode/frequency/upload speed như hai project đầu. Ba firmware chia sẻ bộ công nghệ gần nhau, còn chức năng cụ thể ở `src/main.cpp` từng slave.
- Hai `recordToolUse.ps1/.sh` là hook song song cho Windows/Unix: đọc JSON stdin, lọc tool `run_in_terminal` hoặc `appmod-*`, lấy `session_id`, chuẩn hóa một dòng JSON và append vào `.github/modernize/java-upgrade/hooks/<session>.json`. Chúng tạo thư mục nếu thiếu; phần bash parse JSON bằng pattern shell đơn giản nên phụ thuộc chính xác định dạng key/spacing và không escape session ID dùng làm tên file.

### Cấu hình Flutter/Dart và Android (8 file, 316 dòng)
`pubspec.yaml` xác định Flutter/Dart SDK 3.7.2, app 1.0.0+1, UI Material, MQTT (`mqtt_client`), Provider, SharedPreferences, UUID, fl_chart, HTTP, local notifications, Firebase Core/Messaging, background service; test dependency Flutter Test và lint. Firebase packages dùng `any`, nên không khóa phiên bản chính xác; `description` vẫn là mẫu “A new Flutter project.” `analysis_options.yaml` kế thừa Flutter lints; DevTools chưa khai báo extension.

Gradle dùng Google/Maven Central, Android Gradle Plugin 8.7.0, Kotlin 1.8.22, Google Services 4.4.2; app namespace/application ID `com.example.doantotnghiep`, minSdk 23, NDK 27, Java/Kotlin 11, desugaring cho notifications. Release đang ký debug key (không sẵn sàng phát hành). Manifest bật Internet, network state, boot, vibration, notifications, foreground/dataSync service, wake lock; đăng ký Firebase notification channel và `FLUTTER_NOTIFICATION_CLICK`; khai báo background service plugin.

### Flutter app bootstrap và model (4 file, 319 dòng)
`main.dart` khởi động Firebase, đăng ký FCM background handler, xin quyền alert/badge/sound, subscribe topic `alerts`, khởi tạo notification/local background service, rồi bọc `HomeScreen` bằng Provider `AppProvider`. Background handler khởi tạo Firebase, lấy notification hoặc fallback data payload và gọi `NotificationService.showAlert`. Theme Material 3 xanh dương.

`MqttConfig` lưu broker/port/client/auth/TLS/topics/cert và JSON map; mặc định broker HiveMQ, telemetry topic `modbus/data`, command `modbus/write`, alert `modbus/alert`. `NodeConfig` mô hình node UI theo slaveName/nodeName/label/unit/decimals/widgetType/writable; `DeviceConfig` chứa một gateway/topic và danh sách node. Hai model map/JSON độc lập với schema runtime node của Gateway. `ScheduleAction`/`ScheduleRule` serial hóa đúng snake_case schema ESP32 (`slave_id`, `node_name`, `on_time`, `off_time`, days 1–7).

Model parse dùng dynamic casts và `WidgetType.values[index]` không kiểm tra range; dữ liệu preference sai phiên bản có thể ném exception. Mqtt defaults phía app khớp Gateway, song backend Node có default telemetry topic khác.

### `doantotnghie/doantotnghiep/lib/providers/app_provider.dart` (1.117 dòng)
Trung tâm state management `ChangeNotifier`/`WidgetsBindingObserver`. Khởi động nạp MQTT config/devices/live values/alerts từ SharedPreferences, làm sạch device/cache cũ, khởi tạo MQTT service với snapshot values, cài heartbeat watchdog 12 giây rồi đăng ký streams trước khi kết nối. Telemetry được flatten thành map, đóng dấu thời điểm từng slave, merge optimistic write values, lưu local cache, auto-discover device/node và kiểm tra config drift. Feedback ghi node tắt spinner, cập nhật optimistic value tối đa 2,5 giây hoặc xóa lock khi fail; alerts xếp mới nhất, giới hạn 50, lưu history và hiện local notification; schedule/config streams cập nhật state.

Provider hỗ trợ connect/disconnect/save MQTT config (yêu cầu background service reconnect), CRUD device/node, cleanup offline/cache, optimistic writes, kiểm tra slave online, request/save schedule bằng `topicSub/schedule`, request config bằng `topicSub/config`. Auto-discovery nhận payload telemetry dạng `SlaveName.field`, gắn nhãn/đơn vị/widget và quyền ghi theo schema cứng của ba phòng, fallback theo tên trường; sau đó lưu device. `_handleConfigSync` dùng config chính thức từ Gateway để hợp nhất labels tùy chỉnh, đơn vị, widget type cũ; xoá cache MQTT/live values cho slave không còn trong Gateway. Khi node online thiếu dữ liệu hoặc device rỗng, app yêu cầu config lại, giới hạn tối thiểu 10 giây giữa các yêu cầu. `dispose()` hủy timer/observer/MQTT.

Các phụ thuộc phải khớp: MQTT service phải flatten telemetry thành `slave.node` và tạo `_status`; config publish của Gateway chỉ chứa node valid, nên danh sách app có thể thiếu node chưa đọc được; empty `slaves` làm `_handleConfigSync` return sớm và giữ cache/device cũ. Auto-discovery/hard-coded labels chỉ hiểu tên Slave_Phong1/2/3 và node mẫu; dynamic fallback coi các trường tên `coil/relay/set/sp/cmd/out/sw/ctrl/limit` là writable, cần Gateway cũng chặn ghi read-only. Nhiều thao tác lưu `saveDevices/saveLiveValues/saveAlerts` không await; offline cleanup giữ cứng ba slave mẫu; telemetry có thể tạo device ngay cả khi config sync chưa đến.

### Flutter notifications, lưu trữ, lịch sử Firebase và MQTT nền (4 file, 496 dòng)
`notification_service.dart` singleton khởi tạo local notifications, tạo high-importance Android channel, xin permission và hiển thị alert. `storage_service.dart` lưu MQTT config, device/node model, live map và alert history trong SharedPreferences; config/device decode không có try/catch, live/alerts có fallback map/list rỗng.

`firebase_history_service.dart` gọi trực tiếp HTTP GET Realtime Database `/telemetry/<slave>.json` với query orderBy key/last 50, sort key tăng dần, chuyển Firebase timestamp milliseconds thành local DateTime, đóng gói map tương thích history screen. URL DB hard-code một Firebase project; fetch không kèm auth token nên phụ thuộc database rules cho phép đọc công khai hoặc cách cấu hình RTDB hiện hành.

`background_alert_service.dart` chạy Flutter background service foreground trên Android, tạo notification channel ẩn cho service và high importance cho alert; isolate riêng nạp MQTT config/devices từ SharedPreferences, mở client MQTT riêng, chỉ subscribe alert topic, parse `alarm`, format/hiện notification, lưu alert history tối đa 50. Reconnect tự động thêm vòng 30 giây, nhận `updateConfig`/`stop`. Trường certificate được model lưu nhưng background client chỉ bật `secure=true`, không áp PEM; TLS custom CA chưa được dùng. Khi foreground MqttService cũng nhận alert, có thể hiện notification trùng; cần đối chiếu tiếp. Firebase history request là đọc trực tiếp, còn bridge backend ghi bằng Firebase Admin SDK.

### `mqtt_service.dart` (295 dòng) và `alert_formatter.dart` (283 dòng)
`MqttService` dùng MQTT v3.1.1, TLS tùy chọn, credentials và custom CA; subscribe topic telemetry/configured `topicPub`, alert topic, `/schedule`, `/config`; phát streams riêng cho values/alerts/schedule/config/write feedback. Telemetry JSON của Gateway được flatten thành `SlaveName.node`, `_status` lưu `connected/disconnected`; node vắng khỏi một payload bị xóa, slave không có trong payload cũng bị xóa khỏi cache. Feedback được nhận từ cùng topic telemetry, cập nhật cache nhưng không phát value stream để watchdog không bị reset. Lệnh ghi tạo `{type:WriteModbus, slave:<optional>, <node>:value}` gửi tới `topicSub`; raw publisher phục vụ schedule/config. `disconnect()` xóa cache; `dispose()` đóng streams.

Đối chiếu Gateway: topics schedule/config đúng hướng (app publish vào `topicSub/...`, Gateway publish kết quả ra `topicPub/...`), format Modbus feedback đúng. `MqttService.connect()` đăng ký listener sau khi connect và subscribe; connect failure giữ client object, dispose sau cùng mới đóng stream. App foreground subscribe alert; background service cũng có client riêng cùng topic nên duplicate notifications khả thi. Cache xóa stale keys nếu Gateway payload hiện có ít nhất một slave; payload rỗng không xóa stale.

`AlertFormatter` ánh xạ alarm string thành fire/current/temperature/humidity/gas/pressure/water/generic, chọn device theo slave, room alias hoặc node, dùng label/unit/decimals node nếu có và fallback theo tên/loại; format value/threshold, custom message, và gắn khẩn cấp khi `level=CRITICAL` hoặc fire. Các alias room khớp JSON linkage mặc định; label fallback cho Kho/Tủ điện có biến thể tên khác với Provider.

### Flutter alert và MQTT configuration screens (2 file, 508 dòng)
`AlertScreen` quan sát Provider alert list, xếp card theo thứ tự mới nhất, dùng `AlertFormatter` để hiển thị category/color/icon, mức critical, phòng, custom message, node, measured/threshold và thời gian; có nút xóa toàn bộ lịch sử.

`MqttConfigScreen` nạp cấu hình hiện tại vào controller, cho nhập broker/port/client ID, TLS/certificate PEM, credentials, telemetry/write/alert topics; save qua Provider, báo kết quả kết nối và đóng màn hình khi thành công. Validation broker chỉ kiểm tra rỗng, port chỉ kiểm tra rỗng rồi dùng `int.parse`, chưa kiểm tra số/range; TLS cert nhập trực tiếp. Sau lưu, Provider gửi lệnh reconnect cho background service và kết nối foreground service.

### `history_screen.dart` (466 dòng)
Màn lịch sử nhận `DeviceConfig`, chọn node đầu tiên, tải tối đa 50 bản ghi RTDB theo tên slave, lọc bản ghi có node, vẽ line chart với chỉ số bản ghi làm trục X và giá trị làm Y, hiển thị tooltip ngày/giờ/đơn vị, bảng log đảo mới nhất trước. Xuất CSV tạo chuỗi bản ghi và cho copy clipboard; không ghi file trực tiếp. Đầu vào FirebaseHistoryService phải trả `slavesData[slaveName][nodeName]` và timestamp tăng theo key.

CSV không escape dấu phẩy/nháy/newline trong tên/giá trị; dữ liệu node text vì vậy có thể làm sai cột. Lịch sử phụ thuộc hard-coded DB URL và quyền đọc RTDB, không dùng Firebase Auth trong service. Chart ép giá trị nonnumeric thành 0 và chỉ có tối đa 50 điểm.

### `device_list_screen.dart` (565 dòng)
Màn hình tùy chỉnh hiển thị thiết bị. Danh sách device/node từ Provider được nhóm theo slave; có nút yêu cầu config Gateway và dọn offline cache, chỉnh label device, chỉnh label/unit/decimals-preserve/widget type/writable cục bộ, xóa node/device khỏi app. Không sửa cấu hình Modbus trên ESP32; gateway vẫn là nguồn chính thức khi config sync. Delete node chỉ xóa local model, nên node sẽ được tái tạo khi config sync kế tiếp.

Giao diện cho phép người dùng bật `writable` ở local model, nhưng Gateway kiểm tra quyền `rw` thật trước khi ghi, nên cờ UI chỉ điều khiển widget/UX; node read-only vẫn bị Gateway từ chối. Dialog tạo TextEditingController nhưng không dispose sau khi đóng.

### `schedule_screen.dart` (713 dòng)
Màn quản lý schedule lấy danh sách toàn cục từ Provider, yêu cầu Gateway publish lịch hiện tại khi mở và yêu cầu kết nối MQTT. Hiển thị ngày, ON/OFF, action, bật/tắt và edit/delete; dialog chọn node writable từ `DeviceConfig`, ngày tuần, thời gian và giá trị coil hoặc số. Save serialize model qua `topicSub/schedule`, nơi Gateway ghi `/schedule.json` và reload engine. Slave ID suy ra từ chữ số cuối trong slaveName rồi fallback device ID.

UI chỉ chọn/ghi một action cho mỗi rule; khi edit đặt `rule.actions = [newAction]`, vì vậy các rule Gateway có nhiều action bị mất action còn lại nếu chỉnh từ mobile (bao gồm các rule fire đang điều khiển coil và buzzer). Scope screen chỉ hiện node của device được mở. Schedule rule được sửa trực tiếp trong Provider list trước khi save; không có rollback nếu MQTT không kết nối/không publish. Numeric action field khi edit không được khởi tạo controller bằng giá trị hiện tại, dù state giữ giá trị old. Mapping slave ID theo số cuối tên có thể sai với tên tùy chỉnh.

## Mobile app dashboard and write controls — `doantotnghie/doantotnghiep/lib/screens/home_screen.dart` (2,590 lines)

Builds the primary Flutter dashboard and reusable device cards. It loads state through `AppProvider`, resolves configured devices by slave/topic, displays online state and telemetry, and routes to history and schedule screens. Slave-specific cards for rooms 1–3 decode named sensor/relay values, apply UI fallback thresholds, compute gas/temperature/humidity/current warning states, and expose relay switches or read/write status. The generic expandable card renders configured nodes using toggle widgets or numeric values and opens a write dialog for writable nodes. The write dialog chooses units, bounds, step size and fallback values by node name/unit, then sends `writeNode` commands. It also contains metric tiles, warning banners, loading/status feedback, navigation actions and utility lookup functions for alternate node-key forms.

Observed behavior to retain in future reasoning: hazard thresholds in the cards have hard-coded fallbacks when no configured limit node is available; a writable flag in app configuration drives UI affordances but the Gateway still enforces actual write permissions. In the Slave1 card, displayed current is forced to zero while both relay and buzzer are off if the measured current exceeds its limit, which masks the raw reading in that state. Sensor/rule threshold mappings should be compared against `linkage_engine.cpp` before changing alarm behavior. Full file was read in ranges 1–2590.

## Slave 1 firmware — `Slave1/src/main.cpp` (1,300 lines)

Single-file ESP32 Arduino firmware for the electrical cabinet node. It embeds a local mobile dashboard (HTML/CSS/JS served from flash at `/`) with polling `/api/status` and a POST relay toggle; configures GPIO for DIP slave ID, DHT11, MQ-2, ACS712, relay, buzzer, status LED, physical button and UART2 LoRa. The main loop checks DIP state, button debounce, buzzer timing, overcurrent protection, periodic sensors and Modbus RTU frames. It keeps coils and 16-bit holding registers in fixed arrays and packs sensor/threshold values as IEEE-754 floats split into ABCD register pairs. It implements CRC16, FC1/FC3/FC5/FC16 and writes configurable trip thresholds to NVS; local AP dashboard and Gateway can both affect shared global state.

Cross-project linkage: configured as Modbus slave 1 and expected to match `doantotnghie/data/slave_1.json`; register pairs carry Current, Temperature, Humidity, Gas, Current_Limit, Gas_Limit and Temp_Limit. The Gateway decodes the float format and applies scaling. The physical node stores thresholds in Preferences and exposes them for app writes via the Gateway.

Risks seen in source: the AP has a fixed password and local REST actions lack authentication; `detect_dip_switch()` uses mixed active-low/active-high fallback conditions that may produce surprising IDs for switch combinations; resetting trip/buzzer paths explicitly set the current reading to zero; the ACS712 conversion assumes a fixed sensitivity and uses peak-to-peak sampling; global values are shared between async HTTP callbacks and the main loop without synchronization. These are code-reading observations, not hardware validation. Full file was read in ranges 1–1300.

## Slave 2 firmware — `Slave2/src/main.cpp` (1,082 lines)

ESP32 Arduino firmware for the production workshop node. It embeds an on-device dashboard and unauthenticated local status/control endpoints, reads DHT11 temperature/humidity and MQ-2 gas, drives workshop Relay 2 and a buzzer, scans DIP switches for slave ID, debounces BT2, and communicates Modbus RTU over UART2/LoRa. The local AP is `Slave2_XuongSanXuat` with a fixed password. Its holding registers use float ABCD pairs: Temperature1, Humidity1, Gas_1, Temp_Limit and Gas_Limit; coils represent the relay and buzzer. FC1/3/5/16 are implemented, and threshold writes persist to ESP32 Preferences.

The temperature and gas limits are surfaced to the Gateway/app through `slave_2.json`. The embedded page polls every 1.2 seconds, displays temperature/humidity/gas and controls the relay, while alarm state is represented through the gas badge/banner and buzzer. Source inspection shows local temperature UI compares against `temp_lim`, while the periodic firmware logic directly sets its alarm from gas threshold; the Gateway linkage rules provide cross-node automation such as temperature-triggered actions. The generic Modbus frame handling is similar to Slave1: CRC validation and fixed buffers, with limited request-length validation before indexing fields. Async HTTP callbacks and the main loop share mutable sensor/actuator variables without locks. Full file was read in ranges 1–1082.

## Slave 3 firmware — `slave3/src/main.cpp` (1,100 lines)

ESP32 Arduino firmware for the warehouse node, with an embedded local HTML/CSS/JS dashboard and unauthenticated local REST endpoints. It reads DHT11 temperature/humidity and MQ-2 gas, controls Relay 3, buzzer, LED and BT3, scans DIP for slave ID 3, persists Hum_Limit/Gas_Limit/Temp_Limit in Preferences, and serves telemetry/control over LoRa Modbus RTU. Its register map carries Temperature2, Humidity2, Gas_2 and the three threshold pairs; FC1/3/5/16 and CRC16 follow the other nodes. The local page shows humidity and temperature thresholds and polls status, while automatic rules and schedules are configured in the Gateway.

Integration note: source comments describe relay automation on high humidity or night schedule and relay disconnection on gas, but this firmware's sensor routine sets the buzzer alarm when gas crosses its limit; relay and humidity automation are handled by Gateway linkage/schedule paths. The local dashboard does not show a dedicated mute button despite defining a mute request helper, and the fixed-password AP plus unauthenticated relay/status endpoints repeat the other nodes' access pattern. Modbus frame code has the same limited length checks and shared async/main-loop state concerns as the other slaves. Full file was read in ranges 1–1100.

## Per-file coverage index

Related files are analyzed together where they implement one contract. This index maps every included path to its detailed analysis section.

| File | Analysis section |
|---|---|
| doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.ps1 | Tool-use hook scripts |
| doantotnghie/.github/modernize/java-upgrade/hooks/scripts/recordToolUse.sh | Tool-use hook scripts |
| doantotnghie/backend/index.js | Backend bridge and package manifest |
| doantotnghie/backend/package.json | Backend bridge and package manifest |
| doantotnghie/data/index.html | Gateway web SPA |
| doantotnghie/data/linkage.json | Gateway operational JSON configuration |
| doantotnghie/data/schedule.json | Gateway operational JSON configuration |
| doantotnghie/data/slave_1.json | Gateway operational JSON configuration |
| doantotnghie/data/slave_2.json | Gateway operational JSON configuration |
| doantotnghie/data/slave_3.json | Gateway operational JSON configuration |
| doantotnghie/data/slaves.json | Gateway operational JSON configuration |
| doantotnghie/doantotnghiep/analysis_options.yaml | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/android/app/build.gradle.kts | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/android/app/src/main/AndroidManifest.xml | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/android/build.gradle.kts | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/android/gradle.properties | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/android/settings.gradle.kts | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/devtools_options.yaml | Flutter and Android build configuration |
| doantotnghie/doantotnghiep/lib/main.dart | Flutter bootstrap and models |
| doantotnghie/doantotnghiep/lib/models/mqtt_config.dart | Flutter bootstrap and models |
| doantotnghie/doantotnghiep/lib/models/node_config.dart | Flutter bootstrap and models |
| doantotnghie/doantotnghiep/lib/models/schedule_model.dart | Flutter bootstrap and models |
| doantotnghie/doantotnghiep/lib/providers/app_provider.dart | Flutter application provider |
| doantotnghie/doantotnghiep/lib/screens/alert_screen.dart | Flutter alert and MQTT configuration screens |
| doantotnghie/doantotnghiep/lib/screens/device_list_screen.dart | Flutter device list screen |
| doantotnghie/doantotnghiep/lib/screens/history_screen.dart | Flutter history screen |
| doantotnghie/doantotnghiep/lib/screens/home_screen.dart | Flutter home dashboard and device cards |
| doantotnghie/doantotnghiep/lib/screens/mqtt_config_screen.dart | Flutter alert and MQTT configuration screens |
| doantotnghie/doantotnghiep/lib/screens/schedule_screen.dart | Flutter schedule screen |
| doantotnghie/doantotnghiep/lib/services/background_alert_service.dart | Flutter storage and notification services |
| doantotnghie/doantotnghiep/lib/services/firebase_history_service.dart | Flutter storage and notification services |
| doantotnghie/doantotnghiep/lib/services/mqtt_service.dart | Flutter MQTT service and alert formatting |
| doantotnghie/doantotnghiep/lib/services/notification_service.dart | Flutter storage and notification services |
| doantotnghie/doantotnghiep/lib/services/storage_service.dart | Flutter storage and notification services |
| doantotnghie/doantotnghiep/lib/utils/alert_formatter.dart | Flutter MQTT service and alert formatting |
| doantotnghie/doantotnghiep/pubspec.yaml | Flutter and Android build configuration |
| doantotnghie/platformio.ini | Gateway PlatformIO configuration |
| doantotnghie/src/common.cpp | Gateway shared configuration and Modbus schema |
| doantotnghie/src/common.h | Gateway shared configuration and Modbus schema |
| doantotnghie/src/config_loader.cpp | Gateway shared configuration and Modbus schema |
| doantotnghie/src/config_loader.h | Gateway shared configuration and Modbus schema |
| doantotnghie/src/config_types.h | Gateway shared configuration and Modbus schema |
| doantotnghie/src/display_manager.cpp | Gateway display and linkage |
| doantotnghie/src/display_manager.h | Gateway display and linkage |
| doantotnghie/src/formula_engine.cpp | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/formula_engine.h | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/linkage_engine.cpp | Gateway display and linkage |
| doantotnghie/src/linkage_engine.h | Gateway display and linkage |
| doantotnghie/src/linkage_types.h | Gateway display and linkage |
| doantotnghie/src/main.cpp | Gateway startup and task wiring |
| doantotnghie/src/modbus_config.cpp | Gateway Modbus RTU core |
| doantotnghie/src/modbus_config.h | Gateway Modbus RTU core |
| doantotnghie/src/mqtt_server.cpp | Gateway MQTT server |
| doantotnghie/src/mqtt_server.h | Gateway MQTT server |
| doantotnghie/src/rtc_manager.cpp | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/rtc_manager.h | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/schedule_engine.cpp | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/schedule_engine.h | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/schedule_types.h | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/web_server.cpp | Gateway web API |
| doantotnghie/src/web_server.h | Gateway web API |
| doantotnghie/src/wifi_manager.cpp | Gateway formula, schedules, Wi-Fi and RTC |
| doantotnghie/src/wifi_manager.h | Gateway formula, schedules, Wi-Fi and RTC |
| Slave1/platformio.ini | Slave PlatformIO configurations |
| Slave1/src/main.cpp | Slave firmware for this room |
| Slave2/platformio.ini | Slave PlatformIO configurations |
| Slave2/src/main.cpp | Slave firmware for this room |
| slave3/platformio.ini | Slave PlatformIO configurations |
| slave3/src/main.cpp | Slave firmware for this room |

