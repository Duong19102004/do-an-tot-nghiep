import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:flutter_background_service/flutter_background_service.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/node_config.dart';
import '../utils/alert_formatter.dart';

/// Khởi tạo và cấu hình Background Service
Future<void> initializeBackgroundService() async {
  final service = FlutterBackgroundService();

  // Nếu service đã đang chạy (từ lần mở trước), không configure lại để tránh crash
  if (await service.isRunning()) {
    print('[BG-MQTT] Service already running, skipping init');
    return;
  }

  // Tạo notification channel cho foreground service (ẩn tối đa)
  const AndroidNotificationChannel serviceChannel = AndroidNotificationChannel(
    'mqtt_alert_service', // id
    'Giám sát thiết bị IoT', // title
    description: 'Duy trì kết nối MQTT để nhận cảnh báo thiết bị',
    importance: Importance.min, // min = ẩn tối đa, không hiện trên thanh trạng thái
    showBadge: false,
  );

  final FlutterLocalNotificationsPlugin flnp = FlutterLocalNotificationsPlugin();
  final androidPlugin = flnp.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  if (androidPlugin != null) {
    await androidPlugin.createNotificationChannel(serviceChannel);
  }

  await service.configure(
    androidConfiguration: AndroidConfiguration(
      onStart: onStart,
      autoStart: true,
      isForegroundMode: true,
      notificationChannelId: 'mqtt_alert_service',
      initialNotificationTitle: 'IoT Gateway',
      initialNotificationContent: 'Đang giám sát thiết bị...',
      foregroundServiceNotificationId: 888,
      foregroundServiceTypes: [AndroidForegroundType.dataSync],
    ),
    iosConfiguration: IosConfiguration(
      autoStart: false,
      onForeground: onStart,
    ),
  );
}

