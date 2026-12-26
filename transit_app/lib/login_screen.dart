import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import 'passenger_screen.dart';
import 'signup_screen.dart';

class LoginScreen extends StatefulWidget {
  const LoginScreen({super.key});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const String _backendUrl = 'https://busam.onrender.com';

  // BUSAM theme
  static const Color _primaryColor = Color(0xFF17172F);
  static const Color _backgroundColor = Color(0xFFF8F8FA);
  static const Color _fieldColor = Color(0xFFF3F3F5);
  static const Color _textColor = Color(0xFF17172F);
  static const Color _secondaryText = Color(0xFF777782);

  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _loading = false;
  bool _obscurePassword = true;
  String? _error;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  // ----------------------------------------------------------
  // LOGIN
  // ----------------------------------------------------------

  Future<void> _login() async {
    FocusScope.of(context).unfocus();

    // Basic validation
    if (_emailController.text.trim().isEmpty ||
        _passwordController.text.isEmpty) {
      setState(() {
        _error = 'Please enter your email and password';
      });
      return;
    }

    setState(() {
      _loading = true;
      _error = null;
    });

    try {
      // Flutter -> HTTP -> FastAPI backend
      final response = await http.post(
        Uri.parse('$_backendUrl/login'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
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
        final user = data['user'];

        // Save user information locally
        final prefs = await SharedPreferences.getInstance();

        await prefs.setString('user_name', user['name']);
        await prefs.setString('user_phone', user['phone']);
        await prefs.setString('user_email', user['email']);

        if (!mounted) return;

        // Login -> Passenger Screen
        Navigator.pushAndRemoveUntil(
          context,
          MaterialPageRoute(builder: (context) => const PassengerScreen()),
          (route) => false,
        );
      } else {
        setState(() {
          _error = data['message'] ?? 'Login failed';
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
  // TEXT FIELD DESIGN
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

      prefixIcon: Icon(icon, color: _primaryColor, size: 20),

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

  // ----------------------------------------------------------
  // BUILD
  // ----------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _backgroundColor,

      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              physics: const BouncingScrollPhysics(),

              padding: const EdgeInsets.symmetric(horizontal: 28),

              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),

                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const SizedBox(height: 45),

                      // ------------------------------------------------
                      // BUSAM LOGO
                      // ------------------------------------------------
                      Center(
                        child: Image.asset(
                          'lib/Logo.jpeg',
                          height: 72,
                          fit: BoxFit.contain,
                        ),
                      ),

                      const SizedBox(height: 32),

                      // ------------------------------------------------
                      // TITLE
                      // ------------------------------------------------
                      const Text(
                        'Welcome back',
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
                        'Log in to continue your journey with BUSAM',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 14,
                          color: _secondaryText,
                          fontWeight: FontWeight.w400,
                        ),
                      ),

                      const SizedBox(height: 38),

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

                        onSubmitted: (_) {
                          if (!_loading) {
                            _login();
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

                      const SizedBox(height: 26),

                      // ------------------------------------------------
                      // ERROR MESSAGE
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
                      // LOGIN BUTTON
                      // ------------------------------------------------
                      SizedBox(
                        height: 56,

                        child: ElevatedButton(
                          onPressed: _loading ? null : _login,

                          style: ElevatedButton.styleFrom(
                            backgroundColor: _primaryColor,
                            foregroundColor: Colors.white,

                            disabledBackgroundColor: _primaryColor.withOpacity(
                              0.6,
                            ),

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
                                  'LOG IN',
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
                      // SIGN UP
                      // ------------------------------------------------
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,

                        children: [
                          const Text(
                            "Don't have an account? ",
                            style: TextStyle(
                              fontSize: 12,
                              color: _secondaryText,
                            ),
                          ),

                          GestureDetector(
                            onTap: () {
                              Navigator.push(
                                context,
                                MaterialPageRoute(
                                  builder: (context) => const SignupScreen(),
                                ),
                              );
                            },

                            child: const Text(
                              'Sign Up',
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
          },
        ),
      ),
    );
  }
}
