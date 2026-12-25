import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';
import '../models/mqtt_config.dart';
import '../models/node_config.dart';

class StorageService {
  static const _keyMqttConfig = 'mqtt_config';
  static const _keyDevices = 'devices';

  // MQTT Config
  Future<void> saveMqttConfig(MqttConfig config) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyMqttConfig, config.toJson());
  }

  Future<MqttConfig?> loadMqttConfig() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyMqttConfig);
    if (json == null) return null;
    return MqttConfig.fromJson(json);
  }

  // Devices
  Future<void> saveDevices(List<DeviceConfig> devices) async {
    final prefs = await SharedPreferences.getInstance();
    final json = jsonEncode(devices.map((d) => d.toMap()).toList());
    await prefs.setString(_keyDevices, json);
  }

  Future<List<DeviceConfig>> loadDevices() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyDevices);
    if (json == null) return [];
    final list = jsonDecode(json) as List<dynamic>;
    return list.map((d) => DeviceConfig.fromMap(d as Map<String, dynamic>)).toList();
  }

  // Live Values
  static const _keyLiveValues = 'live_values';

  Future<void> saveLiveValues(Map<String, dynamic> values) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyLiveValues, jsonEncode(values));
  }

  Future<Map<String, dynamic>> loadLiveValues() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyLiveValues);
    if (json == null) return {};
    try {
      return jsonDecode(json) as Map<String, dynamic>;
    } catch (_) {
      return {};
    }
  }

  // Alert History
  static const _keyAlertHistory = 'alert_history';

  Future<void> saveAlerts(List<Map<String, dynamic>> alerts) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_keyAlertHistory, jsonEncode(alerts));
  }

  Future<List<Map<String, dynamic>>> loadAlerts() async {
    final prefs = await SharedPreferences.getInstance();
    final json = prefs.getString(_keyAlertHistory);
    if (json == null) return [];
    try {
      final list = jsonDecode(json) as List<dynamic>;
      return list.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return [];
    }
  }
}
