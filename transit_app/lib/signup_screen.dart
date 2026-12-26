import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

import 'otp_screen.dart';

class SignupScreen extends StatefulWidget {
  const SignupScreen({super.key});

  @override
  State<SignupScreen> createState() => _SignupScreenState();
}

class _SignupScreenState extends State<SignupScreen> {
  static const String _backendUrl = 'https://busam.onrender.com';

  // BUSAM theme
  static const Color _primaryColor = Color(0xFF17172F);
  static const Color _backgroundColor = Color(0xFFF8F8FA);
  static const Color _fieldColor = Color(0xFFF3F3F5);
  static const Color _textColor = Color(0xFF17172F);
  static const Color _secondaryText = Color(0xFF777782);

  final _nameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  String _passwordValue = '';

  bool get _hasMinLength => _passwordValue.length >= 8;
  bool get _hasUppercase => _passwordValue.contains(RegExp(r'[A-Z]'));
  bool get _hasNumber => _passwordValue.contains(RegExp(r'[0-9]'));
  bool get _hasSpecialChar =>
      _passwordValue.contains(RegExp(r'[!@#$%^&*(),.?":{}|<>_\-]'));

  bool get _isPasswordStrong =>
      _hasMinLength && _hasUppercase && _hasNumber && _hasSpecialChar;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _signup() async {
    FocusScope.of(context).unfocus();

    if (_nameController.text.trim().isEmpty ||
        _phoneController.text.trim().isEmpty ||
        _emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() {
        _error = 'Please fill in all fields';
      });
      return;
    }

