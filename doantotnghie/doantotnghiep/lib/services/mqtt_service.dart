import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';
import '../models/mqtt_config.dart';
import '../models/schedule_model.dart';

class MqttService {
  MqttServerClient? _client;
  final _valueController = StreamController<Map<String, dynamic>>.broadcast();
  final _alertController = StreamController<Map<String, dynamic>>.broadcast();
  final _scheduleController = StreamController<List<ScheduleRule>>.broadcast();
  final _configController = StreamController<Map<String, dynamic>>.broadcast();
  final _writeFeedbackController = StreamController<Map<String, dynamic>>.broadcast();

  // Map lưu giá trị realtime: {"Slave_TCP_01.Temperature": 25.3}
  final Map<String, dynamic> _values = {};

  Stream<Map<String, dynamic>> get valueStream => _valueController.stream;
  Stream<Map<String, dynamic>> get alertStream => _alertController.stream;
  Stream<List<ScheduleRule>> get scheduleStream => _scheduleController.stream;
  Stream<Map<String, dynamic>> get configStream => _configController.stream;
  Stream<Map<String, dynamic>> get writeFeedbackStream => _writeFeedbackController.stream;
  Map<String, dynamic> get currentValues => Map.from(_values);

  void setInitialValues(Map<String, dynamic> initialValues) {
    _values.clear();
    _values.addAll(initialValues);
    _valueController.add(Map.from(_values));
  }

  bool get isConnected => _client?.connectionStatus?.state == MqttConnectionState.connected;

  Future<bool> connect(MqttConfig config) async {
    if (_client != null) {
      await disconnect();
    }

    try {
      _client = MqttServerClient(config.broker, config.clientId.isEmpty ? 'flutter_${DateTime.now().millisecondsSinceEpoch}' : config.clientId);
      _client!.port = config.port;
      _client!.keepAlivePeriod = 60;
      _client!.logging(on: false);
      _client!.setProtocolV311();

      if (config.useTLS) {
        _client!.secure = true;
        final context = SecurityContext.defaultContext;
        
        // Nếu có custom certificate
        if (config.certificate != null && config.certificate!.isNotEmpty) {
          context.setTrustedCertificatesBytes(utf8.encode(config.certificate!));
          print('[MQTT] Using custom certificate');
        }
        
        _client!.securityContext = context;
      }

      final connMessage = MqttConnectMessage()
          .withClientIdentifier(_client!.clientIdentifier)
          .startClean()
          .withWillQos(MqttQos.atMostOnce);

      if (config.username.isNotEmpty) {
        connMessage.authenticateAs(config.username, config.password);
      }

      _client!.connectionMessage = connMessage;

      print('[MQTT] Connecting to ${config.broker}:${config.port}...');
      await _client!.connect();

      if (_client!.connectionStatus!.state == MqttConnectionState.connected) {
        print('[MQTT] ✅ Connected!');

        // Subscribe topic pub (nhận data từ gateway)
        _client!.subscribe(config.topicPub, MqttQos.atMostOnce);
        print('[MQTT] Subscribed: ${config.topicPub}');

        // Subscribe topic alert (nhận cảnh báo)
        _client!.subscribe(config.topicAlert, MqttQos.atMostOnce);
        print('[MQTT] Subscribed: ${config.topicAlert}');

        // Subscribe topic schedule status (nhận trạng thái lịch trình)
        final schedPubTopic = '${config.topicPub}/schedule';
        _client!.subscribe(schedPubTopic, MqttQos.atMostOnce);
        print('[MQTT] Subscribed: $schedPubTopic');

        // Subscribe topic config (nhận cấu hình Slave/Node)
        final configPubTopic = '${config.topicPub}/config';
        _client!.subscribe(configPubTopic, MqttQos.atMostOnce);
        print('[MQTT] Subscribed: $configPubTopic');

        // Lắng nghe message
        _client!.updates!.listen(_onMessage);

        return true;
      } else {
        print('[MQTT] ❌ Connection failed: ${_client!.connectionStatus}');
        return false;
      }
    } catch (e) {
      print('[MQTT] ❌ Error: $e');
      return false;
    }
  }

