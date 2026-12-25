import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import '../services/firebase_history_service.dart';
import '../models/node_config.dart';
import 'package:fl_chart/fl_chart.dart';

class HistoryScreen extends StatefulWidget {
  final DeviceConfig device;
  const HistoryScreen({super.key, required this.device});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  final FirebaseHistoryService _apiService = FirebaseHistoryService();
  List<HistoryRecord> _rawRecords = [];
  List<HistoryRecord> _filteredRecords = [];
  bool _isLoading = true;

  NodeConfig? _selectedNode;
  
  @override
  void initState() {
    super.initState();
    if (widget.device.nodes.isNotEmpty) {
      _selectedNode = widget.device.nodes.first;
    }
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });
    final String slaveName = _selectedNode?.slaveName ?? '';
    final data = await _apiService.fetchHistory(slaveName);
    if (!mounted) return;
    setState(() {
      _rawRecords = data;
      _isLoading = false;
      _filterData();
    });
  }

  void _filterData() {
    if (_selectedNode == null) return;
    
    // Lọc ra các bản ghi có chứa dữ liệu của Slave và Node đang chọn
    _filteredRecords = _rawRecords.where((record) {
      final slaveData = record.slavesData[_selectedNode!.slaveName];
      if (slaveData == null || slaveData is! Map) return false;
      return slaveData.containsKey(_selectedNode!.nodeName);
    }).toList();
  }

  String _formatTime(DateTime dt) {
    final h = dt.hour.toString().padLeft(2, '0');
    final m = dt.minute.toString().padLeft(2, '0');
    final s = dt.second.toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatDate(DateTime dt) {
    final d = dt.day.toString().padLeft(2, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final y = dt.year.toString();
    return '$d/$m/$y';
  }

  void _exportCSV() {
    if (_filteredRecords.isEmpty || _selectedNode == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không có dữ liệu để xuất báo cáo!')),
      );
      return;
    }

    final StringBuffer csv = StringBuffer();
    csv.writeln('STT,Ngay,Gio,Thiet_Bi,Thong_So,Gia_Tri,Don_Vi');

    int stt = 1;
    for (final rec in _filteredRecords) {
      final valObj = rec.slavesData[_selectedNode!.slaveName][_selectedNode!.nodeName];
      final dateStr = _formatDate(rec.timestamp);
      final timeStr = _formatTime(rec.timestamp);
      final valStr = valObj?.toString() ?? '';
      csv.writeln('$stt,$dateStr,$timeStr,${_selectedNode!.slaveName},${_selectedNode!.nodeName},$valStr,${_selectedNode!.unit}');
      stt++;
    }

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Row(
          children: const [
            Icon(Icons.file_download_done, color: Colors.green),
            SizedBox(width: 8),
            Text('Xuất Báo Cáo CSV', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Đã trích xuất thành công ${stt - 1} bản ghi dữ liệu.'),
            const SizedBox(height: 8),
            Text('Thông số: ${_selectedNode!.nodeName} (${_selectedNode!.slaveName})', style: const TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.grey.shade300),
              ),
              child: Text(
                csv.toString().split('\n').take(5).join('\n') + '\n...',
                style: const TextStyle(fontFamily: 'monospace', fontSize: 11),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          ElevatedButton.icon(
            style: ElevatedButton.styleFrom(backgroundColor: Colors.blue.shade700),
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: csv.toString()));
              if (ctx.mounted) Navigator.pop(ctx);
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text('✅ Đã sao chép dữ liệu CSV vào bộ nhớ tạm (Clipboard)!'),
                  backgroundColor: Colors.green,
                ),
              );
            },
            icon: const Icon(Icons.copy, color: Colors.white, size: 16),
            label: const Text('Sao chép CSV', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FA),
      appBar: AppBar(
        title: const Text('Lịch sử dữ liệu', style: TextStyle(fontWeight: FontWeight.bold)),
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF1565C0), Color(0xFF0D47A1)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.file_download_outlined, color: Colors.white),
            tooltip: 'Xuất báo cáo CSV',
            onPressed: _exportCSV,
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'Làm mới',
            onPressed: _loadData,
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : widget.device.nodes.isEmpty
              ? const Center(child: Text('Không có Node cảm biến nào để vẽ biểu đồ'))
              : Padding(
                  padding: const EdgeInsets.all(16.0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      // 1. Selector chọn cảm biến
                      _buildSensorSelector(),
                      const SizedBox(height: 16),

                      // 2. Biểu đồ đường (Line Chart)
                      Expanded(
                        flex: 4,
                        child: _buildChartCard(),
                      ),
                      const SizedBox(height: 16),

                      // 3. Danh sách nhật ký dạng bảng
                      Expanded(
                        flex: 3,
                        child: _buildLogListCard(),
                      ),
                    ],
                  ),
                ),
    );
  }

  Widget _buildSensorSelector() {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16.0, vertical: 8.0),
        child: Row(
          children: [
            const Icon(Icons.sensors, color: Colors.blue),
            const SizedBox(width: 12),
            const Text('Chọn thông số:', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(width: 16),
            Expanded(
              child: DropdownButtonHideUnderline(
                child: DropdownButton<NodeConfig>(
                  value: _selectedNode,
                  isExpanded: true,
                  items: widget.device.nodes.map((node) {
                    return DropdownMenuItem<NodeConfig>(
                      value: node,
                      child: Text('${node.label} (${node.slaveName})'),
                    );
                  }).toList(),
                  onChanged: (val) {
                    if (val == null) return;
                    final oldSlave = _selectedNode?.slaveName;
                    setState(() {
                      _selectedNode = val;
                    });
                    if (oldSlave != val.slaveName) {
                      _loadData();
                    } else {
                      setState(() {
                        _filterData();
                      });
                    }
                  },
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildChartCard() {
    if (_filteredRecords.isEmpty) {
      return Card(
        elevation: 2,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        child: const Center(
          child: Text('Không có dữ liệu lịch sử trên Firebase', style: TextStyle(color: Colors.grey)),
        ),
      );
    }

    // Tạo các điểm dữ liệu để vẽ (X là số thứ tự index, Y là giá trị cảm biến)
    final List<FlSpot> spots = [];
    double minY = double.infinity;
    double maxY = double.negativeInfinity;

    for (int i = 0; i < _filteredRecords.length; i++) {
      final rec = _filteredRecords[i];
      final valObj = rec.slavesData[_selectedNode!.slaveName][_selectedNode!.nodeName];
      double val = 0.0;
      if (valObj is num) {
        val = valObj.toDouble();
      } else if (valObj is String) {
        val = double.tryParse(valObj) ?? 0.0;
      }

      spots.add(FlSpot(i.toDouble(), val));
      if (val < minY) minY = val;
      if (val > maxY) maxY = val;
    }

    // Điều chỉnh biên biểu đồ
    if (minY == maxY) {
      minY = minY - 1;
      maxY = maxY + 1;
    } else {
      double diff = maxY - minY;
      minY = minY - (diff * 0.1);
      maxY = maxY + (diff * 0.1);
    }

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.only(right: 20.0, left: 10.0, top: 24.0, bottom: 12.0),
        child: LineChart(
          LineChartData(
            gridData: FlGridData(
              show: true,
              drawVerticalLine: true,
              horizontalInterval: (maxY - minY) / 5,
              verticalInterval: 5,
              getDrawingHorizontalLine: (value) => const FlLine(color: Color(0xFFECEFF1), strokeWidth: 1),
              getDrawingVerticalLine: (value) => const FlLine(color: Color(0xFFECEFF1), strokeWidth: 1),
            ),
            titlesData: FlTitlesData(
              show: true,
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 42,
                  getTitlesWidget: (val, meta) {
                    return Text(
                      val.toStringAsFixed(1),
                      style: const TextStyle(color: Colors.grey, fontSize: 10, fontWeight: FontWeight.bold),
                      textAlign: TextAlign.right,
                    );
                  },
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 24,
                  interval: (_filteredRecords.length / 4).clamp(1, 50).toDouble(),
                  getTitlesWidget: (val, meta) {
                    int idx = val.toInt();
                    if (idx >= 0 && idx < _filteredRecords.length) {
                      final timeStr = _formatTime(_filteredRecords[idx].timestamp);
                      return Text(
                        timeStr.substring(0, 5), // Lấy HH:MM
                        style: const TextStyle(color: Colors.grey, fontSize: 9, fontWeight: FontWeight.bold),
                      );
                    }
                    return const Text('');
                  },
                ),
              ),
            ),
            borderData: FlBorderData(
              show: true,
              border: Border.all(color: const Color(0xFFCFD8DC), width: 1),
            ),
            minX: 0,
            maxX: (_filteredRecords.length - 1).toDouble(),
            minY: minY,
            maxY: maxY,
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: Colors.blue.shade700,
                barWidth: 3,
                isStrokeCapRound: true,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(
                  show: true,
                  color: Colors.blue.shade50.withOpacity(0.5),
                ),
              ),
            ],
            lineTouchData: LineTouchData(
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (spot) => Colors.blue.shade900,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((spot) {
                    final idx = spot.x.toInt();
                    final time = _formatTime(_filteredRecords[idx].timestamp);
                    final date = _formatDate(_filteredRecords[idx].timestamp);
                    return LineTooltipItem(
                      '${spot.y.toStringAsFixed(1)} ${_selectedNode!.unit}\n$date $time',
                      const TextStyle(color: Colors.white, fontSize: 11, fontWeight: FontWeight.bold),
                    );
                  }).toList();
                },
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLogListCard() {
    if (_filteredRecords.isEmpty) {
      return const SizedBox.shrink();
    }

    // Hiển thị lịch sử dạng danh sách bảng từ Mới nhất đến Cũ nhất
    final listLogs = _filteredRecords.reversed.toList();

    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(16),
                topRight: Radius.circular(16),
              ),
            ),
            child: const Row(
              children: [
                Icon(Icons.list_alt, size: 18, color: Colors.blue),
                SizedBox(width: 8),
                Text('Nhật ký dữ liệu', style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14)),
              ],
            ),
          ),
          Expanded(
            child: ListView.builder(
              itemCount: listLogs.length,
              itemBuilder: (context, index) {
                final rec = listLogs[index];
                final valObj = rec.slavesData[_selectedNode!.slaveName][_selectedNode!.nodeName];
                String valStr = '--';
                if (valObj != null) {
                  valStr = '${valObj.toString()} ${_selectedNode!.unit}'.trim();
                }

                return Container(
                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    border: Border(bottom: BorderSide(color: Colors.grey.shade100)),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 6),
                          Text(_formatDate(rec.timestamp), style: const TextStyle(fontSize: 13)),
                          const SizedBox(width: 12),
                          Icon(Icons.access_time, size: 14, color: Colors.grey.shade500),
                          const SizedBox(width: 6),
                          Text(_formatTime(rec.timestamp), style: const TextStyle(fontSize: 13)),
                        ],
                      ),
                      Text(
                        valStr,
                        style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14, color: Colors.black87),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
