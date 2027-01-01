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
  static const Color _primary = Color(0xFF17172F);

  final _name = TextEditingController();
  final _phone = TextEditingController();
  final _email = TextEditingController();
  final _password = TextEditingController();
  final _license = TextEditingController();
  final _bus = TextEditingController();
  final _otp = TextEditingController();

  String? _company;
  String _mode = 'login'; // login, signup, otp
  bool _hide = true;
  bool _loading = false;
  String _message = '';

  bool get _long => _password.text.length >= 8;
  bool get _upper => _password.text.contains(RegExp(r'[A-Z]'));
  bool get _number => _password.text.contains(RegExp(r'[0-9]'));
  bool get _special =>
      _password.text.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-]'));

  @override
  void dispose() {
    for (final c in [_name, _phone, _email, _password, _license, _bus, _otp]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _submit() async {
    FocusScope.of(context).unfocus();
    final needed = _mode == 'signup'
        ? [_name, _phone, _email, _password, _license, _bus]
        : _mode == 'otp'
            ? [_otp]
            : [_phone, _password];
    if (needed.any((c) => c.text.trim().isEmpty) ||
        (_mode == 'signup' && _company == null)) {
      setState(() => _message = 'Please fill in all fields');
      return;
    }
    if (_mode == 'signup' && !(_long && _upper && _number && _special)) {
      setState(() => _message = 'Please meet all password requirements');
      return;
    }
    setState(() {
      _loading = true;
      _message = '';
    });

    final path = _mode == 'signup'
        ? 'signup'
        : _mode == 'otp'
            ? 'verify-otp'
            : 'login';
    final body = {
      'phone': _phone.text.trim(),
      if (_mode != 'otp') 'password': _password.text,
      if (_mode == 'otp') 'otp': _otp.text.trim(),
      if (_mode == 'signup') ...{
        'name': _name.text.trim(),
        'email': _email.text.trim(),
        'company': _company,
        'license_number': _license.text.trim(),
        'bus_number': _bus.text.trim(),
      },
    };

    try {
      final res = await http.post(
        Uri.parse('$_url/driver/$path'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode(body),
      );
      final data = jsonDecode(res.body);
      if (!mounted) return;
      final ok = data['success'] == true;
      if (ok && _mode == 'login') {
        Navigator.pushReplacement(
          context,
          MaterialPageRoute(
            builder: (_) => DriverScreen(
              token: data['token'],
              company: data['company'],
            ),
          ),
        );
        return;
      }
      setState(() {
        _message = data['message'] ?? 'Failed';
        if (ok && _mode == 'signup') {
          _mode = 'otp';
        } else if (ok && _mode == 'otp') {
          _mode = 'login';
          _password.clear();
          _otp.clear();
        }
      });
    } catch (e) {
      if (mounted) setState(() => _message = 'Network error, please try again');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  InputDecoration _decoration(String hint, IconData icon, {Widget? suffix}) {
    OutlineInputBorder border(BorderSide side) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(28),
          borderSide: side,
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF8B8B94),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),
      prefixIcon: Icon(icon, color: _primary, size: 20),
      suffixIcon: suffix,
      filled: true,
      fillColor: const Color(0xFFF3F3F5),
      border: border(BorderSide.none),
      enabledBorder: border(BorderSide.none),
      focusedBorder: border(const BorderSide(color: _primary, width: 1.2)),
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
    );
  }

  Widget _field(TextEditingController c, String hint, IconData icon,
      {TextInputType? type}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextField(
        controller: c,
        keyboardType: type,
        decoration: _decoration(hint, icon),
      ),
    );
  }

  Widget _rule(String label, bool met) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        children: [
          Icon(met ? Icons.check_circle : Icons.circle_outlined,
              size: 16,
              color: met ? Colors.green : const Color(0xFF8B8B94)),
          const SizedBox(width: 8),
          Text(label,
              style: TextStyle(
                fontSize: 12.5,
                fontWeight: FontWeight.w500,
                color: met ? _primary : const Color(0xFF777782),
              )),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final signup = _mode == 'signup';
    final otp = _mode == 'otp';
    return Scaffold(
      backgroundColor: const Color(0xFFF8F8FA),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.symmetric(horizontal: 28),
          children: [
            const SizedBox(height: 42),
            Image.asset('lib/Logo.jpeg', height: 72, fit: BoxFit.contain),
            const SizedBox(height: 30),
            Text(
              signup
                  ? 'Create driver account'
                  : otp
                      ? 'Verify your email'
                      : 'Driver login',
              textAlign: TextAlign.center,
              style: const TextStyle(
                fontSize: 27,
                fontWeight: FontWeight.w700,
                color: _primary,
                letterSpacing: -0.6,
              ),
            ),
            const SizedBox(height: 36),
            if (otp)
              _field(_otp, '6-digit OTP', Icons.pin_outlined,
                  type: TextInputType.number)
            else ...[
              if (signup)
                _field(_name, 'Full name', Icons.person_outline_rounded),
              _field(_phone, 'Phone number', Icons.phone_outlined,
                  type: TextInputType.phone),
              if (signup)
                _field(_email, 'Email address', Icons.mail_outline_rounded,
                    type: TextInputType.emailAddress),
              TextField(
                controller: _password,
                obscureText: _hide,
                onChanged: (_) => setState(() {}),
                decoration: _decoration(
                  'Password',
                  Icons.lock_outline_rounded,
                  suffix: IconButton(
                    icon: Icon(
                      _hide
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: const Color(0xFF777782),
                      size: 20,
                    ),
                    onPressed: () => setState(() => _hide = !_hide),
                  ),
                ),
              ),
              const SizedBox(height: 14),
              if (signup) ...[
                if (_password.text.isNotEmpty)
                  Container(
                    margin: const EdgeInsets.only(bottom: 14),
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: const Color(0xFFF3F3F5),
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Column(
                      children: [
                        _rule('At least 8 characters', _long),
                        _rule('One uppercase letter', _upper),
                        _rule('One number', _number),
                        _rule('One special character', _special),
                      ],
                    ),
                  ),
                DropdownButtonFormField<String>(
                  value: _company,
                  decoration: _decoration(
                      'Bus company', Icons.directions_bus_outlined),
                  items: allCompanies()
                      .map((c) =>
                          DropdownMenuItem(value: c, child: Text(c)))
                      .toList(),
                  onChanged: (v) => setState(() => _company = v),
                ),
                const SizedBox(height: 14),
                _field(_license, 'Driving licence number',
                    Icons.badge_outlined),
                _field(_bus, 'Bus number',
                    Icons.confirmation_number_outlined),
              ],
            ],
            if (_message.isNotEmpty)
              Container(
                margin: const EdgeInsets.only(top: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: _primary.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(_message, textAlign: TextAlign.center),
              ),
            const SizedBox(height: 20),
            SizedBox(
              height: 56,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _primary,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                onPressed: _loading ? null : _submit,
                child: Text(
                  _loading
                      ? 'PLEASE WAIT...'
                      : signup
                          ? 'SIGN UP'
                          : otp
                              ? 'VERIFY'
                              : 'SIGN IN',
                  style: const TextStyle(
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.4,
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            TextButton(
              onPressed: () => setState(() {
                _mode = _mode == 'login' ? 'signup' : 'login';
                _password.clear();
                _message = '';
              }),
              child: Text(
                _mode == 'login' ? 'New driver? Sign up' : 'Back to login',
                style: const TextStyle(
                    color: _primary, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }
}