
class ScheduleAction {
  int slaveId;
  String nodeName;
  double value;

  ScheduleAction({
    required this.slaveId,
    required this.nodeName,
    required this.value,
  });

  Map<String, dynamic> toMap() => {
        'slave_id': slaveId,
        'node_name': nodeName,
        'value': value,
      };

  factory ScheduleAction.fromMap(Map<String, dynamic> m) => ScheduleAction(
        slaveId: m['slave_id'] ?? 1,
        nodeName: m['node_name'] ?? '',
        value: (m['value'] ?? 0.0).toDouble(),
      );
}

class ScheduleRule {
  int id;
  String name;
  bool enable;
  List<int> days; // 1 = Monday, 7 = Sunday
  String onTime; // "HH:MM"
  String offTime; // "HH:MM"
  List<ScheduleAction> actions;

  ScheduleRule({
    required this.id,
    required this.name,
    required this.enable,
    required this.days,
    required this.onTime,
    required this.offTime,
    required this.actions,
  });

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'enable': enable,
        'days': days,
        'on_time': onTime,
        'off_time': offTime,
        'actions': actions.map((a) => a.toMap()).toList(),
      };

  factory ScheduleRule.fromMap(Map<String, dynamic> m) => ScheduleRule(
        id: m['id'] ?? 0,
        name: m['name'] ?? '',
        enable: m['enable'] ?? true,
        days: List<int>.from(m['days'] ?? []),
        onTime: m['on_time'] ?? '00:00',
        offTime: m['off_time'] ?? '00:00',
        actions: (m['actions'] as List<dynamic>? ?? [])
            .map((a) => ScheduleAction.fromMap(a as Map<String, dynamic>))
            .toList(),
      );
}
