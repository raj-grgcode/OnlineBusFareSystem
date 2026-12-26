import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'driver_screen.dart';

class DriverLoginScreen extends StatefulWidget {
  const DriverLoginScreen({super.key});

  @override
  State<DriverLoginScreen> createState() => _DriverLoginScreenState();
}

class _DriverLoginScreenState extends State<DriverLoginScreen> {
  static const String _url = 'https://busam.onrender.com';

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _password = TextEditingController();
  final _license = TextEditingController();
  final _bus = TextEditingController();
  String? _company;
  bool _signup = false;
  bool _loading = false;
  String _message = '';

  @override
  void dispose() {
    for (final c in [_name, _phone, _password, _license, _bus]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    final needed = _signup
        ? [_name, _phone, _password, _license, _bus]
        : [_phone, _password];
    if (needed.any((c) => c.text.trim().isEmpty) ||
        (_signup && _company == null)) {
      setState(() => _message = 'Please fill all fields');
      return;
    }
    setState(() {
      _loading = true;
      _message = '';
    });
    try {
      final body = {
        'phone': _phone.text.trim(),
        'password': _password.text,
        if (_signup) 'name': _name.text.trim(),
        if (_signup) 'company': _company,
        if (_signup) 'license_number': _license.text.trim(),
        if (_signup) 'bus_number': _bus.text.trim(),
      };
      final res = await http.post(
        Uri.parse('$_url/driver/${_signup ? 'signup' : 'login'}'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      if (data['success'] == true && !_signup) {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) =>
                DriverScreen(token: data['token'], company: data['company']),
          ),
        );
        return;
      }
      setState(() {
        _message = data['message'] ?? 'Failed';
        if (data['success'] == true) _signup = false;
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'Network error, try again');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Widget _field(TextEditingController c, String label, {bool hide = false}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextField(
        controller: c,
        obscureText: hide,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(_signup ? 'Driver Sign Up' : 'Driver Login')),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          if (_signup) _field(_name, 'Full name'),
          _field(_phone, 'Phone number'),
          _field(_password, 'Password', hide: true),
          if (_signup) ...[
            DropdownButtonFormField<String>(
              value: _company,
              decoration: const InputDecoration(
                labelText: 'Bus company',
                border: OutlineInputBorder(),
              ),
              items: allCompanies()
                  .map((c) => DropdownMenuItem(value: c, child: Text(c)))
                  .toList(),
              onChanged: (v) => setState(() => _company = v),
            ),
            const SizedBox(height: 12),
            _field(_license, 'Driving license number'),
            _field(_bus, 'Bus number'),
          ],
          Text(_message, textAlign: TextAlign.center),
          const SizedBox(height: 12),
          ElevatedButton(
            onPressed: _loading ? null : _submit,
            child: Text(_signup ? 'Sign Up' : 'Log In'),
          ),
          TextButton(
            onPressed: () => setState(() {
              _signup = !_signup;
              _message = '';
            }),
            child: Text(
              _signup ? 'Already registered? Log in' : 'New driver? Sign up',
            ),
          ),
        ],
      ),
    );
  }
}
