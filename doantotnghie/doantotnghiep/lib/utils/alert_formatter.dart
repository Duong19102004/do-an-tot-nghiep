import '../models/node_config.dart';

enum AlertCategory {
  fire,
  current,
  temperature,
  humidity,
  gas,
  pressure,
  water,
  generic,
}

class FormattedAlert {
  final AlertCategory category;
  final String notificationTitle;
  final String cardTitle;
  final String roomDisplay;
  final String nodeName;
  final String nodeDisplay;
  final String? measuredDisplay;
  final String? thresholdDisplay;
  final String? customMessage;
  final bool isCritical;
  final String notificationBody;

  const FormattedAlert({
    required this.category,
    required this.notificationTitle,
    required this.cardTitle,
    required this.roomDisplay,
    required this.nodeName,
    required this.nodeDisplay,
    required this.measuredDisplay,
    required this.thresholdDisplay,
    required this.customMessage,
    required this.isCritical,
    required this.notificationBody,
  });
}

class AlertFormatter {
  static FormattedAlert format(
    Map<String, dynamic> alert, {
    List<DeviceConfig> devices = const [],
  }) {
    final rawAlarm = (alert['alarm'] ?? '').toString().trim();
    final lowerAlarm = rawAlarm.toLowerCase();
    final roomRaw = (alert['room'] ?? '').toString().trim();
    final slaveRaw = (alert['slave'] ?? '').toString().trim();
    final nodeName = (alert['node'] ?? '').toString().trim();
    final levelRaw = (alert['level'] ?? '').toString().trim().toUpperCase();
    final rawValue = alert['value'];
    final rawThreshold = alert['threshold'];
    final rawMsg = alert['desc'] ?? alert['msg'] ?? alert['message'];
    final customMessage =
        rawMsg != null && rawMsg.toString().trim().isNotEmpty ? rawMsg.toString().trim() : null;

    final AlertCategory category;
    final String notificationTitle;
    final String cardTitle;

    if (lowerAlarm.contains('fire') || lowerAlarm.contains('smoke')) {
      category = AlertCategory.fire;
      notificationTitle = '🚨 BÁO ĐỘNG CHÁY / KHÓI KHẨN CẤP!';
      cardTitle = '🚨 BÁO ĐỘNG CHÁY / KHÓI';
    } else if (lowerAlarm.contains('current')) {
      category = AlertCategory.current;
      notificationTitle = '⚡ CẢNH BÁO QUÁ TẢI DÒNG ĐIỆN!';
      cardTitle = '⚡ QUÁ TẢI DÒNG ĐIỆN';
    } else if (lowerAlarm.contains('over_temp') ||
        lowerAlarm.contains('high_temp') ||
        lowerAlarm.contains('temp')) {
      category = AlertCategory.temperature;
      notificationTitle = '🔥 CẢNH BÁO QUÁ NHIỆT ĐỘ!';
      cardTitle = '🔥 QUÁ NHIỆT ĐỘ MÔI TRƯỜNG';
    } else if (lowerAlarm.contains('humidity') || lowerAlarm.contains('hum')) {
      category = AlertCategory.humidity;
      notificationTitle = '💧 CẢNH BÁO ĐỘ ẨM VƯỢT NGƯỠNG!';
      cardTitle = '💧 CẢNH BÁO ĐỘ ẨM CAO';
    } else if (lowerAlarm.contains('gas')) {
      category = AlertCategory.gas;
      notificationTitle = '☣️ CẢNH BÁO RÒ RỈ KHÍ GAS!';
      cardTitle = '☣️ CẢNH BÁO KHÍ GAS NGUY HIỂM';
    } else if (lowerAlarm.contains('press')) {
      category = AlertCategory.pressure;
      notificationTitle = '⚠️ CẢNH BÁO ÁP SUẤT BẤT THƯỜNG!';
      cardTitle = '⚠️ ÁP SUẤT BẤT THƯỜNG';
    } else if (lowerAlarm.contains('water') || lowerAlarm.contains('leak')) {
      category = AlertCategory.water;
      notificationTitle = '🌊 CẢNH BÁO RÒ RỈ / NGẬP NƯỚC!';
      cardTitle = '🌊 RÒ RỈ / NGẬP NƯỚC';
    } else if (rawAlarm.isNotEmpty && rawAlarm != 'ALERT') {
      category = AlertCategory.generic;
      final formatted = '⚠️ ${rawAlarm.replaceAll('_', ' ').toUpperCase()}';
      notificationTitle = formatted;
      cardTitle = formatted;
    } else {
      category = AlertCategory.generic;
      notificationTitle = '⚠️ CẢNH BÁO HỆ THỐNG';
      cardTitle = 'CẢNH BÁO HỆ THỐNG';
    }

    final matchedDevice = _matchDevice(devices, slaveRaw, roomRaw, nodeName);
    final roomDisplay = _resolveRoomDisplay(matchedDevice, roomRaw, slaveRaw);
    final matchedNode = _matchNode(devices, matchedDevice, nodeName);

    final nodeDisplay = (matchedNode != null && matchedNode.label.isNotEmpty)
        ? matchedNode.label
        : nodeName;
    final unit = _resolveUnit(matchedNode, nodeName, category);
    final decimals = matchedNode?.decimals ?? (unit == 'ADC' ? 0 : 1);

    final measuredDisplay = _formatMetric(rawValue, unit, decimals);
    final thresholdDisplay = _formatMetric(rawThreshold, unit, decimals);
    final isCritical = levelRaw == 'CRITICAL' || category == AlertCategory.fire;

    final String notificationBody;
    if (customMessage != null) {
      if (measuredDisplay != null) {
        final threshPart = thresholdDisplay != null ? ' / Ngưỡng: $thresholdDisplay' : '';
        notificationBody = '$customMessage (Đo: $measuredDisplay$threshPart)';
      } else {
        notificationBody = customMessage;
      }
    } else {
      final parts = <String>[];
      if (roomDisplay.isNotEmpty) parts.add('Tại: $roomDisplay');
      if (nodeDisplay.isNotEmpty) parts.add(nodeDisplay);
      if (measuredDisplay != null) {
        parts.add(
          thresholdDisplay != null
              ? 'Đo: $measuredDisplay (Ngưỡng: $thresholdDisplay)'
              : 'Đo: $measuredDisplay',
        );
      }
      var body = parts.isNotEmpty ? parts.join(' | ') : 'Có cảnh báo từ hệ thống thiết bị!';
      if (isCritical && parts.isNotEmpty) {
        body += ' [Khẩn cấp]';
      }
      notificationBody = body;
    }

    return FormattedAlert(
      category: category,
      notificationTitle: notificationTitle,
      cardTitle: cardTitle,
      roomDisplay: roomDisplay,
      nodeName: nodeName,
      nodeDisplay: nodeDisplay,
      measuredDisplay: measuredDisplay,
      thresholdDisplay: thresholdDisplay,
      customMessage: customMessage,
      isCritical: isCritical,
      notificationBody: notificationBody,
    );
  }

