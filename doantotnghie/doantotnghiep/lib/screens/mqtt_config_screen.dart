import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/mqtt_config.dart';
import '../providers/app_provider.dart';

class MqttConfigScreen extends StatefulWidget {
  const MqttConfigScreen({super.key});

  @override
  State<MqttConfigScreen> createState() => _MqttConfigScreenState();
}

class _MqttConfigScreenState extends State<MqttConfigScreen> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController _brokerCtrl;
  late TextEditingController _portCtrl;
  late TextEditingController _clientIdCtrl;
  late TextEditingController _usernameCtrl;
  late TextEditingController _passwordCtrl;
  late TextEditingController _topicPubCtrl;
  late TextEditingController _topicSubCtrl;
  late TextEditingController _topicAlertCtrl;
  late TextEditingController _certificateCtrl;
  bool _useTLS = false;

  @override
  void initState() {
    super.initState();
    final config = context.read<AppProvider>().mqttConfig;
    _brokerCtrl = TextEditingController(text: config.broker);
    _portCtrl = TextEditingController(text: config.port.toString());
    _clientIdCtrl = TextEditingController(text: config.clientId);
    _usernameCtrl = TextEditingController(text: config.username);
    _passwordCtrl = TextEditingController(text: config.password);
    _topicPubCtrl = TextEditingController(text: config.topicPub);
    _topicSubCtrl = TextEditingController(text: config.topicSub);
    _topicAlertCtrl = TextEditingController(text: config.topicAlert);
    _certificateCtrl = TextEditingController(text: config.certificate ?? '');
    _useTLS = config.useTLS;
  }

  @override
  void dispose() {
    _brokerCtrl.dispose();
    _portCtrl.dispose();
    _clientIdCtrl.dispose();
    _usernameCtrl.dispose();
    _passwordCtrl.dispose();
    _topicPubCtrl.dispose();
    _topicSubCtrl.dispose();
    _topicAlertCtrl.dispose();
    _certificateCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Cấu hình MQTT'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            TextFormField(
              controller: _brokerCtrl,
              decoration: const InputDecoration(
                labelText: 'Broker',
                hintText: 'broker.hivemq.com',
                border: OutlineInputBorder(),
              ),
              validator: (v) => v!.isEmpty ? 'Nhập broker' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _portCtrl,
              decoration: const InputDecoration(
                labelText: 'Port',
                hintText: '1883',
                border: OutlineInputBorder(),
              ),
              keyboardType: TextInputType.number,
              validator: (v) => v!.isEmpty ? 'Nhập port' : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _clientIdCtrl,
              decoration: const InputDecoration(
                labelText: 'Client ID (optional)',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            SwitchListTile(
              title: const Text('Dùng TLS/SSL'),
              value: _useTLS,
              onChanged: (v) => setState(() => _useTLS = v),
            ),
            if (_useTLS) ...[
              const SizedBox(height: 8),
              const Text('Certificate (PEM) - Optional', style: TextStyle(fontSize: 12, color: Colors.grey)),
              const SizedBox(height: 4),
              TextFormField(
                controller: _certificateCtrl,
                decoration: const InputDecoration(
                  hintText: '-----BEGIN CERTIFICATE-----\n...\n-----END CERTIFICATE-----',
                  border: OutlineInputBorder(),
                  helperText: 'Để trống nếu broker dùng Let\'s Encrypt',
                ),
                maxLines: 5,
              ),
            ],
            const Divider(),
            const Text('Authentication (optional)', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _usernameCtrl,
              decoration: const InputDecoration(
                labelText: 'Username',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _passwordCtrl,
              decoration: const InputDecoration(
                labelText: 'Password',
                border: OutlineInputBorder(),
              ),
              obscureText: true,
            ),
            const Divider(height: 32),
            const Text('Topics', style: TextStyle(fontWeight: FontWeight.bold)),
            const SizedBox(height: 8),
            TextFormField(
              controller: _topicPubCtrl,
              decoration: const InputDecoration(
                labelText: 'Publish Topic (nhận data)',
                hintText: 'modbus/data',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _topicSubCtrl,
              decoration: const InputDecoration(
                labelText: 'Subscribe Topic (ghi xuống)',
                hintText: 'modbus/write',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _topicAlertCtrl,
              decoration: const InputDecoration(
                labelText: 'Alert Topic (nhận cảnh báo)',
                hintText: 'modbus/alert',
                border: OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 24),
            ElevatedButton.icon(
              onPressed: _save,
              icon: const Icon(Icons.save),
              label: const Text('Lưu & Kết nối'),
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.all(16),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    final config = MqttConfig(
      broker: _brokerCtrl.text.trim(),
      port: int.parse(_portCtrl.text),
      clientId: _clientIdCtrl.text.trim(),
      username: _usernameCtrl.text.trim(),
      password: _passwordCtrl.text.trim(),
      useTLS: _useTLS,
      topicPub: _topicPubCtrl.text.trim(),
      topicSub: _topicSubCtrl.text.trim(),
      topicAlert: _topicAlertCtrl.text.trim(),
      certificate: _certificateCtrl.text.trim().isEmpty ? null : _certificateCtrl.text.trim(),
    );

    final provider = context.read<AppProvider>();
    await provider.saveMqttConfig(config);

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đang kết nối...')),
      );
    }

    final success = await provider.connectMqtt();

    if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(success ? '✅ Kết nối thành công!' : '❌ Kết nối thất bại'),
        ),
      );
      if (success) Navigator.pop(context);
    }
  }
}
