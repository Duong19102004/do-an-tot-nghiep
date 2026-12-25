import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../models/node_config.dart';
import 'mqtt_config_screen.dart';
import 'device_list_screen.dart';
import 'alert_screen.dart';
import 'history_screen.dart';
import 'schedule_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.hub, color: Colors.white, size: 22),
            SizedBox(width: 8),
            Text('IoT Gateway', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 20)),
          ],
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          // Alert badge
          Consumer<AppProvider>(
            builder: (context, provider, _) {
              final alertCount = provider.alerts.length;
              return Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_outlined, color: Colors.white),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AlertScreen()),
                    ),
                  ),
                  if (alertCount > 0)
                    Positioned(
                      right: 6, top: 6,
                      child: Container(
                        padding: const EdgeInsets.all(4),
                        decoration: const BoxDecoration(color: Colors.red, shape: BoxShape.circle),
                        child: Text(
                          alertCount > 9 ? '9+' : '$alertCount',
                          style: const TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold),
                        ),
                      ),
                    ),
                ],
              );
            },
          ),
          // MQTT status
          Consumer<AppProvider>(
            builder: (context, provider, _) {
              final isConnected = provider.isConnected;
              return Container(
                margin: const EdgeInsets.symmetric(vertical: 12, horizontal: 4),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: isConnected ? Colors.green.shade400 : Colors.red.shade400,
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(isConnected ? Icons.wifi : Icons.wifi_off, color: Colors.white, size: 14),
                    const SizedBox(width: 4),
                    Text(isConnected ? 'Online' : 'Offline',
                        style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold)),
                  ],
                ),
              );
            },
          ),
          Consumer<AppProvider>(
            builder: (context, provider, _) => IconButton(
              icon: const Icon(Icons.sync, color: Colors.white),
              tooltip: 'Yêu cầu đồng bộ lại',
              onPressed: () {
                if (provider.isConnected) {
                  provider.requestConfig();
                  provider.cleanOfflineNodes();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(
                      content: Text('Đang đồng bộ cấu hình từ Gateway...'),
                      duration: Duration(seconds: 2),
                    ),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Chưa kết nối MQTT, vui lòng cấu hình kết nối')),
                  );
                }
              },
            ),
          ),
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.white),
            tooltip: 'Cài đặt MQTT',
            onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MqttConfigScreen())),
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          if (provider.devices.isEmpty) {
            final isConnected = provider.isConnected;
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: isConnected ? Colors.blue.shade50 : Colors.orange.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        isConnected ? Icons.sensors : Icons.cloud_off_rounded,
                        size: 64,
                        color: isConnected ? Colors.blue.shade400 : Colors.orange.shade400,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Text(
                      isConnected ? 'Đang đợi dữ liệu từ Gateway...' : 'Chưa kết nối MQTT Broker',
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      isConnected
                          ? 'Khi ESP32 gửi dữ liệu đo (Telemetry), các thẻ thiết bị và cảm biến sẽ tự động xuất hiện.'
                          : 'Vui lòng cấu hình thông tin Broker để kết nối với ESP32.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade600),
                    ),
                    const SizedBox(height: 24),
                    if (!isConnected)
                      ElevatedButton.icon(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(builder: (_) => const MqttConfigScreen()),
                        ),
                        icon: const Icon(Icons.settings),
                        label: const Text('Cấu hình & Kết nối MQTT'),
                      )
                    else
                      ElevatedButton.icon(
                        onPressed: () {
                          provider.requestConfig();
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Đã gửi yêu cầu đồng bộ tới ESP32...')),
                          );
                        },
                        icon: const Icon(Icons.sync),
                        label: const Text('Yêu cầu đồng bộ ngay'),
                      ),
                  ],
                ),
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: provider.devices.length,
            itemBuilder: (context, index) {
              final device = provider.devices[index];
              final realSlaveName = device.slaveName.isNotEmpty
                  ? device.slaveName
                  : (device.id.startsWith('slave_') ? device.id.substring(6) : device.id);
              final isOnline = provider.isSlaveOnline(realSlaveName);

              final isSlave3 = realSlaveName == 'Slave_Phong3' ||
                  realSlaveName.contains('Phong3') ||
                  device.id == 'slave_3';

              if (isSlave3) {
                return _buildSlave3WarehouseCard(context, provider, device, realSlaveName, isOnline);
              }

              final isSlave2 = realSlaveName == 'Slave_Phong2' ||
                  realSlaveName.contains('Phong2') ||
                  device.id == 'slave_2';

              if (isSlave2) {
                return _buildSlave2WorkshopCard(context, provider, device, realSlaveName, isOnline);
              }

              final isSlave1 = realSlaveName == 'Slave_Phong1' ||
                  realSlaveName.contains('Phong1') ||
                  device.id == 'slave_1';

              if (isSlave1) {
                return _buildSlave1CabinetCard(context, provider, device, realSlaveName, isOnline);
              }

              return _buildStandardDeviceCard(context, provider, device, realSlaveName, isOnline);
            },
          );
        },
      ),
      floatingActionButton: FloatingActionButton(
        tooltip: 'Tùy chỉnh hiển thị',
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const DeviceListScreen()),
        ),
        child: const Icon(Icons.tune),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLAVE 1: THIẾT KẾ CHUYÊN BIỆT CHO PHÒNG 1 - TỦ ĐIỆN TRUNG TÂM
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildSlave1CabinetCard(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
    String realSlaveName,
    bool isOnline,
  ) {
    // 1. Lấy dữ liệu 6 thông số chính của Slave 1
    final currentValRaw = _getSlaveValue(provider, device, realSlaveName, 'Current');
    final tempValRaw = _getSlaveValue(provider, device, realSlaveName, 'Temperature');
    final humValRaw = _getSlaveValue(provider, device, realSlaveName, 'Humidity');
    final gasValRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_0');
    final coilValRaw = _getSlaveValue(provider, device, realSlaveName, 'Coil_0');
    final buzzerValRaw = _getSlaveValue(provider, device, realSlaveName, 'Buzzer_0');

    // Đọc các ngưỡng cài đặt động từ Gateway/Slave (nếu chưa có thì fallback về giá trị an toàn)
    final currLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Current_Limit');
    final gasLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_Limit');
    final tempLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Temp_Limit');

    final double currLimit = double.tryParse(currLimRaw?.toString() ?? '') ?? 5.0;
    final double gasLimit = double.tryParse(gasLimRaw?.toString() ?? '') ?? 2000.0;
    final double tempLimit = double.tryParse(tempLimRaw?.toString() ?? '') ?? 50.0;

    final double? currentVal = double.tryParse(currentValRaw?.toString() ?? '');
    final double? tempVal = double.tryParse(tempValRaw?.toString() ?? '');
    final double? humVal = double.tryParse(humValRaw?.toString() ?? '');
    final double? gasVal = double.tryParse(gasValRaw?.toString() ?? '');

    final bool isRelayOn = (coilValRaw == 1 || coilValRaw == 1.0 || coilValRaw == true || coilValRaw.toString() == '1');
    final bool isBuzzerOn = (buzzerValRaw == 1 || buzzerValRaw == 1.0 || buzzerValRaw == true || buzzerValRaw.toString() == '1');

    final String coilKey = _getNodeKey(device, realSlaveName, 'Coil_0');
    final bool isWritingRelay = provider.isNodeWriting(coilKey);

    // Điều kiện nguy hiểm ĐỘNG theo ngưỡng cài đặt thực tế
    final bool isGasHazard = gasVal != null && gasVal >= gasLimit;
    final bool isOverTemp = tempVal != null && tempVal > tempLimit;

    // Nếu Relay đã tắt và Còi đã yên lặng (đã ngắt bảo vệ & hết chu kỳ báo động): Dòng tải an toàn về 0.0A
    final double? displayCurrent = (!isRelayOn && !isBuzzerOn && (currentVal ?? 0) > currLimit)
        ? 0.0
        : currentVal;

    final bool isOverCurrent = (displayCurrent != null && displayCurrent > currLimit) && (isRelayOn || isBuzzerOn);
    final bool isHazardActive = isGasHazard || isBuzzerOn || isOverTemp || isOverCurrent;

    // Các nodes phụ nếu có thêm
    final primaryFields = {'Current', 'Temperature', 'Humidity', 'Gas_0', 'Coil_0', 'Buzzer_0'};
    final extraNodes = device.nodes.where((n) => !primaryFields.contains(n.nodeName)).toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      elevation: 3,
      shadowColor: isHazardActive ? Colors.red.withOpacity(0.3) : Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isHazardActive
              ? const Color(0xFFEF5350)
              : (isOnline ? const Color(0xFFCE93D8) : Colors.grey.shade300),
          width: isHazardActive ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── HEADER: TÊN THIẾT BỊ VÀ TRẠNG THÁI ONLINE ──
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isHazardActive
                          ? [const Color(0xFFD32F2F), const Color(0xFFB71C1C)]
                          : (isOnline
                              ? [const Color(0xFF7B1FA2), const Color(0xFF4A148C)]
                              : [Colors.grey.shade400, Colors.grey.shade600]),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: (isHazardActive ? Colors.red : Colors.purple).withOpacity(0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isHazardActive ? Icons.warning_rounded : Icons.electrical_services_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.label.isNotEmpty ? device.label : 'Phòng 1: Tủ Điện Trung Tâm',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'LoRa Modbus Node #1 • $realSlaveName',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Chip trạng thái Online / Offline
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOnline ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isOnline ? const Color(0xFFA5D6A7) : const Color(0xFFFFCDD2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // ── HAZARD RIBBON (BĂNG BÁO ĐỘNG SỰ CỐ NẾU CÓ) ──
            if (isHazardActive) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF5350), width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emergency_rounded, color: Color(0xFFD32F2F), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CẢNH BÁO SỰ CỐ TỦ ĐIỆN!',
                            style: TextStyle(
                              color: Color(0xFFB71C1C),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            isOverCurrent
                                ? 'Cảnh báo dòng tải tăng cao: ${displayCurrent!.toStringAsFixed(1)}A! Nguy cơ quá tải!'
                                : (isGasHazard
                                    ? 'Phát hiện rò rỉ khí Gas/Khói: ${gasVal.toStringAsFixed(0)} ADC!'
                                    : (isOverTemp
                                        ? 'Nhiệt độ tủ quá cao: ${tempVal.toStringAsFixed(1)}°C!'
                                        : 'Còi báo động sự cố đang được kích hoạt!')),
                            style: const TextStyle(
                              color: Color(0xFFC62828),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // ── DÒNG ĐIỆN ACS712 - HIỂN THỊ NỔI BẬT ──
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isOverCurrent
                      ? [const Color(0xFFFFEBEE), const Color(0xFFFFCDD2)]
                      : [const Color(0xFFF3E5F5), const Color(0xFFE1BEE7).withOpacity(0.4)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: isOverCurrent ? const Color(0xFFEF5350) : const Color(0xFFCE93D8),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: isOverCurrent ? const Color(0xFFFFCDD2) : const Color(0xFFE1BEE7),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      Icons.bolt_rounded,
                      color: isOverCurrent ? const Color(0xFFD32F2F) : const Color(0xFF7B1FA2),
                      size: 28,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Dòng điện tải (ACS712)',
                          style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w600,
                            color: Color(0xFF64748B),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          displayCurrent != null ? '${displayCurrent.toStringAsFixed(1)} A' : '-- A',
                          style: TextStyle(
                            fontSize: 26,
                            fontWeight: FontWeight.bold,
                            color: isOverCurrent ? const Color(0xFFD32F2F) : const Color(0xFF4A148C),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                    decoration: BoxDecoration(
                      color: isOverCurrent ? const Color(0xFFFFCDD2) : const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                        color: isOverCurrent ? const Color(0xFFE53935) : const Color(0xFFA5D6A7),
                      ),
                    ),
                    child: Text(
                      isOverCurrent ? '⚠️ QUÁ DÒNG' : '✓ Bình thường',
                      style: TextStyle(
                        color: isOverCurrent ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                        fontWeight: FontWeight.bold,
                        fontSize: 11,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 12),

            // ── BẢNG ĐO THÔNG SỐ MÔI TRƯỜNG (3 THẺ METRIC) ──
            Row(
              children: [
                // Nhiệt độ tủ
                Expanded(
                  child: _buildMetricTile(
                    label: 'Nhiệt độ tủ',
                    value: tempVal != null ? '${tempVal.toStringAsFixed(1)}°C' : '--',
                    icon: Icons.thermostat_rounded,
                    iconColor: const Color(0xFFE65100),
                    iconBg: const Color(0xFFFFF3E0),
                    statusText: isOverTemp ? '⚠️ Quá nhiệt' : (tempVal != null && tempVal > (tempLimit - 5.0) ? '⚡ Nóng' : 'Ổn định'),
                    statusColor: isOverTemp ? Colors.red : (tempVal != null && tempVal > (tempLimit - 5.0) ? Colors.orange.shade800 : Colors.green.shade700),
                  ),
                ),
                const SizedBox(width: 8),
                // Độ ẩm khoang tủ
                Expanded(
                  child: _buildMetricTile(
                    label: 'Độ ẩm khoang tủ',
                    value: humVal != null ? '${humVal.toStringAsFixed(1)}%' : '--',
                    icon: Icons.water_drop_rounded,
                    iconColor: const Color(0xFF7B1FA2),
                    iconBg: const Color(0xFFF3E5F5),
                    statusText: humVal != null && humVal > 70 ? '⚠️ Ẩm cao' : 'Bình thường',
                    statusColor: humVal != null && humVal > 70 ? Colors.orange.shade800 : Colors.purple.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                // Khí Gas MQ-2
                Expanded(
                  child: _buildMetricTile(
                    label: 'Khí Gas MQ-2',
                    value: gasVal != null ? '${gasVal.toStringAsFixed(0)} ADC' : '--',
                    icon: Icons.local_fire_department_rounded,
                    iconColor: isGasHazard ? const Color(0xFFD32F2F) : const Color(0xFF455A64),
                    iconBg: isGasHazard ? const Color(0xFFFFEBEE) : const Color(0xFFECEFF1),
                    statusText: isGasHazard ? '🚨 Nguy hiểm' : 'An toàn',
                    statusColor: isGasHazard ? Colors.red : Colors.green.shade700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── KHU VỰC THIẾT BỊ ĐIỀU KHIỂN & CHẤP HÀNH ──
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'ĐIỀU KHIỂN & CHẤP HÀNH TỦ ĐIỆN',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  // 1. Relay 1 - Quạt tản nhiệt tủ điện
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isRelayOn ? const Color(0xFFCE93D8) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isRelayOn ? Colors.purple.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isRelayOn ? const Color(0xFFF3E5F5) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.wind_power_rounded,
                            color: isRelayOn ? const Color(0xFF7B1FA2) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Quạt tản nhiệt tủ điện (Relay 1)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                isRelayOn ? 'Đang quay tản nhiệt (BẬT)' : 'Đang ngừng quạt (TẮT)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isRelayOn ? const Color(0xFF7B1FA2) : Colors.grey.shade500,
                                  fontWeight: isRelayOn ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isWritingRelay)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            ),
                          )
                        else
                          Switch(
                            value: isRelayOn,
                            activeColor: const Color(0xFF7B1FA2),
                            activeTrackColor: const Color(0xFFCE93D8),
                            inactiveThumbColor: Colors.grey.shade400,
                            inactiveTrackColor: Colors.grey.shade200,
                            onChanged: isOnline
                                ? (newVal) {
                                    provider.writeNode(
                                      device.topicSub,
                                      'Coil_0',
                                      coilKey,
                                      newVal ? 1.0 : 0.0,
                                    );
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // 2. Buzzer 0 - Còi báo động sự cố
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isBuzzerOn ? const Color(0xFFEF5350) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isBuzzerOn ? Colors.red.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFEBEE) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isBuzzerOn ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                            color: isBuzzerOn ? const Color(0xFFD32F2F) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        const Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Còi báo động sự cố',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                'Tự động hú khi quá dòng / khói / gas',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFCDD2) : const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isBuzzerOn ? const Color(0xFFE53935) : const Color(0xFFA5D6A7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isBuzzerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                                color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isBuzzerOn ? 'ĐANG HÚ CÒI' : 'YÊN LẶNG',
                                style: TextStyle(
                                  color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Hiển thị các nodes tùy chỉnh khác / cài đặt ngưỡng (nếu có)
                  if (extraNodes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...extraNodes.map((node) {
                      final val = provider.getValue(node.key);
                      final isWritable = node.writable && isOnline;
                      return InkWell(
                        onTap: isWritable ? () => _showWriteDialog(context, provider, device, node) : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  if (isWritable) ...[
                                    Icon(Icons.edit_note_rounded, size: 16, color: Colors.purple.shade700),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(node.label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                                ],
                              ),
                              Row(
                                children: [
                                  Text(
                                    val != null ? '${val.toString()} ${node.unit}'.trim() : '--',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isWritable ? Colors.purple.shade800 : Colors.black87,
                                    ),
                                  ),
                                  if (isWritable) ...[
                                    const SizedBox(width: 4),
                                    Icon(Icons.chevron_right, size: 14, color: Colors.purple.shade400),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── NÚT TÁC VỤ: LỊCH SỬ & HẸN GIỜ ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.show_chart, size: 18),
                    label: const Text('Lịch sử đo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF7B1FA2),
                      side: const BorderSide(color: Color(0xFFCE93D8)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ScheduleScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.alarm_rounded, size: 18),
                    label: const Text('Hẹn giờ Relay'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFFFCC80)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLAVE 2: THIẾT KẾ CHUYÊN BIỆT CHO PHÒNG 2 - PHÂN XƯỞNG SẢN XUẤT
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildSlave2WorkshopCard(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
    String realSlaveName,
    bool isOnline,
  ) {
    // 1. Lấy dữ liệu 5 thông số chính của Slave 2
    final tempValRaw = _getSlaveValue(provider, device, realSlaveName, 'Temperature1');
    final humValRaw = _getSlaveValue(provider, device, realSlaveName, 'Humidity1');
    final gasValRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_1');
    final coilValRaw = _getSlaveValue(provider, device, realSlaveName, 'Coil_1');
    final buzzerValRaw = _getSlaveValue(provider, device, realSlaveName, 'Buzzer_1');

    final double? tempVal = double.tryParse(tempValRaw?.toString() ?? '');
    final double? humVal = double.tryParse(humValRaw?.toString() ?? '');
    final double? gasVal = double.tryParse(gasValRaw?.toString() ?? '');

    final bool isRelayOn = (coilValRaw == 1 || coilValRaw == 1.0 || coilValRaw == true || coilValRaw.toString() == '1');
    final bool isBuzzerOn = (buzzerValRaw == 1 || buzzerValRaw == 1.0 || buzzerValRaw == true || buzzerValRaw.toString() == '1');

    final String coilKey = _getNodeKey(device, realSlaveName, 'Coil_1');
    final bool isWritingRelay = provider.isNodeWriting(coilKey);

    // Đọc các ngưỡng cài đặt động từ Gateway/Slave (nếu chưa có thì fallback về giá trị an toàn)
    final tempLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Temp_Limit');
    final gasLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_Limit');

    final double tempLimit = double.tryParse(tempLimRaw?.toString() ?? '') ?? 32.0;
    final double gasLimit = double.tryParse(gasLimRaw?.toString() ?? '') ?? 2000.0;

    // Điều kiện nguy hiểm ĐỘNG (Gas >= gasLimit hoặc Còi đang kêu hoặc Nhiệt độ > tempLimit)
    final bool isGasHazard = gasVal != null && gasVal >= gasLimit;
    final bool isOverTemp = tempVal != null && tempVal > tempLimit;
    final bool isHazardActive = isGasHazard || isBuzzerOn || isOverTemp;

    // Các nodes phụ nếu có thêm
    final primaryFields = {'Temperature1', 'Humidity1', 'Gas_1', 'Coil_1', 'Buzzer_1'};
    final extraNodes = device.nodes.where((n) => !primaryFields.contains(n.nodeName)).toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      elevation: 3,
      shadowColor: isHazardActive ? Colors.red.withOpacity(0.3) : Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isHazardActive
              ? const Color(0xFFEF5350)
              : (isOnline ? const Color(0xFF80DEEA) : Colors.grey.shade300),
          width: isHazardActive ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── HEADER: TÊN THIẾT BỊ VÀ TRẠNG THÁI ONLINE ──
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isHazardActive
                          ? [const Color(0xFFD32F2F), const Color(0xFFB71C1C)]
                          : (isOnline
                              ? [const Color(0xFF00838F), const Color(0xFF006064)]
                              : [Colors.grey.shade400, Colors.grey.shade600]),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: (isHazardActive ? Colors.red : Colors.teal).withOpacity(0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isHazardActive ? Icons.warning_rounded : Icons.precision_manufacturing_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.label.isNotEmpty ? device.label : 'Phòng 2: Phân Xưởng Sản Xuất',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'LoRa Modbus Node #2 • $realSlaveName',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Chip trạng thái Online / Offline
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOnline ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isOnline ? const Color(0xFFA5D6A7) : const Color(0xFFFFCDD2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // ── HAZARD RIBBON (BĂNG BÁO ĐỘNG SỰ CỐ NẾU CÓ) ──
            if (isHazardActive) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF5350), width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emergency_rounded, color: Color(0xFFD32F2F), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'CẢNH BÁO SỰ CỐ PHÂN XƯỞNG!',
                            style: TextStyle(
                              color: Color(0xFFB71C1C),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            isGasHazard
                                ? 'Phát hiện rò rỉ khí Gas/Khói: ${gasVal.toStringAsFixed(0)} ADC! Còi sự cố đã kích hoạt!'
                                : (isOverTemp
                                    ? 'Nhiệt độ xưởng quá cao: ${tempVal.toStringAsFixed(1)}°C!'
                                    : 'Còi báo động sự cố đang được kích hoạt!'),
                            style: const TextStyle(
                              color: Color(0xFFC62828),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // ── BẢNG ĐO THÔNG SỐ (3 THẺ METRIC) ──
            Row(
              children: [
                // Nhiệt độ
                Expanded(
                  child: _buildMetricTile(
                    label: 'Nhiệt độ xưởng',
                    value: tempVal != null ? '${tempVal.toStringAsFixed(1)}°C' : '--',
                    icon: Icons.thermostat_rounded,
                    iconColor: const Color(0xFFE65100),
                    iconBg: const Color(0xFFFFF3E0),
                    statusText: isOverTemp ? '⚠️ Quá nhiệt' : (tempVal != null && tempVal >= tempLimit ? '⚡ Làm mát' : 'Ổn định'),
                    statusColor: isOverTemp ? Colors.red : (tempVal != null && tempVal >= tempLimit ? Colors.orange.shade800 : Colors.green.shade700),
                  ),
                ),
                const SizedBox(width: 8),
                // Độ ẩm
                Expanded(
                  child: _buildMetricTile(
                    label: 'Độ ẩm xưởng',
                    value: humVal != null ? '${humVal.toStringAsFixed(1)}%' : '--',
                    icon: Icons.water_drop_rounded,
                    iconColor: const Color(0xFF00838F),
                    iconBg: const Color(0xFFE0F7FA),
                    statusText: 'Không khí xưởng',
                    statusColor: Colors.teal.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                // Khí Gas MQ-2
                Expanded(
                  child: _buildMetricTile(
                    label: 'Khí Gas MQ-2',
                    value: gasVal != null ? '${gasVal.toStringAsFixed(0)} ADC' : '--',
                    icon: Icons.local_fire_department_rounded,
                    iconColor: isGasHazard ? const Color(0xFFD32F2F) : const Color(0xFF455A64),
                    iconBg: isGasHazard ? const Color(0xFFFFEBEE) : const Color(0xFFECEFF1),
                    statusText: isGasHazard ? '🚨 Nguy hiểm' : 'An toàn',
                    statusColor: isGasHazard ? Colors.red : Colors.green.shade700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── KHU VỰC THIẾT BỊ ĐIỀU KHIỂN & CHẤP HÀNH ──
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'ĐIỀU KHIỂN & CHẤP HÀNH TỰ ĐỘNG',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  // 1. Relay 2 - Quạt làm mát xưởng
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isRelayOn ? const Color(0xFF80CBC4) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isRelayOn ? Colors.teal.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isRelayOn ? const Color(0xFFE0F2F1) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.wind_power_rounded,
                            color: isRelayOn ? const Color(0xFF00796B) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Quạt làm mát xưởng (Relay 2)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                isRelayOn ? 'Đang quay làm mát (BẬT)' : 'Đang ngừng quạt (TẮT)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isRelayOn ? const Color(0xFF00796B) : Colors.grey.shade500,
                                  fontWeight: isRelayOn ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isWritingRelay)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            ),
                          )
                        else
                          Switch(
                            value: isRelayOn,
                            activeColor: const Color(0xFF00796B),
                            activeTrackColor: const Color(0xFF80CBC4),
                            inactiveThumbColor: Colors.grey.shade400,
                            inactiveTrackColor: Colors.grey.shade200,
                            onChanged: isOnline
                                ? (newVal) {
                                    provider.writeNode(
                                      device.topicSub,
                                      'Coil_1',
                                      coilKey,
                                      newVal ? 1.0 : 0.0,
                                    );
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // 2. Buzzer 1 - Còi báo động sự cố
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isBuzzerOn ? const Color(0xFFEF5350) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isBuzzerOn ? Colors.red.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFEBEE) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isBuzzerOn ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                            color: isBuzzerOn ? const Color(0xFFD32F2F) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Còi báo động sự cố',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                'Tự động hú khi khói/gas > ${gasLimit.toStringAsFixed(0)} ADC',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFCDD2) : const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isBuzzerOn ? const Color(0xFFE53935) : const Color(0xFFA5D6A7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isBuzzerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                                color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isBuzzerOn ? 'ĐANG HÚ CÒI' : 'YÊN LẶNG',
                                style: TextStyle(
                                  color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Hiển thị các nodes tùy chỉnh khác / cài đặt ngưỡng (nếu có)
                  if (extraNodes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...extraNodes.map((node) {
                      final val = provider.getValue(node.key);
                      final isWritable = node.writable && isOnline;
                      return InkWell(
                        onTap: isWritable ? () => _showWriteDialog(context, provider, device, node) : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  if (isWritable) ...[
                                    Icon(Icons.edit_note_rounded, size: 16, color: Colors.purple.shade700),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(node.label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                                ],
                              ),
                              Row(
                                children: [
                                  Text(
                                    val != null ? '${val.toString()} ${node.unit}'.trim() : '--',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isWritable ? Colors.purple.shade800 : Colors.black87,
                                    ),
                                  ),
                                  if (isWritable) ...[
                                    const SizedBox(width: 4),
                                    Icon(Icons.chevron_right, size: 14, color: Colors.purple.shade400),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── NÚT TÁC VỤ: LỊCH SỬ & HẸN GIỜ ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.show_chart, size: 18),
                    label: const Text('Lịch sử đo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF00796B),
                      side: const BorderSide(color: Color(0xFF80CBC4)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ScheduleScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.alarm_rounded, size: 18),
                    label: const Text('Hẹn giờ Relay'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFFFCC80)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // SLAVE 3: THIẾT KẾ CHUYÊN BIỆT CHO PHÒNG 3 - KHO HÀNG HÓA
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildSlave3WarehouseCard(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
    String realSlaveName,
    bool isOnline,
  ) {
    // 1. Lấy dữ liệu 5 thông số chính của Slave 3
    final tempValRaw = _getSlaveValue(provider, device, realSlaveName, 'Temperature2');
    final humValRaw = _getSlaveValue(provider, device, realSlaveName, 'Humidity2');
    final gasValRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_2');
    final coilValRaw = _getSlaveValue(provider, device, realSlaveName, 'Coil_2');
    final buzzerValRaw = _getSlaveValue(provider, device, realSlaveName, 'Buzzer_2');

    final double? tempVal = double.tryParse(tempValRaw?.toString() ?? '');
    final double? humVal = double.tryParse(humValRaw?.toString() ?? '');
    final double? gasVal = double.tryParse(gasValRaw?.toString() ?? '');

    final bool isRelayOn = (coilValRaw == 1 || coilValRaw == 1.0 || coilValRaw == true || coilValRaw.toString() == '1');
    final bool isBuzzerOn = (buzzerValRaw == 1 || buzzerValRaw == 1.0 || buzzerValRaw == true || buzzerValRaw.toString() == '1');

    final String coilKey = _getNodeKey(device, realSlaveName, 'Coil_2');
    final bool isWritingRelay = provider.isNodeWriting(coilKey);

    // Đọc các ngưỡng cài đặt động từ Gateway/Slave (nếu chưa có thì fallback về giá trị an toàn)
    final humLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Hum_Limit');
    final gasLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Gas_Limit');
    final tempLimRaw = _getSlaveValue(provider, device, realSlaveName, 'Temp_Limit');

    final double humLimit = double.tryParse(humLimRaw?.toString() ?? '') ?? 75.0;
    final double gasLimit = double.tryParse(gasLimRaw?.toString() ?? '') ?? 2000.0;
    final double tempLimit = double.tryParse(tempLimRaw?.toString() ?? '') ?? 40.0;

    // Điều kiện nguy hiểm ĐỘNG (Gas >= gasLimit hoặc Còi đang kêu hoặc Nhiệt độ > tempLimit)
    final bool isGasHazard = gasVal != null && gasVal >= gasLimit;
    final bool isOverTemp = tempVal != null && tempVal > tempLimit;
    final bool isHazardActive = isGasHazard || isBuzzerOn || isOverTemp;

    // Điều kiện ẩm cao (> humLimit trong kho hàng)
    final bool isHighHum = humVal != null && humVal > humLimit;

    // Các nodes phụ nếu có thêm
    final primaryFields = {'Temperature2', 'Humidity2', 'Gas_2', 'Coil_2', 'Buzzer_2'};
    final extraNodes = device.nodes.where((n) => !primaryFields.contains(n.nodeName)).toList();

    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      elevation: 3,
      shadowColor: isHazardActive ? Colors.red.withOpacity(0.3) : Colors.black12,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(20),
        side: BorderSide(
          color: isHazardActive
              ? const Color(0xFFEF5350)
              : (isOnline ? const Color(0xFFBBDEFB) : Colors.grey.shade300),
          width: isHazardActive ? 1.8 : 1.0,
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── HEADER: TÊN THIẾT BỊ VÀ TRẠNG THÁI ONLINE ──
            Row(
              children: [
                Container(
                  width: 50,
                  height: 50,
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: isHazardActive
                          ? [const Color(0xFFD32F2F), const Color(0xFFB71C1C)]
                          : (isOnline
                              ? [const Color(0xFF0288D1), const Color(0xFF01579B)]
                              : [Colors.grey.shade400, Colors.grey.shade600]),
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(14),
                    boxShadow: [
                      BoxShadow(
                        color: (isHazardActive ? Colors.red : Colors.blue).withOpacity(0.25),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    isHazardActive ? Icons.warning_rounded : Icons.warehouse_rounded,
                    color: Colors.white,
                    size: 28,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        device.label.isNotEmpty ? device.label : 'Phòng 3: Kho Hàng Hóa',
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Color(0xFF0F172A),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        'LoRa Modbus Node #3 • $realSlaveName',
                        style: TextStyle(
                          color: Colors.grey.shade600,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
                // Chip trạng thái Online / Offline
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: isOnline ? const Color(0xFFE8F5E9) : const Color(0xFFFFEBEE),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isOnline ? const Color(0xFFA5D6A7) : const Color(0xFFFFCDD2),
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 7,
                        height: 7,
                        decoration: BoxDecoration(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 5),
                      Text(
                        isOnline ? 'ONLINE' : 'OFFLINE',
                        style: TextStyle(
                          color: isOnline ? const Color(0xFF2E7D32) : const Color(0xFFC62828),
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),

            // ── HAZARD RIBBON (BĂNG BÁO ĐỘNG SỰ CỐ NẾU CÓ) ──
            if (isHazardActive) ...[
              const SizedBox(height: 14),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFFFFEBEE),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: const Color(0xFFEF5350), width: 1.2),
                ),
                child: Row(
                  children: [
                    const Icon(Icons.emergency_rounded, color: Color(0xFFD32F2F), size: 24),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isGasHazard
                                ? 'CẢNH BÁO: NGUY CƠ CHÁY / RÒ KHÍ GAS!'
                                : (isOverTemp
                                    ? 'CẢNH BÁO QUÁ NHIỆT KHO HÀNG!'
                                    : 'CẢNH BÁO SỰ CỐ KHO HÀNG!'),
                            style: const TextStyle(
                              color: Color(0xFFB71C1C),
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            isGasHazard
                                ? 'Nồng độ Gas/Khói tăng cao: ${gasVal.toStringAsFixed(0)} ADC! Còi sự cố tự động hú báo động!'
                                : (isOverTemp
                                    ? 'Nhiệt độ kho quá cao: ${tempVal!.toStringAsFixed(1)}°C!'
                                    : (isHighHum
                                        ? 'Độ ẩm kho hàng vượt ngưỡng an toàn: ${humVal!.toStringAsFixed(1)}%!'
                                        : 'Còi báo động sự cố đang được kích hoạt!')),
                            style: const TextStyle(
                              color: Color(0xFFC62828),
                              fontSize: 11.5,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ],

            const SizedBox(height: 16),

            // ── BẢNG ĐO THÔNG SỐ (3 THẺ METRIC) ──
            Row(
              children: [
                // Nhiệt độ
                Expanded(
                  child: _buildMetricTile(
                    label: 'Nhiệt độ',
                    value: tempVal != null ? '${tempVal.toStringAsFixed(1)}°C' : '--',
                    icon: Icons.thermostat_rounded,
                    iconColor: const Color(0xFFE65100),
                    iconBg: const Color(0xFFFFF3E0),
                    statusText: isOverTemp ? '⚠️ Quá nhiệt' : 'Bình thường',
                    statusColor: isOverTemp ? Colors.red : Colors.green.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                // Độ ẩm
                Expanded(
                  child: _buildMetricTile(
                    label: 'Độ ẩm kho',
                    value: humVal != null ? '${humVal.toStringAsFixed(1)}%' : '--',
                    icon: Icons.water_drop_rounded,
                    iconColor: const Color(0xFF0288D1),
                    iconBg: const Color(0xFFE1F5FE),
                    statusText: isHighHum ? '⚠️ Ẩm cao' : 'Đạt chuẩn',
                    statusColor: isHighHum ? Colors.orange.shade800 : Colors.blue.shade700,
                  ),
                ),
                const SizedBox(width: 8),
                // Khí Gas MQ-2
                Expanded(
                  child: _buildMetricTile(
                    label: 'Khí Gas MQ-2',
                    value: gasVal != null ? '${gasVal.toStringAsFixed(0)} ADC' : '--',
                    icon: Icons.local_fire_department_rounded,
                    iconColor: isGasHazard ? const Color(0xFFD32F2F) : const Color(0xFF455A64),
                    iconBg: isGasHazard ? const Color(0xFFFFEBEE) : const Color(0xFFECEFF1),
                    statusText: isGasHazard ? '🚨 Nguy hiểm' : 'An toàn',
                    statusColor: isGasHazard ? Colors.red : Colors.green.shade700,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 16),

            // ── KHU VỰC THIẾT BỊ ĐIỀU KHIỂN & CHẤP HÀNH ──
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFF8FAFC),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE2E8F0)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Padding(
                    padding: EdgeInsets.only(left: 4, bottom: 8),
                    child: Text(
                      'ĐIỀU KHIỂN & CHẤP HÀNH TỰ ĐỘNG',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                        color: Color(0xFF64748B),
                        letterSpacing: 0.5,
                      ),
                    ),
                  ),

                  // 1. Relay 3 - Máy hút ẩm kho
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isRelayOn ? const Color(0xFF90CAF9) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isRelayOn ? Colors.blue.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isRelayOn ? const Color(0xFFE3F2FD) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            Icons.air_rounded,
                            color: isRelayOn ? const Color(0xFF1976D2) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Máy hút ẩm kho (Relay 3)',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                isRelayOn ? 'Đang hoạt động (BẬT)' : 'Đang ngắt tải (TẮT)',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: isRelayOn ? const Color(0xFF1976D2) : Colors.grey.shade500,
                                  fontWeight: isRelayOn ? FontWeight.w600 : FontWeight.normal,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isWritingRelay)
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 12),
                            child: SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(strokeWidth: 2.2),
                            ),
                          )
                        else
                          Switch(
                            value: isRelayOn,
                            activeColor: const Color(0xFF1976D2),
                            activeTrackColor: const Color(0xFFBBDEFB),
                            inactiveThumbColor: Colors.grey.shade400,
                            inactiveTrackColor: Colors.grey.shade200,
                            onChanged: isOnline
                                ? (newVal) {
                                    provider.writeNode(
                                      device.topicSub,
                                      'Coil_2',
                                      coilKey,
                                      newVal ? 1.0 : 0.0,
                                    );
                                  }
                                : null,
                          ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 8),

                  // 2. Buzzer 2 - Còi báo động sự cố (STATUS PILL ONLY - KHÔNG DIALOG, KHÔNG NÚT BẤM VÔ NGHĨA)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isBuzzerOn ? const Color(0xFFEF5350) : const Color(0xFFE2E8F0),
                      ),
                      boxShadow: [
                        BoxShadow(
                          color: isBuzzerOn ? Colors.red.withOpacity(0.08) : Colors.black.withOpacity(0.02),
                          blurRadius: 4,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFEBEE) : const Color(0xFFF1F5F9),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Icon(
                            isBuzzerOn ? Icons.notifications_active_rounded : Icons.notifications_off_rounded,
                            color: isBuzzerOn ? const Color(0xFFD32F2F) : Colors.grey.shade600,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Còi báo động sự cố',
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  fontSize: 13.5,
                                  color: Color(0xFF1E293B),
                                ),
                              ),
                              Text(
                                'Tự động hú khi khói/gas > ${gasLimit.toStringAsFixed(0)} ADC',
                                style: const TextStyle(
                                  fontSize: 11,
                                  color: Color(0xFF64748B),
                                ),
                              ),
                            ],
                          ),
                        ),
                        // Status pill hiển thị trạng thái
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                          decoration: BoxDecoration(
                            color: isBuzzerOn ? const Color(0xFFFFCDD2) : const Color(0xFFE8F5E9),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: isBuzzerOn ? const Color(0xFFE53935) : const Color(0xFFA5D6A7),
                            ),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                isBuzzerOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                                color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                size: 14,
                              ),
                              const SizedBox(width: 4),
                              Text(
                                isBuzzerOn ? 'ĐANG HÚ CÒI' : 'YÊN LẶNG',
                                style: TextStyle(
                                  color: isBuzzerOn ? const Color(0xFFC62828) : const Color(0xFF2E7D32),
                                  fontWeight: FontWeight.bold,
                                  fontSize: 11,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // Hiển thị các nodes tùy chỉnh khác / cài đặt ngưỡng (nếu có)
                  if (extraNodes.isNotEmpty) ...[
                    const SizedBox(height: 10),
                    ...extraNodes.map((node) {
                      final val = provider.getValue(node.key);
                      final isWritable = node.writable && isOnline;
                      return InkWell(
                        onTap: isWritable ? () => _showWriteDialog(context, provider, device, node) : null,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 4, horizontal: 4),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  if (isWritable) ...[
                                    Icon(Icons.edit_note_rounded, size: 16, color: Colors.purple.shade700),
                                    const SizedBox(width: 4),
                                  ],
                                  Text(node.label, style: const TextStyle(fontSize: 12, color: Color(0xFF475569))),
                                ],
                              ),
                              Row(
                                children: [
                                  Text(
                                    val != null ? '${val.toString()} ${node.unit}'.trim() : '--',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.bold,
                                      color: isWritable ? Colors.purple.shade800 : Colors.black87,
                                    ),
                                  ),
                                  if (isWritable) ...[
                                    const SizedBox(width: 4),
                                    Icon(Icons.chevron_right, size: 14, color: Colors.purple.shade400),
                                  ],
                                ],
                              ),
                            ],
                          ),
                        ),
                      );
                    }),
                  ],
                ],
              ),
            ),

            const SizedBox(height: 14),

            // ── NÚT TÁC VỤ: LỊCH SỬ & HẸN GIỜ ──
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => HistoryScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.show_chart, size: 18),
                    label: const Text('Lịch sử đo'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFF1565C0),
                      side: const BorderSide(color: Color(0xFF90CAF9)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ScheduleScreen(device: device),
                        ),
                      );
                    },
                    icon: const Icon(Icons.alarm_rounded, size: 18),
                    label: const Text('Hẹn giờ Relay'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: const Color(0xFFE65100),
                      side: const BorderSide(color: Color(0xFFFFCC80)),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // WIDGET CON: THẺ THÔNG SỐ ĐO (METRIC TILE)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildMetricTile({
    required String label,
    required String value,
    required IconData icon,
    required Color iconColor,
    required Color iconBg,
    required String statusText,
    required Color statusColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: iconBg,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, color: iconColor, size: 16),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF64748B),
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
                color: Color(0xFF0F172A),
              ),
            ),
          ),
          const SizedBox(height: 4),
          Text(
            statusText,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w600,
              color: statusColor,
            ),
            overflow: TextOverflow.ellipsis,
          ),
        ],
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // CARD TIÊU CHUẨN CHO CÁC THIẾT BỊ KHÁC (SLAVE 1, SLAVE 2...)
  // ═══════════════════════════════════════════════════════════════════════════
  Widget _buildStandardDeviceCard(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
    String realSlaveName,
    bool isOnline,
  ) {
    return Card(
      margin: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          leading: Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: isOnline
                    ? [const Color(0xFF43A047), const Color(0xFF1B5E20)]
                    : [Colors.grey.shade400, Colors.grey.shade600],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: const Icon(Icons.router, color: Colors.white, size: 26),
          ),
          title: Text(device.label,
              style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(realSlaveName,
                  style: TextStyle(color: Colors.blue.shade400, fontSize: 12, fontWeight: FontWeight.w500)),
              const SizedBox(height: 2),
              Row(
                children: [
                  Text('${device.nodes.length} nodes  ',
                      style: TextStyle(color: Colors.grey.shade500, fontSize: 12)),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                    decoration: BoxDecoration(
                      color: isOnline ? Colors.green.shade100 : Colors.red.shade100,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Text(
                      isOnline ? '● ONLINE' : '● OFFLINE',
                      style: TextStyle(
                        color: isOnline ? Colors.green.shade700 : Colors.red.shade700,
                        fontSize: 11,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
          children: [
            ...device.nodes.map((node) {
              final value = provider.getValue(node.key);
              final isNodeOnline = provider.isSlaveOnline(node.slaveName);
              final displayValue = value != null
                  ? '${value.toString()} ${node.unit}'.trim()
                  : '--';
              final canWrite = node.writable && isNodeOnline;
              final isToggle = node.widgetType == WidgetType.toggle;
              final bool switchValue = (value == 1 || value == 1.0 || value == true || value.toString() == '1');
              final isWriting = provider.isNodeWriting(node.key);

              Widget trailingWidget;
              if (isWriting) {
                trailingWidget = Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12),
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.blue.shade600,
                  ),
                );
              } else if (isToggle) {
                trailingWidget = Switch(
                  value: switchValue,
                  activeColor: Colors.blue.shade600,
                  activeTrackColor: Colors.blue.shade100,
                  inactiveThumbColor: Colors.grey.shade400,
                  inactiveTrackColor: Colors.grey.shade200,
                  onChanged: (canWrite && value != null)
                      ? (newValue) {
                          provider.writeNode(
                            device.topicSub,
                            node.nodeName,
                            node.key,
                            newValue ? 1.0 : 0.0,
                          );
                        }
                      : null,
                );
              } else {
                trailingWidget = Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      displayValue,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                        color: (isNodeOnline && value != null) ? Colors.black87 : Colors.grey,
                      ),
                    ),
                    if (canWrite) ...[
                      const SizedBox(width: 8),
                      Icon(Icons.edit_outlined, size: 16, color: Colors.blue.shade400),
                    ],
                  ],
                );
              }

              return InkWell(
                onTap: (canWrite && !isToggle && !isWriting)
                    ? () => _showWriteDialog(context, provider, device, node)
                    : null,
                child: Container(
                  margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: canWrite ? Colors.blue.shade50 : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: canWrite ? Colors.blue.shade100 : Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 8,
                        height: 8,
                        decoration: BoxDecoration(
                          color: (isNodeOnline && value != null)
                              ? Colors.green
                              : (isNodeOnline ? Colors.grey.shade400 : Colors.red),
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(node.label,
                                style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                            Text(node.nodeName,
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 11)),
                          ],
                        ),
                      ),
                      trailingWidget,
                    ],
                  ),
                ),
              );
            }),
            if (device.nodes.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
                child: Center(
                  child: Column(
                    children: [
                      Icon(Icons.hourglass_empty_rounded, size: 32, color: Colors.grey.shade400),
                      const SizedBox(height: 8),
                      Text(
                        isOnline
                            ? 'Đang chờ cập nhật dữ liệu cảm biến...'
                            : 'Thiết bị đang ngắt kết nối (Offline)',
                        style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ),
            if (device.nodes.isNotEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => HistoryScreen(device: device),
                            ),
                          );
                        },
                        icon: const Icon(Icons.show_chart, size: 18),
                        label: const Text('Lịch sử'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(40),
                          side: BorderSide(color: Colors.blue.shade300),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ScheduleScreen(device: device),
                            ),
                          );
                        },
                        icon: const Icon(Icons.alarm, size: 18),
                        label: const Text('Hẹn giờ'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size.fromHeight(40),
                          side: BorderSide(color: Colors.orange.shade400),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // HÀM BỔ TRỢ AN TOÀN TRUY XUẤT VALUE VÀ KEY
  // ═══════════════════════════════════════════════════════════════════════════
  dynamic _getSlaveValue(AppProvider provider, DeviceConfig device, String realSlaveName, String fieldName) {
    for (final node in device.nodes) {
      if (node.nodeName == fieldName) {
        final val = provider.getValue(node.key);
        if (val != null) return val;
      }
    }
    final val1 = provider.getValue('$realSlaveName.$fieldName');
    if (val1 != null) return val1;
    final val2 = provider.getValue('${device.slaveName}.$fieldName');
    if (val2 != null) return val2;
    final val3 = provider.getValue('Slave_Phong3.$fieldName');
    if (val3 != null) return val3;
    return provider.getValue('${device.id}.$fieldName');
  }

  String _getNodeKey(DeviceConfig device, String realSlaveName, String fieldName) {
    for (final node in device.nodes) {
      if (node.nodeName == fieldName) return node.key;
    }
    return '$realSlaveName.$fieldName';
  }

  void _showWriteDialog(BuildContext context, AppProvider provider, DeviceConfig device, NodeConfig node) {
    final currentValueRaw = provider.getValue(node.key);
    final name = node.nodeName.toLowerCase();
    final unit = node.unit.toLowerCase();

    final bool isGasNode = name.contains('gas') || unit.contains('adc');
    final bool isCurrentNode = name.contains('current') || unit == 'a';
    final bool isTempNode = name.contains('temp') || unit.contains('°c') || unit == 'c';
    final bool isHumNode = name.contains('hum') || unit.contains('%');

    double minSlider;
    double maxSlider;
    double maxEffective;
    double step;
    double fallbackVal;

    if (isGasNode) {
      minSlider = 100.0;
      maxSlider = 4100.0;
      maxEffective = 4095.0;
      step = 50.0;
      fallbackVal = 2000.0;
    } else if (isCurrentNode) {
      minSlider = 0.0;
      maxSlider = 30.0;
      maxEffective = 30.0;
      step = 0.5;
      fallbackVal = 5.0;
    } else if (isTempNode) {
      minSlider = 10.0;
      maxSlider = 80.0;
      maxEffective = 80.0;
      step = 0.5;
      fallbackVal = 35.0;
    } else if (isHumNode) {
      minSlider = 20.0;
      maxSlider = 100.0;
      maxEffective = 99.0;
      step = 1.0;
      fallbackVal = 75.0;
    } else {
      fallbackVal = 0.0;
      step = node.decimals == 0 ? 1.0 : 0.5;
      final double base = double.tryParse(currentValueRaw?.toString() ?? '') ?? fallbackVal;
      minSlider = (base - 50.0).clamp(0.0, 9950.0);
      maxSlider = (base + 50.0).clamp(minSlider + 10.0, 10000.0);
      maxEffective = maxSlider;
    }

    double initialVal = double.tryParse(currentValueRaw?.toString() ?? '') ?? fallbackVal;
    if (initialVal < minSlider) {
      minSlider = (initialVal - 10.0).clamp(0.0, initialVal);
    }
    if (initialVal > maxSlider) {
      maxSlider = initialVal + 10.0;
      maxEffective = maxSlider;
    }

    showDialog(
      context: context,
      builder: (context) {
        double tempValue = initialVal;
        final controller = TextEditingController(text: tempValue.toStringAsFixed(node.decimals));

        return StatefulBuilder(
          builder: (context, setState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(color: Colors.blue.shade50, borderRadius: BorderRadius.circular(10)),
                    child: Icon(Icons.tune, color: Colors.blue.shade700, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      node.label,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ],
              ),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // Khung hiển thị số to, thiết kế Premium
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.symmetric(vertical: 24, horizontal: 16),
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [Colors.blue.shade50, Colors.blue.shade100.withOpacity(0.3)],
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                      ),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: Colors.blue.shade100.withOpacity(0.7)),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.blue.shade100.withOpacity(0.2),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                      children: [
                        // Nút giảm (-) dạng tròn Solid cực đẹp
                        Material(
                          color: Colors.blue.shade100,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              setState(() {
                                tempValue = (tempValue - step).clamp(minSlider, maxEffective);
                                if (isGasNode || node.decimals == 0) {
                                  tempValue = tempValue.roundToDouble();
                                }
                                controller.text = tempValue.toStringAsFixed(node.decimals);
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Icon(Icons.remove, size: 26, color: Colors.blue),
                            ),
                          ),
                        ),
                        // Giá trị trung tâm
                        Text(
                          '${tempValue.toStringAsFixed(node.decimals)} ${node.unit}'.trim(),
                          style: TextStyle(
                            fontSize: 30,
                            fontWeight: FontWeight.bold,
                            color: Colors.blue.shade900,
                            letterSpacing: 0.5,
                          ),
                        ),
                        // Nút tăng (+) dạng tròn Solid cực đẹp
                        Material(
                          color: Colors.blue.shade100,
                          shape: const CircleBorder(),
                          child: InkWell(
                            customBorder: const CircleBorder(),
                            onTap: () {
                              setState(() {
                                tempValue = (tempValue + step).clamp(minSlider, maxEffective);
                                if (isGasNode || node.decimals == 0) {
                                  tempValue = tempValue.roundToDouble();
                                }
                                controller.text = tempValue.toStringAsFixed(node.decimals);
                              });
                            },
                            child: const Padding(
                              padding: EdgeInsets.all(10),
                              child: Icon(Icons.add, size: 26, color: Colors.blue),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 24),
                  // Thanh Slider kéo mượt mà
                  Slider(
                    value: tempValue.clamp(minSlider, maxSlider),
                    min: minSlider,
                    max: maxSlider,
                    divisions: ((maxSlider - minSlider) / step).round().clamp(1, 1000),
                    activeColor: Colors.blue.shade600,
                    inactiveColor: Colors.blue.shade100,
                    onChanged: (val) {
                      setState(() {
                        tempValue = val.clamp(minSlider, maxEffective);
                        if (isGasNode || node.decimals == 0) {
                          tempValue = tempValue.roundToDouble();
                        }
                        controller.text = tempValue.toStringAsFixed(node.decimals);
                      });
                    },
                  ),
                  const SizedBox(height: 16),
                  // Ô nhập tay nhỏ gọn được căn giữa đẹp mắt
                  Text(
                    'Hoặc nhập số thủ công',
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: 140,
                    child: TextField(
                      controller: controller,
                      keyboardType: const TextInputType.numberWithOptions(decimal: true),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                      decoration: InputDecoration(
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10, horizontal: 12),
                        filled: true,
                        fillColor: Colors.grey.shade50,
                      ),
                      onChanged: (text) {
                        final val = double.tryParse(text);
                        if (val != null) {
                          setState(() {
                            tempValue = val.clamp(minSlider, maxEffective);
                          });
                        }
                      },
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    double finalVal = double.tryParse(controller.text) ?? tempValue;
                    if (isGasNode) {
                      finalVal = finalVal.clamp(0.0, 4095.0);
                    } else if (isHumNode) {
                      finalVal = finalVal.clamp(0.0, 99.0);
                    }
                    final dynamic valueToSend = (isGasNode || node.decimals == 0)
                        ? finalVal.round()
                        : double.parse(finalVal.toStringAsFixed(node.decimals));
                    provider.writeNode(device.topicSub, node.nodeName, node.key, valueToSend);
                    Navigator.pop(context);
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Row(
                          children: [
                            const Icon(Icons.check_circle, color: Colors.white),
                            const SizedBox(width: 8),
                            Text('Đã gửi lệnh ghi: ${node.nodeName} = $valueToSend'),
                          ],
                        ),
                        backgroundColor: Colors.green,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                      ),
                    );
                  },
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('Ghi dữ liệu'),
                  style: ElevatedButton.styleFrom(
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }
}