/// Entry point chạy trong isolate riêng (background)
@pragma('vm:entry-point')
void onStart(ServiceInstance service) async {
  // Cần thiết cho background isolate
  DartPluginRegistrant.ensureInitialized();

  // Plugin thông báo cục bộ (dùng để bắn alert notification)
  final FlutterLocalNotificationsPlugin flnp = FlutterLocalNotificationsPlugin();
  const androidSettings = AndroidInitializationSettings('@mipmap/ic_launcher');
  const settings = InitializationSettings(android: androidSettings);
  await flnp.initialize(settings);

  // Tạo channel cho alert notifications
  final androidPlugin = flnp.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
  if (androidPlugin != null) {
    const alertChannel = AndroidNotificationChannel(
      'high_importance_channel',
      'High Importance Notifications',
      description: 'Kênh dùng cho các thông báo khẩn cấp từ hệ thống IoT.',
      importance: Importance.high,
      playSound: true,
      enableVibration: true,
    );
    await androidPlugin.createNotificationChannel(alertChannel);
  }

  int alertNotifId = 1000;

  // MQTT client riêng cho background service
  MqttServerClient? mqttClient;
  Timer? reconnectTimer;

  // Hàm hiển thị alert notification
  Future<void> showAlertNotification(String title, String body) async {
    const androidDetails = AndroidNotificationDetails(
      'high_importance_channel',
      'High Importance Notifications',
      channelDescription: 'Kênh dùng cho các thông báo khẩn cấp từ hệ thống IoT.',
      importance: Importance.high,
      priority: Priority.high,
      playSound: true,
      enableVibration: true,
      icon: '@mipmap/ic_launcher',
    );
    const details = NotificationDetails(android: androidDetails);
    await flnp.show(alertNotifId++, title, body, details);
    print('[BG-MQTT] Alert notification: $title - $body');
  }

  // Hàm load MQTT config từ SharedPreferences
  Future<Map<String, dynamic>?> loadMqttConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('mqtt_config');
    if (json == null || json.isEmpty) return null;
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return null;
    }
  }

  // Hàm load danh sách thiết bị đã lưu để hiển thị tên phòng/đơn vị đúng theo cấu hình
  Future<List<DeviceConfig>> loadSavedDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('devices');
    if (json == null || json.isEmpty) return const [];
    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list.map((d) => DeviceConfig.fromMap(d as Map<String, dynamic>)).toList();
    } catch (_) {
      return const [];
    }
  }

  // Hàm kết nối MQTT và subscribe alert topic
  Future<void> connectMqtt() async {
    // Ngắt kết nối cũ nếu có
    mqttClient?.disconnect();
    mqttClient = null;

    final configMap = await loadMqttConfig();
    if (configMap == null) {
      print('[BG-MQTT] Khong co cau hinh MQTT, cho...');
      return;
    }

    final broker = configMap['broker']?.toString() ?? '';
    final port = configMap['port'] as int? ?? 1883;
    final username = configMap['username']?.toString() ?? '';
    final password = configMap['password']?.toString() ?? '';
    final topicAlert = configMap['topicAlert']?.toString() ?? 'modbus/alert';
    final useTLS = configMap['useTLS'] as bool? ?? false;

    if (broker.isEmpty) {
      print('[BG-MQTT] Broker trong, cho...');
      return;
    }

    try {
      final clientId = 'bg_alert_${DateTime.now().millisecondsSinceEpoch}';
      mqttClient = MqttServerClient(broker, clientId);
      mqttClient!.port = port;
      mqttClient!.keepAlivePeriod = 60;
      mqttClient!.logging(on: false);
      mqttClient!.setProtocolV311();
      mqttClient!.autoReconnect = true;

      if (useTLS) {
        mqttClient!.secure = true;
      }

      final connMessage = MqttConnectMessage()
          .withClientIdentifier(clientId)
          .startClean()
          .withWillQos(MqttQos.atMostOnce);

      if (username.isNotEmpty) {
        connMessage.authenticateAs(username, password);
      }

      mqttClient!.connectionMessage = connMessage;

      print('[BG-MQTT] Connecting to $broker:$port...');
      await mqttClient!.connect();

      if (mqttClient!.connectionStatus!.state == MqttConnectionState.connected) {
        print('[BG-MQTT] Connected! Subscribing to: $topicAlert');

        // CHỈ subscribe topic alert
        mqttClient!.subscribe(topicAlert, MqttQos.atMostOnce);

        // Lắng nghe message
        mqttClient!.updates!.listen((List<MqttReceivedMessage<MqttMessage>> messages) async {
          for (final msg in messages) {
            final payload = MqttPublishPayload.bytesToStringAsString(
                (msg.payload as MqttPublishMessage).payload.message);

            print('[BG-MQTT] <- ${msg.topic}: $payload');

            try {
              final json = jsonDecode(payload) as Map<String, dynamic>;

              // Kiểm tra nếu là alert
              if (json.containsKey('alarm')) {
                final devices = await loadSavedDevices();
                final formatted = AlertFormatter.format(json, devices: devices);
                await showAlertNotification(
                  formatted.notificationTitle,
                  formatted.notificationBody,
                );

                // Lưu alert vào SharedPreferences để khi mở App lại vẫn thấy lịch sử
                await _saveAlertToHistory(json);
              }
            } catch (e) {
              print('[BG-MQTT] Parse error: $e');
            }
          }
        });

        // Cập nhật nội dung foreground notification
        if (service is AndroidServiceInstance) {
          service.setForegroundNotificationInfo(
            title: 'IoT Gateway',
            content: 'Dang giam sat: $topicAlert',
          );
        }
      } else {
        print('[BG-MQTT] Connection failed');
      }
    } catch (e) {
      print('[BG-MQTT] Error: $e');
    }
  }

  // Kết nối lần đầu
  await connectMqtt();

  // Auto-reconnect: kiểm tra mỗi 30 giây
  reconnectTimer = Timer.periodic(const Duration(seconds: 30), (_) async {
    if (mqttClient == null || mqttClient!.connectionStatus?.state != MqttConnectionState.connected) {
      print('[BG-MQTT] Reconnecting...');
      await connectMqtt();
    }
  });

  // Lắng nghe lệnh từ App chính
  service.on('updateConfig').listen((_) async {
    print('[BG-MQTT] Nhan lenh updateConfig tu App, reconnecting...');
    await connectMqtt();
  });

  service.on('stop').listen((_) {
    reconnectTimer?.cancel();
    mqttClient?.disconnect();
    service.stopSelf();
    print('[BG-MQTT] Service stopped');
  });
}

/// Lưu alert vào SharedPreferences để App load lại khi mở
Future<void> _saveAlertToHistory(Map<String, dynamic> alert) async {
  try {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString('alert_history');
    List<dynamic> history = [];
    if (json != null) {
      try {
        history = jsonDecode(json) as List<dynamic>;
      } catch (_) {}
    }

    // Thêm alert mới vào đầu danh sách (kèm timestamp)
    history.insert(0, {
      ...alert,
      'time': DateTime.now().toString(),
    });

    // Giữ tối đa 50 alert
    if (history.length > 50) history = history.sublist(0, 50);

    await prefs.setString('alert_history', jsonEncode(history));
    print('[BG-MQTT] Saved alert to history (${history.length} items)');
  } catch (e) {
    print('[BG-MQTT] Error saving alert history: $e');
  }
}
