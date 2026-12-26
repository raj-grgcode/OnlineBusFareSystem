import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

class AdminDriverScreen extends StatefulWidget {
  const AdminDriverScreen({super.key});

  @override
  State<AdminDriverScreen> createState() => _AdminDriverScreenState();
}

class _AdminDriverScreenState extends State<AdminDriverScreen> {
  static const String _url = 'https://busam.onrender.com';
  final _key = TextEditingController();
  List _drivers = [];
  String _message = 'Enter admin key and press Load';

  @override
  void dispose() {
    _key.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    try {
      final res = await http.get(
        Uri.parse('$_url/admin/drivers/pending'),
        headers: {'X-Admin-Key': _key.text},
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      setState(() {
        _drivers = data['drivers'] ?? [];
        _message =
            data['message'] ?? (_drivers.isEmpty ? 'No pending drivers' : '');
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'Failed to load: $e');
    }
  }

  Future<void> _review(Map d, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('$action ${d['name']}?'),
        content: Text(
          action == 'approve'
              ? 'Have you confirmed this driver with ${d['company']}?'
              : 'This driver will be rejected.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Yes'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await http.post(
        Uri.parse('$_url/admin/drivers/${d['id']}/$action'),
        headers: {'X-Admin-Key': _key.text},
      );
      await _load();
    } catch (e) {
      if (mounted) setState(() => _message = 'Failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Driver Approval')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          TextField(
            controller: _key,
            obscureText: true,
            decoration: const InputDecoration(labelText: 'Admin key'),
          ),
          ElevatedButton(onPressed: _load, child: const Text('Load')),
          Text(_message, textAlign: TextAlign.center),
          for (final d in _drivers)
            Card(
              child: ListTile(
                title: Text('${d['name']} (${d['company']})'),
                subtitle: Text(
                  'Phone: ${d['phone']}\nLicense: ${d['license_number']}\nBus: ${d['bus_number']}',
                ),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    IconButton(
                      icon: const Icon(Icons.check, color: Colors.green),
                      onPressed: () => _review(d, 'approve'),
                    ),
                    IconButton(
                      icon: const Icon(Icons.close, color: Colors.red),
                      onPressed: () => _review(d, 'reject'),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
