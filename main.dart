import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:http/http.dart' as http;

const blue = Color(0xFF2878E5);
const background = Color(0xFFF6F8FB);
const ink = Color(0xFF202735);
const muted = Color(0xFF8992A0);

void main() => runApp(const DroneMonitorApp());

class DroneMonitorApp extends StatelessWidget {
  const DroneMonitorApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'SlaveBe',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          useMaterial3: true,
          textTheme: GoogleFonts.ubuntuTextTheme(),
          scaffoldBackgroundColor: background,
          colorScheme: ColorScheme.fromSeed(seedColor: blue),
          appBarTheme: const AppBarTheme(
            backgroundColor: background,
            foregroundColor: ink,
            elevation: 0,
            centerTitle: false,
          ),
        ),
        home: const DashboardPage(),
      );
}

class Device {
  const Device({required this.id, required this.name, required this.firmware,
    required this.lastSeen, required this.online, required this.status});
  final String id, name, firmware, lastSeen;
  final bool online;
  final Map<String, dynamic> status;

  factory Device.fromJson(Map<String, dynamic> json) => Device(
        id: '${json['device_id'] ?? ''}', name: '${json['name'] ?? 'Device'}',
        firmware: '${json['firmware'] ?? '—'}', lastSeen: '${json['last_seen'] ?? ''}',
        online: json['online'] == true,
        status: Map<String, dynamic>.from(json['status'] is Map ? json['status'] : {}),
      );
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final _urlController = TextEditingController();
  final _keyController = TextEditingController();
  String? _baseUrl, _apiKey, _error;
  List<Device> _devices = [];
  bool _loading = false;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _showSettings());
    _timer = Timer.periodic(const Duration(seconds: 5), (_) => _load());
  }

  @override
  void dispose() {
    _timer?.cancel(); _urlController.dispose(); _keyController.dispose(); super.dispose();
  }

  Future<void> _showSettings() async {
    _urlController.text = _baseUrl ?? '';
    _keyController.text = _apiKey ?? '';
    await showDialog<void>(context: context, builder: (dialogContext) => AlertDialog(
      backgroundColor: Colors.white,
      title: const Text('Connect backend', style: TextStyle(fontWeight: FontWeight.w700)),
      content: SizedBox(width: 420, child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: _urlController, keyboardType: TextInputType.url,
          decoration: const InputDecoration(labelText: 'Backend URL', hintText: 'https://your-user.pythonanywhere.com')),
        const SizedBox(height: 12),
        TextField(controller: _keyController, obscureText: true,
          decoration: const InputDecoration(labelText: 'Dashboard API key')),
        const SizedBox(height: 8),
        const Text('Use your HTTPS backend address. The key stays in memory until you close the app.',
          style: TextStyle(color: muted, fontSize: 12)),
      ])),
      actions: [TextButton(onPressed: () => Navigator.pop(dialogContext), child: const Text('Cancel')),
        FilledButton(onPressed: () {
          final url = _urlController.text.trim().replaceFirst(RegExp(r'/$'), '');
          final key = _keyController.text.trim();
          if (url.isEmpty || key.isEmpty) return;
          setState(() { _baseUrl = url; _apiKey = key; _error = null; });
          Navigator.pop(dialogContext); _load();
        }, child: const Text('Connect'))],
    ));
  }

  Future<void> _load() async {
    if (_baseUrl == null || _apiKey == null || _loading) return;
    setState(() => _loading = true);
    try {
      final response = await http.get(Uri.parse('$_baseUrl/api/devices'),
        headers: {'X-API-Key': _apiKey!, 'Cache-Control': 'no-cache'}).timeout(const Duration(seconds: 8));
      if (response.statusCode != 200) {
        throw Exception(response.statusCode == 401
            ? 'Dashboard API key rejected. Open settings to update it.'
            : 'Backend returned ${response.statusCode}.');
      }
      final body = jsonDecode(response.body) as Map<String, dynamic>;
      final devices = (body['devices'] as List? ?? []).map((item) => Device.fromJson(Map<String, dynamic>.from(item))).toList();
      if (mounted) setState(() { _devices = devices; _error = null; });
    } catch (error) {
      if (mounted) setState(() => _error = error.toString().replaceFirst('Exception: ', ''));
    } finally { if (mounted) setState(() => _loading = false); }
  }

  @override
  Widget build(BuildContext context) {
    final online = _devices.where((d) => d.online).length;
    return Scaffold(
      appBar: AppBar(title: Row(children: [
        ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.asset('assets/logo.jpg', width: 32, height: 32, fit: BoxFit.cover)),
        const SizedBox(width: 10), const Text('SlaveBe', style: TextStyle(fontWeight: FontWeight.w700)),
      ]), actions: [IconButton(onPressed: _showSettings, icon: const Icon(Icons.tune_rounded), tooltip: 'Backend settings'),
        IconButton(onPressed: _load, icon: const Icon(Icons.refresh_rounded), tooltip: 'Refresh')]),
      body: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(20, 16, 20, 32), children: [
        const Text('FLEET MONITOR', style: TextStyle(fontSize: 10, letterSpacing: 1.4, color: muted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8), const Text('Good day', style: TextStyle(fontSize: 29, color: ink, fontWeight: FontWeight.w700)),
        const SizedBox(height: 5), const Text('A clear view of your registered devices.', style: TextStyle(color: muted, fontSize: 13)),
        const SizedBox(height: 20),
        LayoutBuilder(builder: (context, constraints) {
          final count = constraints.maxWidth > 700 ? 3 : 1;
          return GridView.count(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), crossAxisCount: count,
            crossAxisSpacing: 12, mainAxisSpacing: 12, childAspectRatio: count == 1 ? 3.0 : 1.45,
            children: [_MetricCard(label: 'TOTAL DEVICES', value: '${_devices.length}', note: 'Registered in workspace', icon: Icons.settings_input_antenna_rounded, tint: blue),
              _MetricCard(label: 'ONLINE NOW', value: '$online', note: 'Recent heartbeat received', icon: Icons.check_circle_outline_rounded, tint: const Color(0xFF159768)),
              _MetricCard(label: 'OFFLINE', value: '${_devices.length - online}', note: 'No recent heartbeat', icon: Icons.radio_button_unchecked_rounded, tint: muted)],
          );
        }),
        const SizedBox(height: 18),
        Container(padding: const EdgeInsets.all(18), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE9EDF2)), borderRadius: BorderRadius.circular(14)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Devices', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, color: ink)),
            const SizedBox(height: 5), const Text('Connection status and latest heartbeat', style: TextStyle(fontSize: 12, color: muted)),
            if (_error != null) Padding(padding: const EdgeInsets.only(top: 14), child: Text(_error!, style: const TextStyle(color: Color(0xFFC34646), fontSize: 12))),
            if (_devices.isEmpty) Padding(padding: const EdgeInsets.symmetric(vertical: 38), child: Center(child: Column(children: [
              Icon(_baseUrl == null ? Icons.link_rounded : Icons.sensors_off_rounded, color: const Color(0xFFB4BDC9), size: 30),
              const SizedBox(height: 10), Text(_baseUrl == null ? 'Connect your backend to see real devices.' : 'No device has sent a heartbeat yet.', textAlign: TextAlign.center, style: const TextStyle(color: muted, fontSize: 12)),
              if (_baseUrl == null) TextButton(onPressed: _showSettings, child: const Text('Set up connection')),
            ]))) else ..._devices.map(_DeviceTile.new),
            if (_loading) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator(minHeight: 2)),
          ])),
      ])),
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({required this.label, required this.value, required this.note, required this.icon, required this.tint});
  final String label, value, note; final IconData icon; final Color tint;
  @override
  Widget build(BuildContext context) => Container(padding: const EdgeInsets.all(17), decoration: BoxDecoration(color: Colors.white,
    border: Border.all(color: const Color(0xFFE9EDF2)), borderRadius: BorderRadius.circular(13), boxShadow: const [BoxShadow(color: Color(0x0827364B), blurRadius: 12)]),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
      Text(label, style: const TextStyle(fontSize: 9, letterSpacing: 1, color: muted, fontWeight: FontWeight.w700)),
      Icon(icon, color: tint, size: 18)]), const Spacer(), Text(value, style: const TextStyle(fontSize: 29, fontWeight: FontWeight.w700, color: ink)),
      Text(note, style: const TextStyle(fontSize: 10, color: muted))]));
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile(this.device); final Device device;
  @override
  Widget build(BuildContext context) => Container(margin: const EdgeInsets.only(top: 12), padding: const EdgeInsets.all(13),
    decoration: BoxDecoration(color: const Color(0xFFFAFBFD), borderRadius: BorderRadius.circular(10)),
    child: Row(children: [Icon(Icons.memory_rounded, color: blue.withValues(alpha: .75), size: 19), const SizedBox(width: 11),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(device.name, style: const TextStyle(fontWeight: FontWeight.w500, fontSize: 13, color: ink)),
        const SizedBox(height: 3), Text('${device.id} · ${device.firmware}', style: const TextStyle(fontSize: 10, color: muted))])),
      Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: device.online ? const Color(0xFFE9F8F1) : const Color(0xFFF1F3F6), borderRadius: BorderRadius.circular(30)),
        child: Text(device.online ? 'ONLINE' : 'OFFLINE', style: TextStyle(fontSize: 9, letterSpacing: .5, fontWeight: FontWeight.w700, color: device.online ? const Color(0xFF159768) : muted))),
    ]));
}
