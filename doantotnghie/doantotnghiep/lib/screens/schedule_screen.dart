import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/node_config.dart';
import '../models/schedule_model.dart';
import '../providers/app_provider.dart';

class ScheduleScreen extends StatefulWidget {
  final DeviceConfig device;
  const ScheduleScreen({super.key, required this.device});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  // Helper to parse slave_id from slaveName (e.g. "Slave_RTU_01" -> 1)
  int _getSlaveId(String slaveName) {
    final regExp = RegExp(r'(\d+)');
    final matches = regExp.allMatches(slaveName);
    if (matches.isNotEmpty) {
      return int.tryParse(matches.last.group(0)!) ?? 1;
    }
    final devMatch = regExp.firstMatch(widget.device.id);
    if (devMatch != null) {
      return int.tryParse(devMatch.group(0)!) ?? 1;
    }
    return 1;
  }

  // Day names for UI
  final List<Map<String, dynamic>> _weekDays = [
    {'value': 1, 'label': 'T2', 'full': 'Thứ 2'},
    {'value': 2, 'label': 'T3', 'full': 'Thứ 3'},
    {'value': 3, 'label': 'T4', 'full': 'Thứ 4'},
    {'value': 4, 'label': 'T5', 'full': 'Thứ 5'},
    {'value': 5, 'label': 'T6', 'full': 'Thứ 6'},
    {'value': 6, 'label': 'T7', 'full': 'Thứ 7'},
    {'value': 7, 'label': 'CN', 'full': 'Chủ Nhật'},
  ];

