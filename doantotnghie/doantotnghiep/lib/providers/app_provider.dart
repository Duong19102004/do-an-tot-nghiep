import 'dart:async';
import 'dart:convert';
import 'package:flutter/widgets.dart';
import 'package:flutter_background_service/flutter_background_service.dart';
import '../models/mqtt_config.dart';
import '../models/node_config.dart';
import '../models/schedule_model.dart';
import '../services/mqtt_service.dart';
import '../services/storage_service.dart';
import '../services/notification_service.dart';
import '../utils/alert_formatter.dart';

class AppProvider with ChangeNotifier, WidgetsBindingObserver {
  final MqttService _mqttService = MqttService();
  final StorageService _storage = StorageService();

  MqttConfig _mqttConfig = MqttConfig();
  List<DeviceConfig> _devices = [];
  Map<String, dynamic> _liveValues = {};
  List<Map<String, dynamic>> _alerts = [];
  List<ScheduleRule> _schedules = [];
  DateTime _lastConfigRequested = DateTime.fromMillisecondsSinceEpoch(0);
  final Map<String, bool> _writingNodes = {};
  final Map<String, dynamic> _optimisticValues = {};
  final Map<String, DateTime> _optimisticLockExpiry = {};
  final Map<String, DateTime> _lastTelemetryTime = {};
  Timer? _heartbeatTimer;

  MqttConfig get mqttConfig => _mqttConfig;
  List<DeviceConfig> get devices => _devices;
  Map<String, dynamic> get liveValues => _liveValues;
  List<Map<String, dynamic>> get alerts => _alerts;
  List<ScheduleRule> get schedules => _schedules;
  bool get isConnected => _mqttService.isConnected;

  bool isNodeWriting(String key) => _writingNodes[key] ?? false;

  AppProvider() {
    _init();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    print('[APP] Lifecycle state changed: $state');
    if (state == AppLifecycleState.resumed) {
      if (!_mqttService.isConnected && _mqttConfig.broker.isNotEmpty) {
        print('[APP] App resumed to foreground, MQTT disconnected. Reconnecting...');
        connectMqtt();
      }
    }
  }