    if (!_isPasswordStrong) {
      setState(() {
        _error =
            'Password must be at least 8 characters and include an uppercase letter, a number, and a special character';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$_backendUrl/signup'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'name': _nameController.text.trim(),
          'phone': _phoneController.text.trim(),
          'email': _emailController.text.trim(),
          'password': _passwordController.text,
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      setState(() {
        _loading = false;
      });

      if (data['success'] == true) {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => OtpScreen(
              email: _emailController.text.trim(),
              name: _nameController.text.trim(),
              phone: _phoneController.text.trim(),
            ),
          ),
        );
      } else {
        setState(() {
          _error = data['message'] ?? 'Signup failed';
        });
      }
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _error = 'Network error, please try again';
      });
    }
  }

  // ----------------------------------------------------------
  // INPUT DECORATION
  // ----------------------------------------------------------

  InputDecoration _fieldDecoration(
    String hint,
    IconData icon, {
    Widget? suffixIcon,
  }) {
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(
        color: Color(0xFF8B8B94),
        fontSize: 14,
        fontWeight: FontWeight.w500,
      ),

      prefixIcon: Icon(icon, size: 20, color: _primaryColor),

      suffixIcon: suffixIcon,

      filled: true,
      fillColor: _fieldColor,

      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),

      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: BorderSide.none,
      ),

      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(28),
        borderSide: const BorderSide(color: _primaryColor, width: 1.2),
      ),

      contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 17),
    );
  }

  Widget _requirementRow(String label, bool met) {
    return Row(
      children: [
        Icon(
          met ? Icons.check_circle : Icons.circle_outlined,
          size: 16,
          color: met ? Colors.green : const Color(0xFF8B8B94),
        ),
        const SizedBox(width: 8),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w500,
            color: met ? _textColor : _secondaryText,
          ),
        ),
      ],
    );
  }

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,

      body: SafeArea(
        child: SingleChildScrollView(
          physics: const BouncingScrollPhysics(),

          padding: const EdgeInsets.symmetric(horizontal: 28),

          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SizedBox(height: 42),

              // ------------------------------------------------
              // BUSAM LOGO
              // ------------------------------------------------
              Image.asset('lib/Logo.jpeg', height: 72, fit: BoxFit.contain),
              const SizedBox(height: 30),

              // ------------------------------------------------
              // TITLE
              // ------------------------------------------------
              const Text(
                'Create your account',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 27,
                  fontWeight: FontWeight.w700,
                  color: _textColor,
                  letterSpacing: -0.6,
                ),
              ),

              const SizedBox(height: 8),

              const Text(
                'Create an account to start riding with BUSAM',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  color: _secondaryText,
                  fontWeight: FontWeight.w400,
                ),
              ),

              const SizedBox(height: 36),

              // ------------------------------------------------
              // FULL NAME
              // ------------------------------------------------
              TextField(
                controller: _nameController,
                textInputAction: TextInputAction.next,
                decoration: _fieldDecoration(
                  'Full name',
                  Icons.person_outline_rounded,
                ),
              ),

              const SizedBox(height: 14),

              // ------------------------------------------------
              // PHONE
              // ------------------------------------------------
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                textInputAction: TextInputAction.next,
                decoration: _fieldDecoration(
                  'Phone number',
                  Icons.phone_outlined,
                ),
              ),

              const SizedBox(height: 14),

              // ------------------------------------------------
              // EMAIL
              // ------------------------------------------------
              TextField(
                controller: _emailController,
                keyboardType: TextInputType.emailAddress,
                textInputAction: TextInputAction.next,
                decoration: _fieldDecoration(
                  'Email address',
                  Icons.mail_outline_rounded,
                ),
              ),

              const SizedBox(height: 14),

              // ------------------------------------------------
              // PASSWORD
              // ------------------------------------------------
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                textInputAction: TextInputAction.done,
                onChanged: (value) {
                  setState(() {
                    _passwordValue = value;
                  });
                },
                onSubmitted: (_) {
                  if (!_loading) {
                    _signup();
                  }
                },
                decoration: _fieldDecoration(
                  'Password',
                  Icons.lock_outline_rounded,

                  suffixIcon: IconButton(
                    splashRadius: 22,
                    onPressed: () {
                      setState(() {
                        _obscurePassword = !_obscurePassword;
                      });
                    },
                    icon: Icon(
                      _obscurePassword
                          ? Icons.visibility_off_outlined
                          : Icons.visibility_outlined,
                      color: const Color(0xFF777782),
                      size: 20,
                    ),
                  ),
                ),
              ),

              const SizedBox(height: 12),

              // ------------------------------------------------
              // PASSWORD STRENGTH CHECKLIST
              // ------------------------------------------------
              if (_passwordValue.isNotEmpty)
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: BoxDecoration(
                    color: _fieldColor,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _requirementRow('At least 8 characters', _hasMinLength),
                      const SizedBox(height: 6),
                      _requirementRow('One uppercase letter', _hasUppercase),
                      const SizedBox(height: 6),
                      _requirementRow('One number', _hasNumber),
                      const SizedBox(height: 6),
                      _requirementRow('One special character', _hasSpecialChar),
                    ],
                  ),
                ),

              const SizedBox(height: 26),

              // ------------------------------------------------
              // ERROR
              // ------------------------------------------------
              if (_error != null) ...[
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 12,
                  ),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.07),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Text(
                    _error!,
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      color: Colors.redAccent,
                      fontSize: 13,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),

                const SizedBox(height: 16),
              ],

              // ------------------------------------------------
              // SIGN UP BUTTON
              // ------------------------------------------------
              SizedBox(
                height: 56,
                child: ElevatedButton(
                  onPressed: _loading ? null : _signup,

                  style: ElevatedButton.styleFrom(
                    backgroundColor: _primaryColor,
                    foregroundColor: Colors.white,

                    disabledBackgroundColor: _primaryColor.withOpacity(0.6),

                    elevation: 0,

                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),

                  child: _loading
                      ? const SizedBox(
                          height: 22,
                          width: 22,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.2,
                            color: Colors.white,
                          ),
                        )
                      : const Text(
                          'SIGN UP',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w700,
                            letterSpacing: 0.4,
                          ),
                        ),
                ),
              ),

              const SizedBox(height: 22),

              // ------------------------------------------------
              // LOGIN LINK
              // ------------------------------------------------
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Text(
                    "Already have an account? ",
                    style: TextStyle(fontSize: 12, color: _secondaryText),
                  ),

                  GestureDetector(
                    onTap: () {
                      Navigator.pop(context);
                    },
                    child: const Text(
                      'Sign In',
                      style: TextStyle(
                        fontSize: 12,
                        color: _primaryColor,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 30),
            ],
          ),
        ),
      ),
    );
  }
}