  @override
  void initState() {
    super.initState();
    // Khi mở màn hình, yêu cầu ESP32 gửi lại danh sách schedule
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final provider = context.read<AppProvider>();
      if (provider.isConnected) {
        provider.requestSchedules(widget.device.topicSub);
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<AppProvider>();
    final schedules = provider.schedules;
    final isConnected = provider.isConnected;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: Text('Hẹn giờ - ${widget.device.label}'),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFE65100), Color(0xFFF57C00)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      body: !isConnected
          ? const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.wifi_off, size: 64, color: Colors.grey),
                  SizedBox(height: 16),
                  Text(
                    'Vui lòng kết nối MQTT để quản lý hẹn giờ',
                    style: TextStyle(color: Colors.grey, fontSize: 16),
                  ),
                ],
              ),
            )
          : schedules.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(24),
                        decoration: BoxDecoration(
                          color: Colors.orange.shade50,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.alarm_off, size: 64, color: Colors.orange.shade300),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Chưa có lịch hẹn giờ nào',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.black87),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'Nhấn nút + bên dưới để thêm lịch mới',
                        style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding: const EdgeInsets.all(12),
                  itemCount: schedules.length,
                  itemBuilder: (context, index) {
                    final rule = schedules[index];
                    return _buildScheduleCard(context, provider, rule);
                  },
                ),
      floatingActionButton: isConnected
          ? FloatingActionButton(
              backgroundColor: const Color(0xFFE65100),
              foregroundColor: Colors.white,
              onPressed: () => _showAddEditDialog(context, provider, null),
              child: const Icon(Icons.add),
            )
          : null,
    );
  }

  Widget _buildScheduleCard(BuildContext context, AppProvider provider, ScheduleRule rule) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Header card
          ListTile(
            contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
            leading: Icon(Icons.alarm, color: rule.enable ? Colors.orange : Colors.grey, size: 28),
            title: Text(
              rule.name.isNotEmpty ? rule.name : 'Không có tên',
              style: TextStyle(
                fontWeight: FontWeight.bold,
                fontSize: 16,
                color: rule.enable ? Colors.black87 : Colors.grey,
              ),
            ),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Switch(
                  value: rule.enable,
                  activeColor: Colors.orange,
                  onChanged: (val) {
                    rule.enable = val;
                    // Gửi cập nhật tức thì lên MQTT
                    provider.saveSchedules(widget.device.topicSub, provider.schedules);
                  },
                ),
                PopupMenuButton<String>(
                  onSelected: (action) {
                    if (action == 'edit') {
                      _showAddEditDialog(context, provider, rule);
                    } else if (action == 'delete') {
                      _confirmDelete(context, provider, rule);
                    }
                  },
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: 'edit',
                      child: Row(
                        children: [
                          Icon(Icons.edit, color: Colors.blue, size: 20),
                          SizedBox(width: 8),
                          Text('Sửa'),
                        ],
                      ),
                    ),
                    const PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(Icons.delete, color: Colors.red, size: 20),
                          SizedBox(width: 8),
                          Text('Xóa'),
                        ],
                      ),
                    ),
                  ],
                )
              ],
            ),
          ),
          const Divider(height: 1, thickness: 0.5),
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thời gian ON/OFF
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.play_circle_fill, color: Colors.green.shade700, size: 20),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('BẬT lúc', style: TextStyle(fontSize: 11, color: Colors.black54)),
                                Text(
                                  rule.onTime,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.stop_circle, color: Colors.grey.shade700, size: 20),
                            const SizedBox(width: 8),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('TẮT lúc', style: TextStyle(fontSize: 11, color: Colors.black54)),
                                Text(
                                  rule.offTime,
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.grey.shade900,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                // Các ngày hoạt động
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: _weekDays.map((day) {
                    final isActive = rule.days.contains(day['value']);
                    return Container(
                      width: 32,
                      height: 32,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: isActive ? Colors.orange.shade100 : Colors.transparent,
                        border: Border.all(
                          color: isActive ? Colors.orange : Colors.grey.shade300,
                        ),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        day['label'],
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.bold,
                          color: isActive ? Colors.orange.shade900 : Colors.grey.shade600,
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 14),
                // Hành động cụ thể
                if (rule.actions.isNotEmpty) ...[
                  Text(
                    'Hành động điều khiển:',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.bold, color: Colors.grey.shade700),
                  ),
                  const SizedBox(height: 6),
                  ...rule.actions.map((act) {
                    // Tìm nhãn hiển thị của node để hiện trực quan
                    final node = widget.device.nodes.firstWhere(
                      (n) => n.nodeName == act.nodeName && _getSlaveId(n.slaveName) == act.slaveId,
                      orElse: () => NodeConfig(
                        slaveName: 'Slave ${act.slaveId}',
                        nodeName: act.nodeName,
                        label: act.nodeName,
                      ),
                    );

                    final displayVal = (node.widgetType == WidgetType.toggle)
                        ? (act.value == 1 ? 'BẬT (1)' : 'TẮT (0)')
                        : act.value.toString();

                    return Container(
                      margin: const EdgeInsets.only(bottom: 4),
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.grey.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey.shade200, width: 0.5),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.settings_input_component, size: 14, color: Colors.teal),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              '${node.label} (${node.slaveName})',
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                            ),
                          ),
                          Text(
                            displayVal,
                            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.bold, color: Colors.teal),
                          ),
                        ],
                      ),
                    );
                  }),
                ]
              ],
            ),
          )
        ],
      ),
    );
  }

  void _showAddEditDialog(BuildContext context, AppProvider provider, ScheduleRule? rule) {
    final isEdit = rule != null;
    final nameCtrl = TextEditingController(text: rule?.name ?? '');

    // List nodes writable
    final writableNodes = widget.device.nodes.where((n) => n.writable).toList();

    // Dialog state variables
    String onTime = rule?.onTime ?? '08:00';
    String offTime = rule?.offTime ?? '17:00';
    List<int> selectedDays = List<int>.from(rule?.days ?? [1, 2, 3, 4, 5]);

    // Lấy action mặc định
    int actSlaveId = 1;
    String actNodeName = '';
    double actValue = 1.0;

    if (writableNodes.isNotEmpty) {
      if (isEdit && rule.actions.isNotEmpty) {
        actSlaveId = rule.actions.first.slaveId;
        actNodeName = rule.actions.first.nodeName;
        actValue = rule.actions.first.value;
      } else {
        final defaultNode = writableNodes.first;
        actSlaveId = _getSlaveId(defaultNode.slaveName);
        actNodeName = defaultNode.nodeName;
        actValue = 1.0;
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setModalState) {
            final activeNode = writableNodes.firstWhere(
              (n) => n.nodeName == actNodeName && _getSlaveId(n.slaveName) == actSlaveId,
              orElse: () => writableNodes.isNotEmpty ? writableNodes.first : NodeConfig(slaveName: '', nodeName: '', label: ''),
            );

            return Padding(
              padding: EdgeInsets.only(
                left: 16,
                right: 16,
                top: 24,
                bottom: MediaQuery.of(context).viewInsets.bottom + 24,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          isEdit ? 'Sửa lịch hẹn giờ' : 'Thêm lịch hẹn giờ',
                          style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                        ),
                        IconButton(
                          icon: const Icon(Icons.close),
                          onPressed: () => Navigator.pop(context),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    TextField(
                      controller: nameCtrl,
                      decoration: InputDecoration(
                        labelText: 'Tên lịch trình',
                        hintText: 'Ví dụ: Hẹn giờ tưới cây',
                        prefixIcon: const Icon(Icons.title),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    const Text('Thời gian hoạt động', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.play_circle_fill, color: Colors.green),
                            label: Text('Bật: $onTime', style: const TextStyle(color: Colors.black87)),
                            onPressed: () async {
                              final tod = TimeOfDay(
                                hour: int.parse(onTime.split(':')[0]),
                                minute: int.parse(onTime.split(':')[1]),
                              );
                              final picked = await showTimePicker(context: context, initialTime: tod);
                              if (picked != null) {
                                final hh = picked.hour.toString().padLeft(2, '0');
                                final mm = picked.minute.toString().padLeft(2, '0');
                                setModalState(() => onTime = '$hh:$mm');
                              }
                            },
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                            ),
                            icon: const Icon(Icons.stop_circle, color: Colors.grey),
                            label: Text('Tắt: $offTime', style: const TextStyle(color: Colors.black87)),
                            onPressed: () async {
                              final tod = TimeOfDay(
                                hour: int.parse(offTime.split(':')[0]),
                                minute: int.parse(offTime.split(':')[1]),
                              );
                              final picked = await showTimePicker(context: context, initialTime: tod);
                              if (picked != null) {
                                final hh = picked.hour.toString().padLeft(2, '0');
                                final mm = picked.minute.toString().padLeft(2, '0');
                                setModalState(() => offTime = '$hh:$mm');
                              }
                            },
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    const Text('Lặp lại vào các ngày', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: _weekDays.map((day) {
                        final val = day['value'] as int;
                        final isSel = selectedDays.contains(val);
                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              if (isSel) {
                                selectedDays.remove(val);
                              } else {
                                selectedDays.add(val);
                              }
                            });
                          },
                          child: Container(
                            width: 40,
                            height: 40,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: isSel ? Colors.orange : Colors.grey.shade100,
                              shape: BoxShape.circle,
                              border: Border.all(color: isSel ? Colors.orange : Colors.grey.shade300),
                            ),
                            child: Text(
                              day['label'],
                              style: TextStyle(
                                color: isSel ? Colors.white : Colors.black87,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                    const SizedBox(height: 20),
                    const Text('Hành động điều khiển', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
                    const SizedBox(height: 8),
                    if (writableNodes.isEmpty)
                      const Text(
                        'Không tìm thấy node nào có quyền ghi trong Gateway của bạn.',
                        style: TextStyle(color: Colors.red, fontSize: 12),
                      )
                    else ...[
                      // Dropdown chọn node ghi
                      Builder(builder: (context) {
                        final dropdownItems = writableNodes.map((node) {
                          final slaveId = _getSlaveId(node.slaveName);
                          return DropdownMenuItem<String>(
                            value: '$slaveId.${node.nodeName}',
                            child: Text('${node.label} (${node.slaveName})'),
                          );
                        }).toList();

                        final currentKey = '$actSlaveId.$actNodeName';
                        final isValid = dropdownItems.any((item) => item.value == currentKey);
                        final selectedValue = isValid
                            ? currentKey
                            : (dropdownItems.isNotEmpty ? dropdownItems.first.value : null);

                        return Container(
                          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                          decoration: BoxDecoration(
                            border: Border.all(color: Colors.grey.shade400),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              isExpanded: true,
                              value: selectedValue,
                              items: dropdownItems,
                              onChanged: (val) {
                                if (val != null) {
                                  final parts = val.split('.');
                                  final slaveId = int.parse(parts[0]);
                                  final nodeName = parts.sublist(1).join('.');
                                  setModalState(() {
                                    actSlaveId = slaveId;
                                    actNodeName = nodeName;
                                  });
                                }
                              },
                            ),
                          ),
                        );
                      }),
                      const SizedBox(height: 16),
                      // Giá trị điều khiển
                      if (activeNode.widgetType == WidgetType.toggle)
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text('Trạng thái điều khiển:', style: TextStyle(fontSize: 14)),
                            Row(
                              children: [
                                ChoiceChip(
                                  label: const Text('TẮT (0)'),
                                  selected: actValue == 0.0,
                                  onSelected: (sel) {
                                    if (sel) setModalState(() => actValue = 0.0);
                                  },
                                ),
                                const SizedBox(width: 8),
                                ChoiceChip(
                                  label: const Text('BẬT (1)'),
                                  selected: actValue == 1.0,
                                  onSelected: (sel) {
                                    if (sel) setModalState(() => actValue = 1.0);
                                  },
                                ),
                              ],
                            ),
                          ],
                        )
                      else
                        TextField(
                          keyboardType: const TextInputType.numberWithOptions(decimal: true),
                          decoration: InputDecoration(
                            labelText: 'Giá trị ghi',
                            suffixText: activeNode.unit,
                            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          onChanged: (val) {
                            final parsed = double.tryParse(val);
                            if (parsed != null) actValue = parsed;
                          },
                        ),
                    ],
                    const SizedBox(height: 24),
                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFE65100),
                        foregroundColor: Colors.white,
                        minimumSize: const Size.fromHeight(48),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: () {
                        if (nameCtrl.text.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Vui lòng nhập tên lịch trình')),
                          );
                          return;
                        }
                        if (selectedDays.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Vui lòng chọn ít nhất một ngày hoạt động')),
                          );
                          return;
                        }
                        if (actNodeName.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('Vui lòng chọn thiết bị điều khiển')),
                          );
                          return;
                        }

                        final newAction = ScheduleAction(
                          slaveId: actSlaveId,
                          nodeName: actNodeName,
                          value: actValue,
                        );

                        if (isEdit) {
                          // Cập nhật rule cũ
                          rule.name = nameCtrl.text;
                          rule.onTime = onTime;
                          rule.offTime = offTime;
                          rule.days = selectedDays;
                          rule.actions = [newAction];
                        } else {
                          // Thêm rule mới
                          final newId = provider.schedules.isEmpty
                              ? 1
                              : provider.schedules.map((s) => s.id).reduce((a, b) => a > b ? a : b) + 1;
                          final newRule = ScheduleRule(
                            id: newId,
                            name: nameCtrl.text,
                            enable: true,
                            days: selectedDays,
                            onTime: onTime,
                            offTime: offTime,
                            actions: [newAction],
                          );
                          provider.schedules.add(newRule);
                        }

                        // Gửi lưu chéo xuống ESP32
                        provider.saveSchedules(widget.device.topicSub, provider.schedules);
                        Navigator.pop(context);
                      },
                      child: Text(isEdit ? 'Lưu thay đổi' : 'Thêm mới'),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  void _confirmDelete(BuildContext context, AppProvider provider, ScheduleRule rule) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xác nhận xóa'),
        content: Text('Bạn có chắc chắn muốn xóa hẹn giờ "${rule.name}" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
          ),
          TextButton(
            onPressed: () {
              provider.schedules.removeWhere((s) => s.id == rule.id);
              provider.saveSchedules(widget.device.topicSub, provider.schedules);
              Navigator.pop(context);
            },
            child: const Text('Xóa', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }
}
