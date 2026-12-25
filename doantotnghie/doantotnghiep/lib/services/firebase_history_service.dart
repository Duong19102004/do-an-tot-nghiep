import 'dart:convert';
import 'package:http/http.dart' as http;

class HistoryRecord {
  final DateTime timestamp;
  final Map<String, dynamic> slavesData;

  HistoryRecord({required this.timestamp, required this.slavesData});
}

class FirebaseHistoryService {
  final String dbUrl = 'https://doantotnghiep-90b4b-default-rtdb.asia-southeast1.firebasedatabase.app';

  // Lấy dữ liệu lịch sử từ Realtime Database của một Slave cụ thể
  // Lấy tối đa 50 bản ghi gần nhất theo khóa tự tăng (mốc thời gian milliseconds)
  Future<List<HistoryRecord>> fetchHistory(String slaveName) async {
    if (slaveName.isEmpty) return [];

    final url = Uri.parse(
      '$dbUrl/telemetry/$slaveName.json?orderBy="\$key"&limitToLast=50'
    );

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        return _parseRTDBResponse(response.body, slaveName);
      } else {
        print('[FIREBASE RTDB API] Error status: ${response.statusCode}');
        return [];
      }
    } catch (e) {
      print('[FIREBASE RTDB API] Exception: $e');
      return [];
    }
  }

  List<HistoryRecord> _parseRTDBResponse(String jsonStr, String slaveName) {
    final List<HistoryRecord> records = [];
    try {
      final decoded = jsonDecode(jsonStr);
      if (decoded == null || decoded is! Map<String, dynamic>) return [];

      // Sắp xếp các key (Mốc thời gian) để đảm bảo thứ tự tăng dần (cũ đến mới)
      final List<String> sortedKeys = decoded.keys.toList()..sort();

      for (var key in sortedKeys) {
        final recordMap = decoded[key] as Map<String, dynamic>?;
        if (recordMap == null) continue;

        // Lấy thời gian ghi nhận (timestamp dạng milliseconds)
        DateTime timestamp = DateTime.now();
        if (recordMap.containsKey('timestamp')) {
          final tsVal = recordMap['timestamp'];
          if (tsVal is num) {
            timestamp = DateTime.fromMillisecondsSinceEpoch(tsVal.toInt()).toLocal();
          } else if (tsVal is String) {
            timestamp = DateTime.tryParse(tsVal)?.toLocal() ?? timestamp;
          }
        }

        // Tạo cấu trúc slavesData khớp với history_screen.dart:
        // slavesData = { "Tên_Slave": { "Temp": 28.5, "Hum": 60 } }
        final Map<String, dynamic> slavesData = {
          slaveName: recordMap
        };

        records.add(HistoryRecord(timestamp: timestamp, slavesData: slavesData));
      }
    } catch (e) {
      print('[FIREBASE RTDB API] Parse error: $e');
    }
    // Trả về danh sách đã được sắp xếp từ cũ đến mới để vẽ biểu đồ
    return records;
  }
}