  static DeviceConfig? _matchDevice(
    List<DeviceConfig> devices,
    String slaveRaw,
    String roomRaw,
    String nodeName,
  ) {
    if (devices.isEmpty) return null;

    if (slaveRaw.isNotEmpty) {
      for (final d in devices) {
        if (d.slaveName == slaveRaw) return d;
      }
    }
    if (roomRaw.isNotEmpty) {
      for (final d in devices) {
        if (d.slaveName == roomRaw || d.id == roomRaw) return d;
      }
      for (final d in devices) {
        if (roomRaw == 'TuDien_P1' &&
            (d.id == 'slave_1' || d.slaveName.contains('Phong1'))) {
          return d;
        }
        if (roomRaw == 'Xuong_P2' &&
            (d.id == 'slave_2' || d.slaveName.contains('Phong2'))) {
          return d;
        }
        if (roomRaw == 'Kho_P3' &&
            (d.id == 'slave_3' || d.slaveName.contains('Phong3'))) {
          return d;
        }
      }
    }
    if (nodeName.isNotEmpty) {
      for (final d in devices) {
        if (d.nodes.any((n) => n.nodeName == nodeName)) return d;
      }
    }
    return null;
  }

  static String _resolveRoomDisplay(
    DeviceConfig? device,
    String roomRaw,
    String slaveRaw,
  ) {
    if (device != null && device.label.isNotEmpty) {
      return device.label;
    }
    if (roomRaw == 'TuDien_P1') return 'Phòng 1: Tủ Điện Tổng';
    if (roomRaw == 'Xuong_P2') return 'Phòng 2: Phân Xưởng Sản Xuất';
    if (roomRaw == 'Kho_P3') return 'Phòng 3: Kho Hàng Vật Tư';
    if (roomRaw.isNotEmpty) return roomRaw.replaceAll('_', ' ');
    if (slaveRaw.isNotEmpty) return slaveRaw.replaceAll('_', ' ');
    return '';
  }

  static NodeConfig? _matchNode(
    List<DeviceConfig> devices,
    DeviceConfig? matchedDevice,
    String nodeName,
  ) {
    if (nodeName.isEmpty) return null;
    if (matchedDevice != null) {
      for (final n in matchedDevice.nodes) {
        if (n.nodeName == nodeName) return n;
      }
    }
    for (final d in devices) {
      for (final n in d.nodes) {
        if (n.nodeName == nodeName) return n;
      }
    }
    return null;
  }

  static String _resolveUnit(
    NodeConfig? node,
    String nodeName,
    AlertCategory category,
  ) {
    if (node != null && node.unit.isNotEmpty) {
      return node.unit;
    }
    final lower = nodeName.toLowerCase();
    if (lower.contains('curr') || lower.contains('amp')) return 'A';
    if (lower.contains('temp')) return '°C';
    if (lower.contains('hum')) return '%';
    if (lower.contains('gas') || lower.contains('smoke')) return 'ADC';
    if (lower.contains('press')) return 'bar';

    switch (category) {
      case AlertCategory.current:
        return 'A';
      case AlertCategory.temperature:
        return '°C';
      case AlertCategory.humidity:
        return '%';
      case AlertCategory.gas:
      case AlertCategory.fire:
        return 'ADC';
      case AlertCategory.pressure:
        return 'bar';
      case AlertCategory.water:
      case AlertCategory.generic:
        return '';
    }
  }

  static String? _formatMetric(dynamic raw, String unit, int decimals) {
    if (raw == null) return null;
    final parsed = raw is num ? raw.toDouble() : double.tryParse(raw.toString().trim());
    if (parsed == null) {
      final text = raw.toString().trim();
      if (text.isEmpty) return null;
      return unit.isNotEmpty ? '$text $unit' : text;
    }
    final String numStr;
    if (decimals <= 0 || (unit == 'ADC' && parsed == parsed.roundToDouble())) {
      numStr = parsed.round().toString();
    } else {
      numStr = parsed.toStringAsFixed(decimals);
    }
    return unit.isNotEmpty ? '$numStr $unit' : numStr;
  }
}
