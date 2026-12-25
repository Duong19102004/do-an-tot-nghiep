import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/node_config.dart';
import '../providers/app_provider.dart';

class DeviceListScreen extends StatelessWidget {
  const DeviceListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Tùy chỉnh hiển thị'),
        actions: [
          Consumer<AppProvider>(
            builder: (context, provider, _) => IconButton(
              icon: const Icon(Icons.sync),
              tooltip: 'Đồng bộ từ Gateway',
              onPressed: () {
                if (provider.isConnected) {
                  provider.requestConfig();
                  provider.cleanOfflineNodes();
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Đang đồng bộ lại cấu hình từ Gateway...')),
                  );
                } else {
                  ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Chưa kết nối MQTT')),
                  );
                }
              },
            ),
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          if (provider.devices.isEmpty) {
            return Center(
              child: Padding(
                padding: const EdgeInsets.all(32),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.blue.shade50,
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.sync, size: 48, color: Colors.blue.shade300),
                    ),
                    const SizedBox(height: 20),
                    const Text('Chưa có thiết bị',
                        style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
                    const SizedBox(height: 8),
                    Text(
                      'Danh sách Slave/Node sẽ tự động đồng bộ từ ESP32 khi kết nối MQTT.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 14, color: Colors.grey.shade500),
                    ),
                    Text(
                      'Khi kết nối MQTT, cấu hình sẽ tự động đồng bộ từ ESP32.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: Colors.grey.shade400),
                    ),
                  ],
                ),
              ),
            );
          }

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              // Thông báo
              Container(
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade100),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline, color: Colors.blue.shade400, size: 20),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'Cấu hình Slave/Node được quản lý trên Web ESP32. Tại đây bạn chỉ sửa tên hiển thị và đơn vị.',
                        style: TextStyle(fontSize: 12, color: Colors.blue.shade700),
                      ),
                    ),
                  ],
                ),
              ),

              // Danh sách device
              ...provider.devices.map((device) {
                // Nhóm nodes theo slaveName
                final slaveGroups = <String, List<NodeConfig>>{};
                for (final node in device.nodes) {
                  slaveGroups.putIfAbsent(node.slaveName, () => []).add(node);
                }

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Device header
                    Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
                            ),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: const Icon(Icons.router, color: Colors.white, size: 22),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(device.label,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                              Text(
                                '${device.nodes.length} nodes · Slave: ${device.slaveName.isNotEmpty ? device.slaveName : (device.id.startsWith("slave_") ? device.id.substring(6) : device.id)}',
                                style: TextStyle(color: Colors.grey.shade500, fontSize: 12),
                              ),
                            ],
                          ),
                        ),
                        // Nút sửa tên device
                        IconButton(
                          icon: Icon(Icons.edit_outlined, color: Colors.blue.shade400, size: 20),
                          tooltip: 'Sửa tên thiết bị',
                          onPressed: () => _editDeviceLabel(context, provider, device),
                        ),
                        // Nút xóa toàn bộ thiết bị khỏi App
                        IconButton(
                          icon: Icon(Icons.delete_outline, color: Colors.red.shade400, size: 20),
                          tooltip: 'Xóa thiết bị khỏi App',
                          onPressed: () => _confirmDeleteDevice(context, provider, device),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Danh sách nodes theo slave
                    if (device.nodes.isEmpty)
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: Colors.grey.shade200),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.info_outline, size: 16, color: Colors.grey.shade400),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                'Chưa có node nào được cấu hình trên Web.',
                                style: TextStyle(fontSize: 12, color: Colors.grey.shade500),
                              ),
                            ),
                          ],
                        ),
                      )
                    else
                      ...slaveGroups.entries.map((entry) {
                        final slaveName = entry.key;
                        final nodes = entry.value;

                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // Slave header
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                              margin: const EdgeInsets.only(bottom: 8),
                              decoration: BoxDecoration(
                                color: Colors.green.shade50,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.memory, size: 16, color: Colors.green.shade600),
                                  const SizedBox(width: 8),
                                  Text(slaveName,
                                      style: TextStyle(
                                        fontWeight: FontWeight.w600,
                                        fontSize: 13,
                                        color: Colors.green.shade700,
                                      )),
                                  const Spacer(),
                                  Text('${nodes.length} nodes',
                                      style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                                ],
                              ),
                            ),

                            // Node list
                            ...nodes.map((node) => Container(
                              margin: const EdgeInsets.only(bottom: 6),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: Colors.grey.shade200),
                              ),
                              child: ListTile(
                                dense: true,
                                leading: Icon(
                                  node.writable ? Icons.toggle_on : Icons.sensors,
                                  color: node.writable ? Colors.orange.shade400 : Colors.blue.shade400,
                                  size: 24,
                                ),
                                title: Text(node.label,
                                    style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                                subtitle: Text(
                                  '${node.nodeName}${node.unit.isNotEmpty ? " · ${node.unit}" : ""}',
                                  style: TextStyle(color: Colors.grey.shade500, fontSize: 11),
                                ),
                                trailing: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    IconButton(
                                      icon: Icon(Icons.edit_outlined, size: 18, color: Colors.blue.shade300),
                                      tooltip: 'Sửa hiển thị',
                                      onPressed: () => _editNodeDisplay(context, provider, device, node),
                                    ),
                                    IconButton(
                                      icon: Icon(Icons.delete_outline, size: 18, color: Colors.red.shade300),
                                      tooltip: 'Xóa node khỏi App',
                                      onPressed: () => _confirmDeleteNode(context, provider, device, node),
                                    ),
                                  ],
                                ),
                              ),
                            )),
                            const SizedBox(height: 8),
                          ],
                        );
                      }),
                  ],
                );
              }),
            ],
          );
        },
      ),
    );
  }

  // Sửa tên hiển thị của device
  void _editDeviceLabel(BuildContext context, AppProvider provider, DeviceConfig device) {
    final labelCtrl = TextEditingController(text: device.label);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.edit, size: 20, color: Colors.blue),
            SizedBox(width: 8),
            Text('Sửa tên thiết bị', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: TextField(
          controller: labelCtrl,
          autofocus: true,
          decoration: InputDecoration(
            labelText: 'Tên hiển thị',
            hintText: 'Ví dụ: Phòng máy',
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
            filled: true,
            fillColor: Colors.grey.shade50,
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            onPressed: () {
              if (labelCtrl.text.trim().isNotEmpty) {
                final updated = DeviceConfig(
                  id: device.id,
                  slaveName: device.slaveName,
                  label: labelCtrl.text.trim(),
                  topicPub: device.topicPub,
                  topicSub: device.topicSub,
                  nodes: device.nodes,
                );
                provider.updateDevice(updated);
                Navigator.pop(context);
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  // Sửa label, unit, quyền ghi và loại hiển thị của node
  void _editNodeDisplay(BuildContext context, AppProvider provider, DeviceConfig device, NodeConfig node) {
    final labelCtrl = TextEditingController(text: node.label);
    final unitCtrl = TextEditingController(text: node.unit);
    bool writable = node.writable;
    WidgetType widgetType = node.widgetType;

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
          title: Row(
            children: [
              const Icon(Icons.edit, size: 20, color: Colors.blue),
              const SizedBox(width: 8),
              Expanded(
                child: Text('Sửa hiển thị: ${node.nodeName}',
                    style: const TextStyle(fontSize: 15), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Thông tin gốc
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade100,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline, size: 16, color: Colors.grey.shade500),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          'Slave: ${node.slaveName}\nNode: ${node.nodeName}',
                          style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                TextField(
                  controller: labelCtrl,
                  decoration: InputDecoration(
                    labelText: 'Tên hiển thị',
                    hintText: 'Ví dụ: Nhiệt độ phòng',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: unitCtrl,
                  decoration: InputDecoration(
                    labelText: 'Đơn vị',
                    hintText: 'Ví dụ: °C, %, RPM',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    filled: true,
                    fillColor: Colors.grey.shade50,
                  ),
                ),
                const SizedBox(height: 12),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Cho phép điều khiển (Ghi)', style: TextStyle(fontSize: 14)),
                  subtitle: const Text('Hiển thị nút điều khiển hoặc công tắc', style: TextStyle(fontSize: 11, color: Colors.grey)),
                  value: writable,
                  onChanged: (val) {
                    setDialogState(() {
                      writable = val;
                      if (writable && (node.nodeName.toLowerCase().contains('coil') || node.nodeName.toLowerCase().contains('relay'))) {
                        widgetType = WidgetType.toggle;
                      }
                    });
                  },
                ),
                if (writable) ...[
                  const SizedBox(height: 8),
                  const Text('Kiểu hiển thị điều khiển:', style: TextStyle(fontSize: 13, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 6),
                  DropdownButtonFormField<WidgetType>(
                    value: widgetType,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: WidgetType.toggle,
                        child: Text('Công tắc gạt (Bật / Tắt)'),
                      ),
                      DropdownMenuItem(
                        value: WidgetType.text,
                        child: Text('Nút chỉnh số (Setpoint / Nhập)'),
                      ),
                    ],
                    onChanged: (val) {
                      if (val != null) setDialogState(() => widgetType = val);
                    },
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
            ),
            TextButton.icon(
              onPressed: () {
                Navigator.pop(context);
                _confirmDeleteNode(context, provider, device, node);
              },
              icon: const Icon(Icons.delete_outline, size: 16, color: Colors.red),
              label: const Text('Xóa node', style: TextStyle(color: Colors.red)),
            ),
            ElevatedButton(
              onPressed: () {
                final updatedNode = NodeConfig(
                  slaveName: node.slaveName,
                  nodeName: node.nodeName,
                  label: labelCtrl.text.trim().isNotEmpty ? labelCtrl.text.trim() : node.nodeName,
                  unit: unitCtrl.text.trim(),
                  decimals: node.decimals,
                  widgetType: widgetType,
                  writable: writable,
                );

                final updatedNodes = device.nodes.map((n) {
                  return n.key == node.key ? updatedNode : n;
                }).toList();

                final updatedDevice = DeviceConfig(
                  id: device.id,
                  slaveName: device.slaveName,
                  label: device.label,
                  topicPub: device.topicPub,
                  topicSub: device.topicSub,
                  nodes: updatedNodes,
                );

                provider.updateDevice(updatedDevice);
                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('✅ Đã cập nhật')),
                );
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  // Hộp thoại xác nhận xóa node
  void _confirmDeleteNode(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
    NodeConfig node,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.delete_outline, color: Colors.red),
            SizedBox(width: 8),
            Text('Xóa node khỏi App', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Text('Bạn có chắc muốn xóa "${node.label}" (${node.nodeName}) khỏi danh sách hiển thị?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              provider.removeNode(device.id, node.key);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(content: Text('🗑️ Đã xóa node "${node.label}" khỏi App')),
              );
            },
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
  }

  // Hộp thoại xác nhận xóa thiết bị
  void _confirmDeleteDevice(
    BuildContext context,
    AppProvider provider,
    DeviceConfig device,
  ) {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.red, size: 24),
            SizedBox(width: 8),
            Text('Xóa thiết bị khỏi App', style: TextStyle(fontSize: 16)),
          ],
        ),
        content: Text('Bạn có chắc muốn xóa thiết bị "${device.label}"? Mọi dữ liệu đo và trạng thái của thiết bị này sẽ được dọn dẹp sạch sẽ.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('Hủy', style: TextStyle(color: Colors.grey.shade600)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            onPressed: () {
              provider.removeDevice(device.id);
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('🗑️ Đã xóa thiết bị "${device.label}" khỏi App'),
                  backgroundColor: Colors.red.shade700,
                ),
              );
            },
            child: const Text('Xóa thiết bị'),
          ),
        ],
      ),
    );
  }
}
