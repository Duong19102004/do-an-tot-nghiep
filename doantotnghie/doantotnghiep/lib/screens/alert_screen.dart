import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/app_provider.dart';
import '../utils/alert_formatter.dart';

class AlertScreen extends StatelessWidget {
  const AlertScreen({super.key});

  static ({IconData icon, Color primary, Color bgLight}) _categoryStyle(AlertCategory category) {
    switch (category) {
      case AlertCategory.fire:
        return (
          icon: Icons.local_fire_department_rounded,
          primary: Colors.red.shade800,
          bgLight: Colors.red.shade50,
        );
      case AlertCategory.current:
        return (
          icon: Icons.electric_bolt_rounded,
          primary: Colors.deepOrange.shade800,
          bgLight: Colors.orange.shade50,
        );
      case AlertCategory.temperature:
        return (
          icon: Icons.thermostat_rounded,
          primary: Colors.red.shade700,
          bgLight: Colors.red.shade50,
        );
      case AlertCategory.humidity:
        return (
          icon: Icons.water_drop_rounded,
          primary: Colors.blue.shade800,
          bgLight: Colors.blue.shade50,
        );
      case AlertCategory.gas:
        return (
          icon: Icons.cloud_outlined,
          primary: Colors.orange.shade900,
          bgLight: Colors.orange.shade50,
        );
      case AlertCategory.pressure:
        return (
          icon: Icons.compress_rounded,
          primary: Colors.purple.shade800,
          bgLight: Colors.purple.shade50,
        );
      case AlertCategory.water:
        return (
          icon: Icons.waves_rounded,
          primary: Colors.teal.shade800,
          bgLight: Colors.teal.shade50,
        );
      case AlertCategory.generic:
        return (
          icon: Icons.warning_amber_rounded,
          primary: Colors.orange.shade800,
          bgLight: Colors.orange.shade50,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Row(
          children: [
            Icon(Icons.warning_amber_rounded, color: Colors.white),
            SizedBox(width: 8),
            Text('Cảnh báo', style: TextStyle(fontWeight: FontWeight.bold)),
          ],
        ),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFD32F2F), Color(0xFFB71C1C)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          Consumer<AppProvider>(
            builder: (context, provider, _) {
              if (provider.alerts.isEmpty) return const SizedBox();
              return TextButton.icon(
                onPressed: () => provider.clearAlerts(),
                icon: const Icon(Icons.delete_sweep, color: Colors.white),
                label: const Text('Xóa hết', style: TextStyle(color: Colors.white)),
              );
            },
          ),
        ],
      ),
      body: Consumer<AppProvider>(
        builder: (context, provider, _) {
          if (provider.alerts.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    padding: const EdgeInsets.all(24),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.check_circle_outline, size: 64, color: Colors.green.shade400),
                  ),
                  const SizedBox(height: 20),
                  const Text('Không có cảnh báo',
                      style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  Text('Hệ thống đang hoạt động bình thường',
                      style: TextStyle(color: Colors.grey.shade500)),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.symmetric(vertical: 12),
            itemCount: provider.alerts.length,
            itemBuilder: (context, index) {
              final alert = provider.alerts[index];
              final formatted = AlertFormatter.format(alert, devices: provider.devices);
              final style = _categoryStyle(formatted.category);
              final time = alert['time']?.toString() ?? '';
              final timeShort = time.length > 19 ? time.substring(0, 19) : time;

              final titleVi = formatted.cardTitle;
              final iconData = style.icon;
              final primaryColor = style.primary;
              final bgLight = style.bgLight;
              final roomVi = formatted.roomDisplay;
              final msg = formatted.customMessage;
              final isCritical = formatted.isCritical;
              final nodeLabel = formatted.nodeDisplay.isNotEmpty &&
                      formatted.nodeName.isNotEmpty &&
                      formatted.nodeDisplay != formatted.nodeName
                  ? '${formatted.nodeDisplay} (${formatted.nodeName})'
                  : (formatted.nodeDisplay.isNotEmpty ? formatted.nodeDisplay : formatted.nodeName);

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(16),
                  color: Colors.white,
                  border: Border.all(color: isCritical ? Colors.red.shade300 : Colors.grey.shade300, width: isCritical ? 1.5 : 1),
                  boxShadow: [
                    BoxShadow(
                      color: isCritical ? Colors.red.withOpacity(0.08) : Colors.black.withOpacity(0.04),
                      blurRadius: 6,
                      offset: const Offset(0, 3),
                    ),
                  ],
                ),
                child: Padding(
                  padding: const EdgeInsets.all(14),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: bgLight,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(iconData, color: primaryColor, size: 28),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    titleVi,
                                    style: TextStyle(
                                      fontWeight: FontWeight.bold,
                                      fontSize: 14,
                                      color: primaryColor,
                                    ),
                                  ),
                                ),
                                if (isCritical)
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: Colors.red.shade600,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text('KHẨN CẤP',
                                        style: TextStyle(color: Colors.white, fontSize: 9, fontWeight: FontWeight.bold)),
                                  ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            if (roomVi.isNotEmpty)
                              Row(
                                children: [
                                  Icon(Icons.location_on_outlined, size: 14, color: Colors.grey.shade700),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      roomVi,
                                      style: TextStyle(fontSize: 13, fontWeight: FontWeight.w500, color: Colors.grey.shade800),
                                    ),
                                  ),
                                ],
                              ),
                            if (msg != null && msg.isNotEmpty) ...[
                              const SizedBox(height: 3),
                              Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(Icons.info_outline, size: 14, color: Colors.blueGrey.shade600),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      msg,
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade800, fontWeight: FontWeight.w500),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (nodeLabel.isNotEmpty) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.developer_board, size: 13, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Expanded(
                                    child: Text(
                                      'Cảm biến: $nodeLabel',
                                      style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                            if (formatted.measuredDisplay != null) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.speed_rounded, size: 14, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Giá trị đo: ${formatted.measuredDisplay}',
                                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: Colors.grey.shade800),
                                  ),
                                ],
                              ),
                            ],
                            if (formatted.thresholdDisplay != null) ...[
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  Icon(Icons.tune_rounded, size: 14, color: Colors.grey.shade600),
                                  const SizedBox(width: 4),
                                  Text(
                                    'Ngưỡng cài đặt: ${formatted.thresholdDisplay}',
                                    style: TextStyle(fontSize: 12, color: Colors.grey.shade700),
                                  ),
                                ],
                              ),
                            ],
                            const SizedBox(height: 6),
                            Row(
                              children: [
                                Icon(Icons.access_time, size: 12, color: Colors.grey.shade400),
                                const SizedBox(width: 4),
                                Text(timeShort,
                                    style: TextStyle(fontSize: 11, color: Colors.grey.shade500)),
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