  Future<void> _init() async {
    // 1. Load cấu hình MQTT & Thiết bị từ Storage trước
    final config = await _storage.loadMqttConfig();
    if (config != null) {
      _mqttConfig = config;
    }

    _devices = await _storage.loadDevices();
    // Dọn dẹp card cũ tạo lỗi từ phiên bản trước
    final cleaned = _devices.where((d) {
      final isLegacy = d.id.startsWith('slave_') && !RegExp(r'^slave_\d+$').hasMatch(d.id);
      return !isLegacy;
    }).toList();
    if (cleaned.length != _devices.length) {
      _devices = cleaned;
    }
    // Sửa tên mặc định "Tên 1", "Tên 2" thành tên Slave thân thiện
    for (final dev in _devices) {
      if (dev.label.startsWith('Tên ') && dev.slaveName.isNotEmpty) {
        dev.label = dev.slaveName.replaceAll('_', ' ');
      }
    }
    await _storage.saveDevices(_devices);

    // Load các giá trị đo và trạng thái online/offline đã lưu từ phiên bản trước
    _liveValues = await _storage.loadLiveValues();

    // DỌN DẸP CACHE KHỞI ĐỘNG:
    // Chỉ giữ lại live values của những slave thực sự nằm trong _devices
    final currentDeviceSlaves = _devices.map((d) => d.slaveName).where((s) => s.isNotEmpty).toSet();
    if (currentDeviceSlaves.isNotEmpty) {
      _liveValues.removeWhere((k, v) {
        final parts = k.split('.');
        if (parts.length >= 2) {
          return !currentDeviceSlaves.contains(parts[0]);
        }
        return false;
      });
      await _storage.saveLiveValues(_liveValues);
    }

    _mqttService.setInitialValues(_liveValues);
    // Chỉ chạy auto discover nếu danh sách thiết bị hoàn toàn trống
    if (_devices.isEmpty && _liveValues.isNotEmpty) {
      _autoDiscoverFromTelemetry(_liveValues);
    }
    // Load lịch sử cảnh báo đã lưu (bao gồm alert nhận từ background service khi app bị kill)
    _alerts = await _storage.loadAlerts();
    notifyListeners();

    // 2. Khởi tạo Heartbeat Watchdog: định kỳ 3 giây kiểm tra nếu Gateway mất nguồn (> 12s không có tin mới -> chuyển Offline)
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 3), (_) {
      final now = DateTime.now();
      bool hasChanged = false;
      for (final dev in _devices) {
        final lastTime = _lastTelemetryTime[dev.slaveName];
        if (lastTime != null && now.difference(lastTime).inSeconds > 12) {
          final statusKey = '${dev.slaveName}._status';
          if (_liveValues[statusKey] != 'disconnected') {
            _liveValues[statusKey] = 'disconnected';
            hasChanged = true;
          }
        }
      }
      if (hasChanged) {
        notifyListeners();
      }
    });

    // 3. Đăng ký lắng nghe toàn bộ MQTT streams TRƯỚC khi kết nối để tránh mất bản tin khởi động
    _mqttService.valueStream.listen((values) {
      final now = DateTime.now();

      // Ghi nhận timestamp nhận tin gần nhất cho từng slave
      for (final key in values.keys) {
        final parts = key.split('.');
        if (parts.length >= 2) {
          _lastTelemetryTime[parts[0]] = now;
        }
      }

      final merged = Map<String, dynamic>.from(values);
      _optimisticLockExpiry.removeWhere((k, exp) => now.isAfter(exp));
      for (final entry in _optimisticValues.entries) {
        if (_optimisticLockExpiry.containsKey(entry.key)) {
          merged[entry.key] = entry.value;
        }
      }
      _liveValues = merged;
      _storage.saveLiveValues(_liveValues);
      _autoDiscoverFromTelemetry(_liveValues);
      _checkConfigSyncState(_liveValues);
      notifyListeners();
    });

    _mqttService.writeFeedbackStream.listen((feedback) {
      final nodeName = feedback['node']?.toString() ?? '';
      final slaveName = feedback['slave']?.toString() ?? '';
      final status = feedback['status']?.toString() ?? '';
      final rawValue = feedback['value'];
      if (nodeName.isNotEmpty) {
        final keysToStop = <String>[];
        if (slaveName.isNotEmpty) {
          final exactKey = '$slaveName.$nodeName';
          if (_writingNodes.containsKey(exactKey) || _liveValues.containsKey(exactKey)) {
            keysToStop.add(exactKey);
          }
        } else {
          final allKeys = <String>{..._writingNodes.keys, ..._liveValues.keys};
          for (final key in allKeys) {
            final parts = key.split('.');
            if (parts.length >= 2 && parts.sublist(1).join('.') == nodeName) {
              keysToStop.add(key);
            }
          }
        }
        for (final key in keysToStop) {
          _writingNodes[key] = false;
          if (status == 'success' && rawValue != null) {
            _liveValues[key] = rawValue;
            _optimisticValues[key] = rawValue;
            _optimisticLockExpiry[key] = DateTime.now().add(const Duration(milliseconds: 2500));
          } else if (status == 'fail') {
            _optimisticLockExpiry.remove(key);
            _optimisticValues.remove(key);
          }
        }
        notifyListeners();
      }
    });

    _mqttService.scheduleStream.listen((list) {
      _schedules = list;
      notifyListeners();
    });

    _mqttService.configStream.listen((configJson) {
      _handleConfigSync(configJson);
    });

    _mqttService.alertStream.listen((alert) {
      _alerts.insert(0, {
        ...alert,
        'time': DateTime.now().toString(),
      });
      if (_alerts.length > 50) _alerts.removeLast(); // giữ tối đa 50
      _storage.saveAlerts(_alerts); // Lưu lịch sử cảnh báo
      notifyListeners();

      final formatted = AlertFormatter.format(alert, devices: _devices);
      NotificationService().showAlert(
        title: formatted.notificationTitle,
        body: formatted.notificationBody,
      );
    });

    // 3. Tiến hành kết nối MQTT & tự động yêu cầu config khi kết nối thành công
    if (_mqttConfig.broker.isNotEmpty) {
      print('[APP] Auto-connecting to MQTT...');
      connectMqtt();
    }
  }

  // Kết nối MQTT
  Future<bool> connectMqtt() async {
    final success = await _mqttService.connect(_mqttConfig);
    if (success) {
      // Yêu cầu ESP32 gửi lại config ngay khi kết nối
      requestConfig();
    }
    notifyListeners();
    return success;
  }

  // Ngắt kết nối
  Future<void> disconnectMqtt() async {
    await _mqttService.disconnect();
    notifyListeners();
  }

  // Lưu MQTT config + thông báo background service reconnect
  Future<void> saveMqttConfig(MqttConfig config) async {
    _mqttConfig = config;
    await _storage.saveMqttConfig(config);
    notifyListeners();
    
    // Gửi lệnh updateConfig để background service reconnect với config mới
    final bgService = FlutterBackgroundService();
    bgService.invoke('updateConfig');
  }

  // Thêm device
  Future<void> addDevice(DeviceConfig device) async {
    _devices.add(device);
    await _storage.saveDevices(_devices);
    notifyListeners();
  }

  // Xóa device triệt để (xóa cả cache live values và cache MQTT)
  Future<void> removeDevice(String deviceId) async {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index >= 0) {
      final dev = _devices[index];
      final slaveName = dev.slaveName;
      if (slaveName.isNotEmpty) {
        _liveValues.removeWhere((k, v) => k.startsWith('$slaveName.'));
        _mqttService.removeSlave(slaveName);
      }
      _liveValues.removeWhere((k, v) => k.startsWith('${dev.id}.'));
      _devices.removeAt(index);
      await _storage.saveDevices(_devices);
      await _storage.saveLiveValues(_liveValues);
      notifyListeners();
      print('[APP] 🗑️ Đã xóa thiết bị: $deviceId ($slaveName)');
    }
  }

  // Xóa 1 node khỏi device
  Future<void> removeNode(String deviceId, String nodeKey) async {
    final index = _devices.indexWhere((d) => d.id == deviceId);
    if (index >= 0) {
      final dev = _devices[index];
      final updatedNodes = dev.nodes.where((n) => n.key != nodeKey).toList();
      _devices[index] = DeviceConfig(
        id: dev.id,
        slaveName: dev.slaveName,
        label: dev.label,
        topicPub: dev.topicPub,
        topicSub: dev.topicSub,
        nodes: updatedNodes,
      );
      await _storage.saveDevices(_devices);
      notifyListeners();
    }
  }

  // Dọn dẹp các node offline và các device ảo không còn tồn tại trên Gateway
  Future<void> cleanOfflineNodes() async {
    bool changed = false;

    // 1. Xóa các device không còn trực tuyến và không hề có dữ liệu
    final activeDevices = _devices.where((dev) {
      if (dev.slaveName == 'Slave_Phong3' || dev.id == 'slave_3' ||
          dev.slaveName == 'Slave_Phong2' || dev.id == 'slave_2' ||
          dev.slaveName == 'Slave_Phong1' || dev.id == 'slave_1') return true;
      final isOnline = isSlaveOnline(dev.slaveName);
      final hasData = _liveValues.keys.any((k) => k.startsWith('${dev.slaveName}.'));
      if (!isOnline && !hasData) {
        _liveValues.removeWhere((k, v) => k.startsWith('${dev.slaveName}.'));
        _mqttService.removeSlave(dev.slaveName);
        changed = true;
        return false;
      }
      return true;
    }).toList();

    if (activeDevices.length != _devices.length) {
      _devices = activeDevices;
    }

    // 2. Dọn node offline của các slave đang online
    for (int i = 0; i < _devices.length; i++) {
      final dev = _devices[i];
      if (isSlaveOnline(dev.slaveName)) {
        final activeNodes = dev.nodes.where((n) => _liveValues[n.key] != null).toList();
        if (activeNodes.length != dev.nodes.length && activeNodes.isNotEmpty) {
          _devices[i] = DeviceConfig(
            id: dev.id,
            slaveName: dev.slaveName,
            label: dev.label,
            topicPub: dev.topicPub,
            topicSub: dev.topicSub,
            nodes: activeNodes,
          );
          changed = true;
        }
      }
    }

    if (changed) {
      await _storage.saveDevices(_devices);
      await _storage.saveLiveValues(_liveValues);
      notifyListeners();
    }
  }

  // Cập nhật device
  Future<void> updateDevice(DeviceConfig device) async {
    final index = _devices.indexWhere((d) => d.id == device.id);
    if (index >= 0) {
      _devices[index] = device;
      await _storage.saveDevices(_devices);
      notifyListeners();
    }
  }

  // Ghi giá trị xuống gateway với trạng thái loading & khóa lạc quan (Optimistic Lock)
  Future<void> writeNode(String topicSub, String nodeName, String nodeKey, dynamic value) async {
    _writingNodes[nodeKey] = true;
    _optimisticValues[nodeKey] = value;
    _optimisticLockExpiry[nodeKey] = DateTime.now().add(const Duration(milliseconds: 4500));
    notifyListeners();

    // Thiết lập timeout an toàn sau 5 giây (nếu feedback về sớm sẽ tự tắt ngay)
    Future.delayed(const Duration(seconds: 5), () {
      if (_writingNodes[nodeKey] == true) {
        _writingNodes[nodeKey] = false;
        notifyListeners();
      }
    });

    final dotIdx = nodeKey.indexOf('.');
    final slaveName = dotIdx > 0 ? nodeKey.substring(0, dotIdx) : null;
    await _mqttService.writeNode(topicSub, nodeName, value, slaveName: slaveName);
  }

  // Lấy giá trị của 1 node (ưu tiên giá trị optimistic đang bị lock)
  dynamic getValue(String key) {
    final expiry = _optimisticLockExpiry[key];
    if (expiry != null && DateTime.now().isBefore(expiry)) {
      return _optimisticValues[key];
    }
    return _liveValues[key];
  }

  // Kiểm tra slave online (dựa trên status và thời gian nhận telemetry gần nhất từ Gateway)
  bool isSlaveOnline(String slaveName) {
    final lastTime = _lastTelemetryTime[slaveName];
    if (lastTime == null) return false;
    // Nếu quá 12s không nhận được bất kỳ tin đo nào từ Gateway (ví dụ: rút nguồn Gateway) -> coi như Offline
    if (DateTime.now().difference(lastTime).inSeconds > 12) {
      return false;
    }
    final status = _liveValues['$slaveName._status'];
    return status == 'connected';
  }

  // Xóa alert
  void clearAlerts() {
    _alerts.clear();
    _storage.saveAlerts(_alerts);
    notifyListeners();
  }

  // Yêu cầu ESP32 gửi lại danh sách lịch hiện tại
  Future<void> requestSchedules(String topicSub) async {
    final topicSchedSub = '$topicSub/schedule';
    await _mqttService.publishRaw(topicSchedSub, '{"cmd":"get"}');
  }

  // Lưu lịch hẹn giờ
  Future<void> saveSchedules(String topicSub, List<ScheduleRule> list) async {
    final topicSchedSub = '$topicSub/schedule';
    final payload = jsonEncode({
      'schedules': list.map((s) => s.toMap()).toList(),
    });
    await _mqttService.publishRaw(topicSchedSub, payload);
    _schedules = list;
    notifyListeners();
  }

  // Yêu cầu ESP32 gửi lại cấu hình Slave/Node hiện tại
  void requestConfig() {
    final topicConfigSub = '${_mqttConfig.topicSub}/config';
    _mqttService.publishRaw(topicConfigSub, '{"cmd":"get"}');
    print('[APP] Requested config from ESP32');
  }

  // ── AUTO-DISCOVERY: Tự động tạo Card và Node từ dữ liệu đo Telemetry ───────
  void _autoDiscoverFromTelemetry(Map<String, dynamic> values) {
    if (values.isEmpty) return;

    bool changed = false;
    final Map<String, Map<String, dynamic>> discoveredSlaves = {};

    values.forEach((key, val) {
      final parts = key.split('.');
      if (parts.length >= 2) {
        final slaveName = parts[0];
        final field = parts.sublist(1).join('.');
        if (slaveName.isNotEmpty) {
          discoveredSlaves.putIfAbsent(slaveName, () => {})[field] = val;
        }
      }
    });

    for (final entry in discoveredSlaves.entries) {
      final slaveName = entry.key;
      final fields = entry.value;

      final isSlave3 = slaveName == 'Slave_Phong3' || slaveName.contains('Phong3') || slaveName == 'slave_3';
      final isSlave2 = slaveName == 'Slave_Phong2' || slaveName.contains('Phong2') || slaveName == 'slave_2';
      final isSlave1 = slaveName == 'Slave_Phong1' || slaveName.contains('Phong1') || slaveName == 'slave_1';

      // Tìm device đã có
      DeviceConfig? device;
      for (final d in _devices) {
        if (d.slaveName == slaveName ||
            (isSlave3 && (d.id == 'slave_3' || d.slaveName.contains('Phong3'))) ||
            (isSlave2 && (d.id == 'slave_2' || d.slaveName.contains('Phong2'))) ||
            (isSlave1 && (d.id == 'slave_1' || d.slaveName.contains('Phong1')))) {
          device = d;
          break;
        }
      }

      if (device == null) {
        // Tạo device mới tự động với nhãn chuẩn
        int nextNum = 1;
        final existingIds = _devices.map((d) => d.id).toSet();
        while (existingIds.contains('slave_$nextNum')) {
          nextNum++;
        }
        final String assignedId = isSlave3 ? 'slave_3' : (isSlave2 ? 'slave_2' : (isSlave1 ? 'slave_1' : 'slave_$nextNum'));
        final String assignedLabel = isSlave3
            ? 'Phòng 3: Kho Hàng Hóa'
            : (isSlave2 ? 'Phòng 2: Phân Xưởng Sản Xuất' : (isSlave1 ? 'Phòng 1: Tủ Điện Trung Tâm' : slaveName.replaceAll('_', ' ')));
        final newDev = DeviceConfig(
          id: assignedId,
          slaveName: slaveName,
          label: assignedLabel,
          topicPub: _mqttConfig.topicPub,
          topicSub: _mqttConfig.topicSub,
          nodes: [],
        );
        _devices.add(newDev);
        device = newDev;
        changed = true;
      } else if (isSlave3 && (device.label.startsWith('Tên ') || device.label == slaveName.replaceAll('_', ' ') || device.label == 'Slave Phong3')) {
        device.label = 'Phòng 3: Kho Hàng Hóa';
        changed = true;
      } else if (isSlave2 && (device.label.startsWith('Tên ') || device.label == slaveName.replaceAll('_', ' ') || device.label == 'Slave Phong2')) {
        device.label = 'Phòng 2: Phân Xưởng Sản Xuất';
        changed = true;
      } else if (isSlave1 && (device.label.startsWith('Tên ') || device.label == slaveName.replaceAll('_', ' ') || device.label == 'Slave Phong1')) {
        device.label = 'Phòng 1: Tủ Điện Trung Tâm';
        changed = true;
      }

      // Duyệt qua các nodes của slave này
      final existingNodeNames = device.nodes.map((n) => n.nodeName).toSet();
      for (final fieldEntry in fields.entries) {
        final fieldName = fieldEntry.key;
        final val = fieldEntry.value;
        if (fieldName == '_status') continue;

        if (!existingNodeNames.contains(fieldName)) {
          // Xử lý Schema chuyên biệt cho Slave 3 (Kho Hàng Hóa)
          if (isSlave3) {
            if (fieldName == 'Coil_2') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Máy hút ẩm kho (Relay 3)',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.toggle,
                writable: true,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Buzzer_2') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Còi báo động sự cố',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false, // Luôn khóa không cho gõ nhập số
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Temperature2') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Nhiệt độ kho',
                unit: '°C',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Humidity2') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Độ ẩm bảo quản',
                unit: '%',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Gas_2') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Khói Gas MQ-2',
                unit: 'ADC',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            }
          }

          // Xử lý Schema chuyên biệt cho Slave 2 (Phân Xưởng Sản Xuất)
          if (isSlave2) {
            if (fieldName == 'Coil_1') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Quạt làm mát xưởng (Relay 2)',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.toggle,
                writable: true,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Buzzer_1') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Còi báo động sự cố',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Temperature1') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Nhiệt độ xưởng',
                unit: '°C',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Humidity1') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Độ ẩm phân xưởng',
                unit: '%',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Gas_1') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Khí Gas & Khói xưởng',
                unit: 'ADC',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            }
          }

          // Xử lý Schema chuyên biệt cho Slave 1 (Tủ Điện Trung Tâm)
          if (isSlave1) {
            if (fieldName == 'Coil_0') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Quạt tản nhiệt tủ điện (Relay 1)',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.toggle,
                writable: true,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Buzzer_0') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Còi báo động sự cố',
                unit: '',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Current') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Dòng điện tải ACS712',
                unit: 'A',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Temperature') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Nhiệt độ tủ DHT11',
                unit: '°C',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Humidity') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Độ ẩm khoang tủ DHT11',
                unit: '%',
                decimals: 1,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            } else if (fieldName == 'Gas_0') {
              device.nodes.add(NodeConfig(
                slaveName: slaveName,
                nodeName: fieldName,
                label: 'Khói Gas MQ-2 tủ điện',
                unit: 'ADC',
                decimals: 0,
                widgetType: WidgetType.text,
                writable: false,
              ));
              changed = true;
              continue;
            }
          }

          final lower = fieldName.toLowerCase();
          final isBinary = (val == 0 || val == 1 || val == 0.0 || val == 1.0 || val is bool);
          final isControl = lower.contains('coil') || lower.contains('relay') ||
              lower.contains('set') || lower.contains('sp') ||
              lower.contains('cmd') || lower.contains('out') ||
              lower.contains('sw') || lower.contains('ctrl') ||
              lower.contains('limit');

          String unit = '';
          if (lower.contains('temp')) {
            unit = '°C';
          } else if (lower.contains('hum')) {
            unit = '%';
          } else if (lower.contains('gas') || lower.contains('mq2') || lower.contains('smoke')) {
            unit = 'ADC';
          } else if (lower.contains('volt')) {
            unit = 'V';
          } else if (lower.contains('curr') || lower.contains('amp')) {
            unit = 'A';
          } else if (lower.contains('power') || lower.contains('watt')) {
            unit = 'W';
          } else if (lower.contains('press')) {
            unit = 'bar';
          } else if (lower.contains('freq') || lower.contains('hz')) {
            unit = 'Hz';
          }

          WidgetType widgetType = WidgetType.text;
          bool writable = false;

          if (isBinary && (isControl || lower.contains('coil'))) {
            widgetType = WidgetType.toggle;
            writable = true;
          } else if (isControl) {
            widgetType = WidgetType.text;
            writable = true;
          } else {
            widgetType = WidgetType.text;
            writable = false;
          }

          int deci = 1;
          if (val is int || isBinary) {
            deci = 0;
          }

          device.nodes.add(NodeConfig(
            slaveName: slaveName,
            nodeName: fieldName,
            label: fieldName.replaceAll('_', ' '),
            unit: unit,
            decimals: deci,
            widgetType: widgetType,
            writable: writable,
          ));
          changed = true;
        }
      }

      // Tự động kiểm tra và sửa lỗi các node đã lưu từ phiên bản cũ (nhưng giữ nguyên nhãn user đã đổi)
      bool isGenericLabel(NodeConfig n) =>
          n.label.isEmpty || n.label == n.nodeName || n.label == n.nodeName.replaceAll('_', ' ');

      if (isSlave3) {
        for (final n in device.nodes) {
          if (n.nodeName == 'Coil_2') {
            if (isGenericLabel(n)) { n.label = 'Máy hút ẩm kho (Relay 3)'; changed = true; }
            if (!n.writable || n.widgetType != WidgetType.toggle) {
              n.widgetType = WidgetType.toggle; n.writable = true; changed = true;
            }
          } else if (n.nodeName == 'Buzzer_2') {
            if (isGenericLabel(n)) { n.label = 'Còi báo động sự cố'; changed = true; }
            if (n.writable) { n.writable = false; changed = true; }
          } else if (n.nodeName == 'Temperature2') {
            if (isGenericLabel(n)) { n.label = 'Nhiệt độ kho'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '°C'; changed = true; }
          } else if (n.nodeName == 'Humidity2') {
            if (isGenericLabel(n)) { n.label = 'Độ ẩm bảo quản'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '%'; changed = true; }
          } else if (n.nodeName == 'Gas_2') {
            if (isGenericLabel(n)) { n.label = 'Khói Gas MQ-2'; changed = true; }
            if (n.unit.isEmpty) { n.unit = 'ADC'; changed = true; }
          }
        }
      }

      // Tự động kiểm tra và sửa lỗi các node đã lưu từ phiên bản cũ của Slave 1
      if (isSlave1) {
        for (final n in device.nodes) {
          if (n.nodeName == 'Coil_0') {
            if (isGenericLabel(n)) { n.label = 'Quạt tản nhiệt tủ điện (Relay 1)'; changed = true; }
            if (!n.writable || n.widgetType != WidgetType.toggle) {
              n.widgetType = WidgetType.toggle; n.writable = true; changed = true;
            }
          } else if (n.nodeName == 'Buzzer_0') {
            if (isGenericLabel(n)) { n.label = 'Còi báo động sự cố'; changed = true; }
            if (n.writable) { n.writable = false; changed = true; }
          } else if (n.nodeName == 'Current') {
            if (isGenericLabel(n)) { n.label = 'Dòng điện tải ACS712'; changed = true; }
            if (n.unit.isEmpty) { n.unit = 'A'; changed = true; }
          } else if (n.nodeName == 'Temperature') {
            if (isGenericLabel(n)) { n.label = 'Nhiệt độ tủ DHT11'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '°C'; changed = true; }
          } else if (n.nodeName == 'Humidity') {
            if (isGenericLabel(n)) { n.label = 'Độ ẩm khoang tủ DHT11'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '%'; changed = true; }
          } else if (n.nodeName == 'Gas_0') {
            if (isGenericLabel(n)) { n.label = 'Khói Gas MQ-2 tủ điện'; changed = true; }
            if (n.unit.isEmpty) { n.unit = 'ADC'; changed = true; }
          }
        }
      }

      // Tự động kiểm tra và sửa lỗi các node đã lưu từ phiên bản cũ của Slave 2
      if (isSlave2) {
        for (final n in device.nodes) {
          if (n.nodeName == 'Coil_1') {
            if (isGenericLabel(n)) { n.label = 'Quạt làm mát xưởng (Relay 2)'; changed = true; }
            if (!n.writable || n.widgetType != WidgetType.toggle) {
              n.widgetType = WidgetType.toggle; n.writable = true; changed = true;
            }
          } else if (n.nodeName == 'Buzzer_1') {
            if (isGenericLabel(n)) { n.label = 'Còi báo động sự cố'; changed = true; }
            if (n.writable) { n.writable = false; changed = true; }
          } else if (n.nodeName == 'Temperature1') {
            if (isGenericLabel(n)) { n.label = 'Nhiệt độ xưởng'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '°C'; changed = true; }
          } else if (n.nodeName == 'Humidity1') {
            if (isGenericLabel(n)) { n.label = 'Độ ẩm phân xưởng'; changed = true; }
            if (n.unit.isEmpty) { n.unit = '%'; changed = true; }
          } else if (n.nodeName == 'Gas_1') {
            if (isGenericLabel(n)) { n.label = 'Khí Gas & Khói xưởng'; changed = true; }
            if (n.unit.isEmpty) { n.unit = 'ADC'; changed = true; }
          }
        }
      }
    }

    if (changed) {
      _storage.saveDevices(_devices);
      print('[APP] ⚡ Auto-discovered devices/nodes from telemetry: ${_devices.length} devices');
    }
  }

  // Xử lý config nhận từ ESP32 → hợp nhất với các Device & Node đã phát hiện
  void _handleConfigSync(Map<String, dynamic> configJson) {
    try {
      final slaves = configJson['slaves'] as List<dynamic>? ?? [];
      if (slaves.isEmpty) return;

      final validSlaveNames = slaves
          .map((s) => s['name']?.toString() ?? '')
          .where((s) => s.isNotEmpty)
          .toSet();

      // DỌN DẸP TRIỆT ĐỂ: Xóa sạch live values & cache MQTT của các slave không có trên Gateway
      _liveValues.removeWhere((k, v) {
        final parts = k.split('.');
        if (parts.length >= 2) {
          return !validSlaveNames.contains(parts[0]);
        }
        return false;
      });
      _mqttService.syncActiveSlaves(validSlaveNames);
      _storage.saveLiveValues(_liveValues);

      final allOldDevices = Map<String, DeviceConfig>.fromEntries(
        _devices.map((d) => MapEntry(d.slaveName.isNotEmpty ? d.slaveName : d.id, d)),
      );

      final newDevices = <DeviceConfig>[];

      int index = 0;
      for (final slave in slaves) {
        index++;
        final rawId = slave['id'];
        final slaveName = slave['name']?.toString() ?? '';
        final slaveDesc = slave['desc']?.toString() ?? '';
        final slaveId = 'slave_${rawId ?? index}';
        final nodes = slave['nodes'] as List<dynamic>? ?? [];

        // Tìm device cũ nếu đã có (theo slaveName hoặc slaveId)
        final existingDevice = allOldDevices[slaveName] ?? allOldDevices[slaveId];
        final oldNodesMap = <String, NodeConfig>{};
        if (existingDevice != null) {
          for (final n in existingDevice.nodes) {
            oldNodesMap[n.nodeName] = n;
          }
        }

        final isSlave3 = slaveName == 'Slave_Phong3' || rawId == 3 || slaveName.contains('Phong3');
        final isSlave2 = slaveName == 'Slave_Phong2' || rawId == 2 || slaveName.contains('Phong2');
        final isSlave1 = slaveName == 'Slave_Phong1' || rawId == 1 || slaveName.contains('Phong1');

        // Tên hiển thị: ưu tiên nhãn chuẩn đồ án nếu là Slave 2 hoặc 3, hoặc nhãn user đặt
        String deviceLabel;
        if (isSlave3) {
          deviceLabel = 'Phòng 3: Kho Hàng Hóa';
        } else if (isSlave2) {
          deviceLabel = 'Phòng 2: Phân Xưởng Sản Xuất';
        } else if (isSlave1) {
          deviceLabel = 'Phòng 1: Tủ Điện Trung Tâm';
        } else {
          deviceLabel = (slaveDesc.isNotEmpty ? slaveDesc : slaveName.replaceAll('_', ' '));
        }

        if (existingDevice != null &&
            existingDevice.label.isNotEmpty &&
            !existingDevice.label.startsWith('Tên ') &&
            existingDevice.label != slaveName &&
            existingDevice.label != slaveName.replaceAll('_', ' ')) {
          deviceLabel = existingDevice.label;
        }

        final slaveNodes = <NodeConfig>[];
        final syncedNodeNames = <String>{};

        for (final node in nodes) {
          final nodeName = node['name']?.toString() ?? '';
          if (nodeName.isEmpty) continue;
          syncedNodeNames.add(nodeName);

          final nodeDesc = node['desc']?.toString() ?? '';
          final deci = node['deci'] as int? ?? 1;
          final rw = node['rw'] as int? ?? 0;
          final nodeType = node['type'] as int? ?? 0;

          WidgetType widgetType;
          if (rw == 1 && (nodeType == 0 || nodeType == 1)) {
            widgetType = WidgetType.toggle;
          } else {
            widgetType = WidgetType.text;
          }

          final oldNode = oldNodesMap[nodeName];
          String defaultLabel = nodeDesc.isNotEmpty ? nodeDesc : nodeName.replaceAll('_', ' ');
          String defaultUnit = '';
          bool isWritable = rw == 1;

          if (isSlave3) {
            if (nodeName == 'Coil_2') {
              defaultLabel = 'Máy hút ẩm kho (Relay 3)';
              widgetType = WidgetType.toggle;
              isWritable = true;
            } else if (nodeName == 'Buzzer_2') {
              defaultLabel = 'Còi báo động sự cố';
              widgetType = WidgetType.text;
              isWritable = false;
            } else if (nodeName == 'Temperature2') {
              defaultLabel = 'Nhiệt độ kho';
              defaultUnit = '°C';
              isWritable = false;
            } else if (nodeName == 'Humidity2') {
              defaultLabel = 'Độ ẩm bảo quản';
              defaultUnit = '%';
              isWritable = false;
            } else if (nodeName == 'Gas_2') {
              defaultLabel = 'Khói Gas MQ-2';
              defaultUnit = 'ADC';
              isWritable = false;
            } else if (nodeName == 'Hum_Limit') {
              defaultUnit = '%';
            } else if (nodeName == 'Gas_Limit') {
              defaultUnit = 'ADC';
            } else if (nodeName == 'Temp_Limit') {
              defaultUnit = '°C';
            }
          } else if (isSlave2) {
            if (nodeName == 'Coil_1') {
              defaultLabel = 'Quạt làm mát xưởng (Relay 2)';
              widgetType = WidgetType.toggle;
              isWritable = true;
            } else if (nodeName == 'Buzzer_1') {
              defaultLabel = 'Còi báo động sự cố';
              widgetType = WidgetType.text;
              isWritable = false;
            } else if (nodeName == 'Temperature1') {
              defaultLabel = 'Nhiệt độ xưởng';
              defaultUnit = '°C';
              isWritable = false;
            } else if (nodeName == 'Humidity1') {
              defaultLabel = 'Độ ẩm phân xưởng';
              defaultUnit = '%';
              isWritable = false;
            } else if (nodeName == 'Gas_1') {
              defaultLabel = 'Khí Gas & Khói xưởng';
              defaultUnit = 'ADC';
              isWritable = false;
            } else if (nodeName == 'Temp_Limit') {
              defaultUnit = '°C';
            } else if (nodeName == 'Gas_Limit') {
              defaultUnit = 'ADC';
            }
          } else if (isSlave1) {
            if (nodeName == 'Coil_0') {
              defaultLabel = 'Quạt tản nhiệt tủ điện (Relay 1)';
              widgetType = WidgetType.toggle;
              isWritable = true;
            } else if (nodeName == 'Buzzer_0') {
              defaultLabel = 'Còi báo động sự cố';
              widgetType = WidgetType.text;
              isWritable = false;
            } else if (nodeName == 'Current') {
              defaultLabel = 'Dòng điện tải ACS712';
              defaultUnit = 'A';
              isWritable = false;
            } else if (nodeName == 'Temperature') {
              defaultLabel = 'Nhiệt độ tủ DHT11';
              defaultUnit = '°C';
              isWritable = false;
            } else if (nodeName == 'Humidity') {
              defaultLabel = 'Độ ẩm khoang tủ DHT11';
              defaultUnit = '%';
              isWritable = false;
            } else if (nodeName == 'Gas_0') {
              defaultLabel = 'Khói Gas MQ-2 tủ điện';
              defaultUnit = 'ADC';
              isWritable = false;
            } else if (nodeName == 'Current_Limit') {
              defaultUnit = 'A';
            } else if (nodeName == 'Gas_Limit') {
              defaultUnit = 'ADC';
            } else if (nodeName == 'Temp_Limit') {
              defaultUnit = '°C';
            }
          }

          final bool hasCustomLabel = oldNode != null &&
              oldNode.label.isNotEmpty &&
              oldNode.label != nodeName &&
              oldNode.label != nodeName.replaceAll('_', ' ');
          final String nodeLabel = hasCustomLabel ? oldNode.label : defaultLabel;
          final String nodeUnit = (oldNode != null && oldNode.unit.isNotEmpty)
              ? oldNode.unit
              : defaultUnit;

          slaveNodes.add(NodeConfig(
            slaveName: slaveName,
            nodeName: nodeName,
            label: nodeLabel,
            unit: nodeUnit,
            decimals: deci,
            widgetType: oldNode != null ? oldNode.widgetType : widgetType,
            writable: isWritable,
          ));
        }

        newDevices.add(DeviceConfig(
          id: existingDevice?.id ?? slaveId,
          slaveName: slaveName,
          label: deviceLabel,
          topicPub: _mqttConfig.topicPub,
          topicSub: _mqttConfig.topicSub,
          nodes: slaveNodes,
        ));
      }

      _devices = newDevices;
      _storage.saveDevices(_devices);
      notifyListeners();
      print('[APP] ✅ Config synced: ${_devices.length} devices total');
    } catch (e) {
      print('[APP] ❌ Config sync error: $e');
    }
  }

  // Kiểm tra sự đồng bộ cấu hình giữa App và ESP32 Gateway
  void _checkConfigSyncState(Map<String, dynamic> values) {
    if (values.isEmpty) return;

    final now = DateTime.now();
    if (now.difference(_lastConfigRequested).inSeconds < 10) return;

    bool needConfig = _devices.isEmpty;
    if (!needConfig) {
      for (final dev in _devices) {
        // 1. Thiết bị online nhưng chưa có node nào
        if (dev.nodes.isEmpty && isSlaveOnline(dev.slaveName)) {
          needConfig = true;
          break;
        }
        // 2. Slave đang online nhưng có node bị null/mất dữ liệu (có thể do đã bị xóa trên Web Gateway)
        if (isSlaveOnline(dev.slaveName)) {
          for (final n in dev.nodes) {
            if (values[n.key] == null) {
              needConfig = true;
              break;
            }
          }
        }
        if (needConfig) break;
      }
    }

    if (needConfig) {
      _lastConfigRequested = now;
      print('[APP] Discrepancy detected (stale node on online slave), requesting official config from ESP32...');
      requestConfig();
    }
  }

  @override
  void dispose() {
    _heartbeatTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    _mqttService.dispose();
    super.dispose();
  }
}
