# Hướng dẫn cấu hình Flutter App

## Bước 1: Cấu hình MQTT Broker

**Màn hình:** Bấm icon ⚙️ (Settings) góc phải trên

**Các thông tin cần điền:**

| Trường | Ví dụ | Giải thích |
|--------|-------|------------|
| **Broker** | `vdd51190.ala.asia-southeast1.emqxsl.com` | Địa chỉ MQTT broker (lấy từ EMQX Cloud) |
| **Port** | `8883` | Port TLS (8883) hoặc TCP (1883) |
| **Username** | `admin` | Tài khoản đăng nhập MQTT (nếu có) |
| **Password** | `******` | Mật khẩu MQTT |
| **Use TLS/SSL** | ✅ Bật | Dùng khi port 8883 |
| **Certificate** | `-----BEGIN CERTIFICATE-----...` | Paste nội dung file .crt (nếu cần) |
| **Topic Pub** | `modbus/data` | Topic nhận data từ ESP32 |
| **Topic Sub** | `modbus/write` | Topic gửi lệnh xuống ESP32 |

**Sau khi điền xong:** Bấm **Lưu & Kết nối** → góc trên hiện 🟢 **Online**

---

## Bước 2: Thêm Device (Gateway)

**Màn hình Home:** Bấm nút **+** góc dưới phải

**Thông tin Device:**
- **Tên thiết bị:** Ví dụ "Gateway Nhà máy A"
- **Topic Pub:** `modbus/data` (topic ESP32 publish)
- **Topic Sub:** `modbus/write` (topic ESP32 subscribe)

**Bấm Lưu** → tự động chuyển sang màn hình thêm Node

---

## Bước 3: Thêm Node (Cảm biến/Thiết bị)

**Node** là các giá trị trong JSON mà ESP32 gửi lên.

### Ví dụ JSON từ ESP32:
```json
{
  "Slave_TCP_01": {
    "status": "connected",
    "Temperature": 25.3,
    "Coil_0": 1,
    "Temp_Setpoint": 30.0
  }
}
```

### Cấu hình Node trong App:

#### Node 1: Nhiệt độ (chỉ đọc)
- **Tên Slave:** `Slave_TCP_01` ← Lấy từ key ngoài cùng JSON
- **Tên Node:** `Temperature` ← Lấy từ key trong slave
- **Nhãn hiển thị:** `Nhiệt độ phòng`
- **Đơn vị:** `°C`
- **Cho phép ghi:** ❌ TẮT (chỉ đọc)

#### Node 2: Setpoint nhiệt độ (đọc/ghi)
- **Tên Slave:** `Slave_TCP_01`
- **Tên Node:** `Temp_Setpoint`
- **Nhãn hiển thị:** `Ngưỡng nhiệt độ`
- **Đơn vị:** `°C`
- **Cho phép ghi:** ✅ BẬT (có thể ghi)

#### Node 3: Coil (đọc/ghi)
- **Tên Slave:** `Slave_TCP_01`
- **Tên Node:** `Coil_0`
- **Nhãn hiển thị:** `Quạt phòng`
- **Đơn vị:** (để trống)
- **Cho phép ghi:** ✅ BẬT

**Bấm "Thêm node"** sau mỗi node.

---

## Bước 4: Xem giá trị realtime

Về **Home** → Sẽ thấy:

```
📱 Gateway Nhà máy A
  ├─ 🟢 Nhiệt độ phòng: 25.3 °C
  ├─ 🟢 Ngưỡng nhiệt độ: 30.0 °C
  └─ 🟢 Quạt phòng: 1
```

🟢 = Slave online  
🔴 = Slave offline

---

## Bước 5: Ghi giá trị xuống ESP32

Bấm vào **Node có "Cho phép ghi"** → Nhập giá trị mới → **Ghi**

Ví dụ:
- Bấm "Ngưỡng nhiệt độ" → Nhập `28.5` → Ghi
- App publish: `{"type":"WriteModbus","Temp_Setpoint":28.5}`
- ESP32 nhận → ghi xuống Modbus

---

## Sửa/Xóa cấu hình

### Sửa Device:
Home → Bấm **+** → Chọn device → Bấm ✏️ → Sửa → Lưu

### Sửa Node:
Vào màn hình quản lý nodes → Bấm ✏️ bên node → Sửa → "Thêm node" để lưu

### Xóa:
Bấm 🗑️ tương ứng

---

## Lưu ý quan trọng

1. **Tên Slave** và **Tên Node** phải **GIỐNG CHÍNH XÁC** với JSON từ ESP32
2. App tự động kết nối MQTT khi mở (nếu đã lưu config)
3. Certificate chỉ cần khi dùng self-signed cert — EMQX Cloud thường không cần
4. Kiểm tra ESP32 đã publish lên đúng topic chưa (dùng MQTT.fx/Explorer)

---

## Troubleshooting

**App không kết nối được MQTT:**
- Kiểm tra broker address/port
- Kiểm tra username/password
- Thử TẮT TLS nếu dùng port 1883

**Không thấy giá trị realtime:**
- Kiểm tra ESP32 đã publish chưa
- Kiểm tra topic pub/sub đúng chưa
- Kiểm tra tên slave/node giống JSON chưa

**Ghi xuống không hoạt động:**
- Kiểm tra node có bật "Cho phép ghi" chưa
- Kiểm tra ESP32 subscribe đúng topic chưa
- Kiểm tra node có `rw=1` trong ESP32 config