  void _onMessage(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final msg in messages) {
      final payload = MqttPublishPayload.bytesToStringAsString(
          (msg.payload as MqttPublishMessage).payload.message);

      print('[MQTT] ← ${msg.topic}: $payload');

      try {
        // Kiểm tra nếu là topic schedule
        if (msg.topic.endsWith('/schedule')) {
          final json = jsonDecode(payload) as Map<String, dynamic>;
          final list = (json['schedules'] as List<dynamic>? ?? [])
              .map((s) => ScheduleRule.fromMap(s as Map<String, dynamic>))
              .toList();
          _scheduleController.add(list);
          return;
        }

        // Kiểm tra nếu là topic config (Slave/Node)
        if (msg.topic.endsWith('/config')) {
          final json = jsonDecode(payload) as Map<String, dynamic>;
          _configController.add(json);
          print('[MQTT] Received config with ${(json['slaves'] as List?)?.length ?? 0} slaves');
          return;
        }

        final json = jsonDecode(payload) as Map<String, dynamic>;

        // Kiểm tra nếu là alert topic
        if (json.containsKey('alarm')) {
          _alertController.add(json);
          return;
        }

        // Kiểm tra nếu là bản tin Write Feedback (Ghi thành công/thất bại) gửi trên cùng topic data
        final isFeedback = json.containsKey('node') && json.containsKey('status') && 
            (json['status'] == 'success' || json['status'] == 'fail');
        if (isFeedback) {
          _writeFeedbackController.add(json);
          if (json['status'] == 'success') {
            final nodeName = json['node']?.toString() ?? '';
            final slaveName = json['slave']?.toString() ?? '';
            final rawValue = json['value'];
            if (nodeName.isNotEmpty && rawValue != null) {
              if (slaveName.isNotEmpty) {
                final exactKey = '$slaveName.$nodeName';
                if (_values.containsKey(exactKey)) {
                  _values[exactKey] = rawValue;
                }
              } else {
                final keysToUpdate = <String>[];
                for (final key in _values.keys) {
                  final parts = key.split('.');
                  if (parts.length >= 2 && parts.sublist(1).join('.') == nodeName) {
                    keysToUpdate.add(key);
                  }
                }
                for (final key in keysToUpdate) {
                  _values[key] = rawValue;
                }
              }
            }
          }
          // Không đẩy qua _valueController để tránh reset nhầm timer kiểm tra Offline 12s trên App
          return;
        }

        // Parse format: {"Slave_Phong3": {"status":"connected","Coil_2":0,...}}
        final activeSlavesInPayload = <String>{};
        json.forEach((slaveName, slaveData) {
          if (slaveData is Map<String, dynamic>) {
            activeSlavesInPayload.add(slaveName);
            final prefix = '$slaveName.';
            final currentKeys = slaveData.keys.toSet();

            // Xóa các node cũ của riêng slave này nếu bản tin lần này không có
            _values.removeWhere((k, v) {
              if (k.startsWith(prefix) && k != '$slaveName._status') {
                final nodeName = k.substring(prefix.length);
                return !currentKeys.contains(nodeName);
              }
              return false;
            });

            // Lưu status
            if (slaveData.containsKey('status')) {
              _values['$slaveName._status'] = slaveData['status'];
            }
            
            // Lưu các field khác (nodes)
            slaveData.forEach((key, value) {
              if (key != 'status') {
                final fullKey = '$slaveName.$key';
                _values[fullKey] = value;
              }
            });
          }
        });

        // Xóa sạch các slave cũ/ảo không còn nằm trong bản tin telemetry hiện tại của Gateway
        if (activeSlavesInPayload.isNotEmpty) {
          _values.removeWhere((k, v) {
            final parts = k.split('.');
            if (parts.length >= 2) {
              final sName = parts[0];
              return !activeSlavesInPayload.contains(sName);
            }
            return false;
          });
        }

        _valueController.add(Map.from(_values));
      } catch (e) {
        print('[MQTT] Parse error: $e');
      }
    }
  }

  // Đồng bộ danh sách slave hợp lệ từ cấu hình Gateway (xóa mọi dữ liệu của slave đã bị xóa)
  void syncActiveSlaves(Set<String> activeSlaveNames) {
    _values.removeWhere((k, v) {
      final parts = k.split('.');
      if (parts.length >= 2) {
        return !activeSlaveNames.contains(parts[0]);
      }
      return false;
    });
    _valueController.add(Map.from(_values));
  }

  // Xóa thủ công 1 slave khỏi cache MQTT
  void removeSlave(String slaveName) {
    _values.removeWhere((k, v) => k.startsWith('$slaveName.'));
    _valueController.add(Map.from(_values));
  }

  // Ghi giá trị xuống gateway (hỗ trợ chỉ định slave để tránh trùng tên node giữa các phòng)
  Future<void> writeNode(String topicSub, String nodeName, dynamic value, {String? slaveName}) async {
    if (!isConnected) {
      print('[MQTT] Not connected, cannot write');
      return;
    }

    final map = <String, dynamic>{
      "type": "WriteModbus",
      nodeName: value,
    };
    if (slaveName != null && slaveName.isNotEmpty) {
      map["slave"] = slaveName;
    }
    final payload = jsonEncode(map);

    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);

    _client!.publishMessage(topicSub, MqttQos.atMostOnce, builder.payload!);
    print('[MQTT] → $topicSub: $payload');
  }

  Future<void> publishRaw(String topic, String payload) async {
    if (!isConnected) {
      print('[MQTT] Not connected, cannot publish raw');
      return;
    }

    final builder = MqttClientPayloadBuilder();
    builder.addString(payload);

    _client!.publishMessage(topic, MqttQos.atMostOnce, builder.payload!);
    print('[MQTT] → $topic: $payload');
  }

  Future<void> disconnect() async {
    _client?.disconnect();
    _values.clear();
    print('[MQTT] Disconnected');
  }

  void dispose() {
    disconnect();
    _valueController.close();
    _alertController.close();
    _scheduleController.close();
    _configController.close();
    _writeFeedbackController.close();
  }
}
