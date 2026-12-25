import 'dart:convert';

// Loại widget hiển thị
enum WidgetType { text, toggle, gauge, chart }

// Cấu hình 1 node Modbus muốn hiển thị
class NodeConfig {
  String slaveName;  // "Slave_TCP_01"
  String nodeName;   // "Temperature" — key trong JSON payload
  String label;      // "Nhiệt độ phòng"
  String unit;       // "°C"
  int decimals;
  WidgetType widgetType;
  bool writable;     // có cho phép ghi từ app không

  NodeConfig({
    required this.slaveName,
    required this.nodeName,
    required this.label,
    this.unit = '',
    this.decimals = 1,
    this.widgetType = WidgetType.text,
    this.writable = false,
  });

  // Key duy nhất để tra cứu giá trị trong map
  String get key => '$slaveName.$nodeName';

  Map<String, dynamic> toMap() => {
        'slaveName': slaveName,
        'nodeName': nodeName,
        'label': label,
        'unit': unit,
        'decimals': decimals,
        'widgetType': widgetType.index,
        'writable': writable,
      };

  factory NodeConfig.fromMap(Map<String, dynamic> m) => NodeConfig(
        slaveName: m['slaveName'] ?? '',
        nodeName: m['nodeName'] ?? '',
        label: m['label'] ?? '',
        unit: m['unit'] ?? '',
        decimals: m['decimals'] ?? 1,
        widgetType: WidgetType.values[m['widgetType'] ?? 0],
        writable: m['writable'] ?? false,
      );
}

// Cấu hình 1 gateway (1 ESP32)
class DeviceConfig {
  String id;
  String slaveName;
  String label;
  String topicPub;
  String topicSub;
  List<NodeConfig> nodes;

  DeviceConfig({
    required this.id,
    required this.slaveName,
    required this.label,
    this.topicPub = 'modbus/data',
    this.topicSub = 'modbus/write',
    List<NodeConfig>? nodes,
  }) : nodes = nodes ?? [];

  Map<String, dynamic> toMap() => {
        'id': id,
        'slaveName': slaveName,
        'label': label,
        'topicPub': topicPub,
        'topicSub': topicSub,
        'nodes': nodes.map((n) => n.toMap()).toList(),
      };

  factory DeviceConfig.fromMap(Map<String, dynamic> m) => DeviceConfig(
        id: m['id'] ?? '',
        slaveName: m['slaveName'] ?? '',
        label: m['label'] ?? '',
        topicPub: m['topicPub'] ?? 'modbus/data',
        topicSub: m['topicSub'] ?? 'modbus/write',
        nodes: (m['nodes'] as List<dynamic>? ?? [])
            .map((n) => NodeConfig.fromMap(n as Map<String, dynamic>))
            .toList(),
      );

  String toJson() => jsonEncode(toMap());
  factory DeviceConfig.fromJson(String s) =>
      DeviceConfig.fromMap(jsonDecode(s));
}
