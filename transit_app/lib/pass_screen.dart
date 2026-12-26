import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;

/// Theme constants pulled from the Apple Music mockup:
/// - dark navy pill buttons / accents
/// - soft off-white background
/// - fully rounded (pill) input fields with a light grey fill
/// - bold, tight headline type
class _PassTheme {
  static const Color navy = Color(0xFF1B1E3D);
  static const Color background = Color(0xFFF7F7FA);
  static const Color fieldFill = Color(0xFFF0F0F3);
  static const Color subtitleGrey = Color(0xFF8A8A93);
}

class PassScreen extends StatefulWidget {
  final String deviceId;
  final String company;

  const PassScreen({super.key, required this.deviceId, required this.company});

  @override
  State<PassScreen> createState() => _PassScreenState();
}

class _PassScreenState extends State<PassScreen> {
  static const String _backendUrl = 'https://busam.onrender.com';

  static const int pricePerRide = 20;

  double _rides = 10;

  int _ridesRemaining = 0;

  bool _loading = false;

  String? _message;

  bool? _messageSuccess;

  @override
  void initState() {
    super.initState();
    _fetchPassBalance();
  }

  Future<void> _fetchPassBalance() async {
    try {
      final response = await http.get(
        Uri.parse('$_backendUrl/pass/${widget.deviceId}'),
      );

      final data = jsonDecode(response.body);

      final passes = data['passes'] as Map<String, dynamic>? ?? {};

      if (mounted) {
        setState(() {
          _ridesRemaining = passes[widget.company] ?? 0;
        });
      }
    } catch (e) {
      // Keep last known value.
    }
  }

