import 'dart:convert';

class MqttConfig {
  String broker;
  int port;
  String clientId;
  String username;
  String password;
  bool useTLS;
  String topicPub; // topic nhận data: "modbus/data"
  String topicSub; // topic ghi xuống: "modbus/write"
  String topicAlert; // topic nhận cảnh báo: "modbus/alert"
  String? certificate; // PEM certificate (optional)

  MqttConfig({
    this.broker = 'broker.hivemq.com',
    this.port = 1883,
    this.clientId = '',
    this.username = '',
    this.password = '',
    this.useTLS = false,
    this.topicPub = 'modbus/data',
    this.topicSub = 'modbus/write',
    this.topicAlert = 'modbus/alert',
    this.certificate,
  });

  Map<String, dynamic> toMap() => {
        'broker': broker,
        'port': port,
        'clientId': clientId,
        'username': username,
        'password': password,
        'useTLS': useTLS,
        'topicPub': topicPub,
        'topicSub': topicSub,
        'topicAlert': topicAlert,
        'certificate': certificate,
      };

  factory MqttConfig.fromMap(Map<String, dynamic> m) => MqttConfig(
        broker: m['broker'] ?? 'broker.hivemq.com',
        port: m['port'] ?? 1883,
        clientId: m['clientId'] ?? '',
        username: m['username'] ?? '',
        password: m['password'] ?? '',
        useTLS: m['useTLS'] ?? false,
        topicPub: m['topicPub'] ?? 'modbus/data',
        topicSub: m['topicSub'] ?? 'modbus/write',
        topicAlert: m['topicAlert'] ?? 'modbus/alert',
        certificate: m['certificate'],
      );

  String toJson() => jsonEncode(toMap());
  factory MqttConfig.fromJson(String s) => MqttConfig.fromMap(jsonDecode(s));
}