  Future<void> _buyPass() async {
    setState(() {
      _loading = true;
      _message = null;
      _messageSuccess = null;
    });

    try {
      final response = await http.post(
        Uri.parse('$_backendUrl/pass/buy'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'device_id': widget.deviceId,
          'company': widget.company,
          'rides': _rides.toInt(),
        }),
      );

      final data = jsonDecode(response.body);

      if (!mounted) return;

      final success = data['success'] == true;

      setState(() {
        _loading = false;
        _messageSuccess = success;
        _message =
            data['message'] ??
            (success ? 'Pass purchased successfully!' : 'Purchase failed');

        if (success) {
          _ridesRemaining = data['rides_remaining'] ?? _ridesRemaining;
        }
      });
    } catch (e) {
      if (!mounted) return;

      setState(() {
        _loading = false;
        _messageSuccess = false;
        _message = 'Network error. Please try again.';
      });
    }
  }

  // ---- Themed helper widgets ----

  Widget _pillContainer({
    required Widget child,
    Color? color,
    EdgeInsetsGeometry padding = const EdgeInsets.symmetric(
      horizontal: 20,
      vertical: 18,
    ),
  }) {
    return Container(
      width: double.infinity,
      padding: padding,
      decoration: BoxDecoration(
        color: color ?? _PassTheme.fieldFill,
        borderRadius: BorderRadius.circular(30),
      ),
      child: child,
    );
  }

  @override
  Widget build(BuildContext context) {
    final int rides = _rides.toInt();
    final int cost = rides * pricePerRide;

    return Scaffold(
      backgroundColor: _PassTheme.background,
      appBar: AppBar(
        backgroundColor: _PassTheme.background,
        elevation: 0,
        centerTitle: true,
        foregroundColor: _PassTheme.navy,
        title: Text(
          '${widget.company} Pass',
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Header: icon + company name, matching the mockup's logo row
              Row(
                children: [
                  Container(
                    width: 56,
                    height: 56,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(18),
                      color: _PassTheme.navy,
                    ),
                    child: const Icon(
                      Icons.directions_bus,
                      size: 30,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        widget.company,
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.bold,
                          color: _PassTheme.navy,
                        ),
                      ),
                      const SizedBox(height: 3),
                      const Text(
                        'A tap-and-go ride experience',
                        style: TextStyle(
                          color: _PassTheme.subtitleGrey,
                          fontSize: 13,
                        ),
                      ),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 28),

              // Balance card — pill-shaped, light fill, like the mockup's rounded panels
              _pillContainer(
                color: _PassTheme.fieldFill,
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: Colors.white,
                      ),
                      child: const Icon(
                        Icons.confirmation_number_outlined,
                        color: _PassTheme.navy,
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text(
                            'Current pass balance',
                            style: TextStyle(
                              fontSize: 13,
                              color: _PassTheme.subtitleGrey,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            '$_ridesRemaining rides',
                            style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.bold,
                              color: _PassTheme.navy,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 32),

              const Text(
                'Choose your pass',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: _PassTheme.navy,
                ),
              ),
              const SizedBox(height: 6),
              const Text(
                'Select how many rides you want to purchase.',
                style: TextStyle(fontSize: 13, color: _PassTheme.subtitleGrey),
              ),

              const SizedBox(height: 22),

              Center(
                child: Column(
                  children: [
                    Text(
                      '$rides',
                      style: const TextStyle(
                        fontSize: 52,
                        fontWeight: FontWeight.bold,
                        color: _PassTheme.navy,
                      ),
                    ),
                    const Text(
                      'rides',
                      style: TextStyle(
                        fontSize: 15,
                        color: _PassTheme.subtitleGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'NPR $cost',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w600,
                        color: _PassTheme.navy,
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 18),

              SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  activeTrackColor: _PassTheme.navy,
                  inactiveTrackColor: _PassTheme.fieldFill,
                  thumbColor: _PassTheme.navy,
                  overlayColor: _PassTheme.navy.withOpacity(0.1),
                  valueIndicatorColor: _PassTheme.navy,
                ),
                child: Slider(
                  value: _rides,
                  min: 10,
                  max: 50,
                  divisions: 4,
                  label: '$rides rides',
                  onChanged: _loading
                      ? null
                      : (value) {
                          setState(() {
                            _rides = value;
                          });
                        },
                ),
              ),

              const Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '10 rides',
                    style: TextStyle(
                      fontSize: 12,
                      color: _PassTheme.subtitleGrey,
                    ),
                  ),
                  Text(
                    '50 rides',
                    style: TextStyle(
                      fontSize: 12,
                      color: _PassTheme.subtitleGrey,
                    ),
                  ),
                ],
              ),

              const SizedBox(height: 26),

              // Info pill, matching the rounded outlined panel style
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: Colors.white,
                  border: Border.all(color: _PassTheme.fieldFill, width: 1.5),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline, size: 20, color: _PassTheme.navy),
                    SizedBox(width: 10),
                    Expanded(
                      child: Text(
                        'NPR 20 per ride. Valid for any distance.',
                        style: TextStyle(fontSize: 13, color: _PassTheme.navy),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 24),

              // Primary pill button — dark navy fill, fully rounded, like
              // the "LOGIN" / "SIGN UP" buttons in the mockup
              SizedBox(
                width: double.infinity,
                height: 58,
                child: ElevatedButton(
                  onPressed: _loading ? null : _buyPass,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: _PassTheme.navy,
                    foregroundColor: Colors.white,
                    disabledBackgroundColor: _PassTheme.navy.withOpacity(0.5),
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                  ),
                  child: _loading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            strokeWidth: 2.5,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          'Buy $rides rides • NPR $cost',
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.3,
                          ),
                        ),
                ),
              ),

              if (_message != null) ...[
                const SizedBox(height: 18),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(20),
                    color: (_messageSuccess == true)
                        ? Colors.green.withOpacity(0.10)
                        : Colors.red.withOpacity(0.10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        _messageSuccess == true
                            ? Icons.check_circle_outline
                            : Icons.error_outline,
                        size: 22,
                        color: _messageSuccess == true
                            ? Colors.green
                            : Colors.red,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          _message!,
                          style: TextStyle(
                            fontSize: 14,
                            color: _messageSuccess == true
                                ? Colors.green.shade800
                                : Colors.red.shade800,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              const SizedBox(height: 20),
            ],
          ),
        ),
      ),
    );
  }
}
