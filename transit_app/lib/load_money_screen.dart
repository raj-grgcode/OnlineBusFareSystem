import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:http/http.dart' as http;
import 'package:webview_flutter/webview_flutter.dart';

class _LoadMoneyTheme {
  static const Color navy = Color(0xFF1B1E3D);
  static const Color background = Color(0xFFF7F7FA);
  static const Color fieldFill = Color(0xFFF0F0F3);
  static const Color subtitleGrey = Color(0xFF8A8A93);
}

class LoadMoneyScreen extends StatefulWidget {
  final String deviceId;

  const LoadMoneyScreen({super.key, required this.deviceId});

  @override
  State<LoadMoneyScreen> createState() => _LoadMoneyScreenState();
}

class _LoadMoneyScreenState extends State<LoadMoneyScreen> {
  static const String _backendUrl = 'https://busam.onrender.com';

  final TextEditingController _amountController = TextEditingController();

  bool _showWebView = false;
  bool _loadingPayment = false;
  late final WebViewController _webViewController;

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _startPayment() async {
    final amountText = _amountController.text.trim();
    final amount = int.tryParse(amountText);

    if (amount == null || amount <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please enter a valid amount'),
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    setState(() => _loadingPayment = true);

    try {
      final response = await http.get(
        Uri.parse(
          '$_backendUrl/stripe/initiate?amount=$amount&device_id=${widget.deviceId}',
        ),
      );
      final data = jsonDecode(response.body);

      if (data['success'] != true || data['payment_url'] == null) {
        setState(() => _loadingPayment = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not start payment: ${data['message'] ?? 'unknown error'}',
            ),
            behavior: SnackBarBehavior.floating,
          ),
        );
        return;
      }

      final paymentUrl = data['payment_url'] as String;

      _webViewController = WebViewController()
        ..setJavaScriptMode(JavaScriptMode.unrestricted)
        // Let every navigation through — including our own success/cancel
        // endpoints — so the backend actually receives and processes them.
        // We detect completion in onPageFinished instead of blocking here.
        ..setNavigationDelegate(
          NavigationDelegate(
            onPageFinished: (url) {
              if (url.contains('/stripe/success')) {
                // Backend has now verified the payment with Stripe and
                // credited the wallet — safe to close and report success.
                Navigator.pop(context, true);
              } else if (url.contains('/stripe/cancel')) {
                Navigator.pop(context, false);
              }
            },
          ),
        )
        ..loadRequest(Uri.parse(paymentUrl));

      setState(() {
        _loadingPayment = false;
        _showWebView = true;
      });
    } catch (e) {
      setState(() => _loadingPayment = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Network error, try again'),
          behavior: SnackBarBehavior.floating,
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_showWebView) {
      return Scaffold(
        backgroundColor: _LoadMoneyTheme.background,
        appBar: AppBar(
          backgroundColor: _LoadMoneyTheme.background,
          elevation: 0,
          foregroundColor: _LoadMoneyTheme.navy,
          title: const Text(
            'Stripe Payment',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          leading: IconButton(
            icon: const Icon(Icons.close),
            onPressed: () {
              setState(() {
                _showWebView = false;
              });
            },
          ),
        ),
        body: WebViewWidget(controller: _webViewController),
      );
    }

    return Scaffold(
      backgroundColor: _LoadMoneyTheme.background,
      appBar: AppBar(
        backgroundColor: _LoadMoneyTheme.background,
        elevation: 0,
        foregroundColor: _LoadMoneyTheme.navy,
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 30),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header — solid navy panel instead of a gradient, to match
            // the flat, high-contrast blocks in the theme
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(24),
                color: _LoadMoneyTheme.navy,
              ),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.account_balance_wallet_rounded,
                    color: Colors.white,
                    size: 38,
                  ),
                  SizedBox(height: 14),
                  Text(
                    'Add money to your wallet',
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: 21,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    'Use your wallet to pay bus fares quickly and easily.',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                ],
              ),
            ),

            const SizedBox(height: 28),

            const Text(
              'Enter amount',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
                color: _LoadMoneyTheme.navy,
              ),
            ),

            const SizedBox(height: 12),

            // Amount input — pill-shaped field, matching the mockup's
            // fully-rounded username/password inputs
            TextField(
              controller: _amountController,
              keyboardType: TextInputType.number,
              style: const TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.w600,
                color: _LoadMoneyTheme.navy,
              ),
              decoration: InputDecoration(
                prefixText: 'NPR  ',
                prefixStyle: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _LoadMoneyTheme.navy,
                ),
                hintText: '0',
                hintStyle: const TextStyle(color: _LoadMoneyTheme.subtitleGrey),
                filled: true,
                fillColor: _LoadMoneyTheme.fieldFill,
                contentPadding: const EdgeInsets.symmetric(
                  horizontal: 22,
                  vertical: 18,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: const BorderSide(
                    color: _LoadMoneyTheme.navy,
                    width: 2,
                  ),
                ),
              ),
            ),

            const SizedBox(height: 28),

            // Payment method
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(20),
                color: Colors.white,
                border: Border.all(
                  color: _LoadMoneyTheme.fieldFill,
                  width: 1.5,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: _LoadMoneyTheme.navy,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(
                      Icons.payment_rounded,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(width: 14),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Payment method',
                          style: TextStyle(
                            fontSize: 13,
                            color: _LoadMoneyTheme.subtitleGrey,
                          ),
                        ),
                        SizedBox(height: 3),
                        Text(
                          'Stripe',
                          style: TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                            color: _LoadMoneyTheme.navy,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(Icons.check_circle, color: _LoadMoneyTheme.navy),
                ],
              ),
            ),

            const SizedBox(height: 24),

            // Pay button — full pill, navy fill, like LOGIN/SIGN UP
            SizedBox(
              width: double.infinity,
              height: 58,
              child: ElevatedButton(
                onPressed: _loadingPayment ? null : _startPayment,
                style: ElevatedButton.styleFrom(
                  backgroundColor: _LoadMoneyTheme.navy,
                  foregroundColor: Colors.white,
                  disabledBackgroundColor: _LoadMoneyTheme.navy.withOpacity(
                    0.5,
                  ),
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(30),
                  ),
                ),
                child: _loadingPayment
                    ? const SizedBox(
                        width: 22,
                        height: 22,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                          color: Colors.white,
                        ),
                      )
                    : const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.lock_rounded, size: 19),
                          SizedBox(width: 9),
                          Text(
                            'Continue with Stripe',
                            style: TextStyle(
                              fontSize: 16,
                              fontWeight: FontWeight.w600,
                              letterSpacing: 0.3,
                            ),
                          ),
                        ],
                      ),
              ),
            ),

            const SizedBox(height: 16),

            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: const [
                Icon(
                  Icons.verified_user_outlined,
                  size: 16,
                  color: _LoadMoneyTheme.subtitleGrey,
                ),
                SizedBox(width: 6),
                Text(
                  'Secure payment',
                  style: TextStyle(
                    fontSize: 12,
                    color: _LoadMoneyTheme.subtitleGrey,
                  ),
                ),
              ],
            ),

            const SizedBox(height: 18),

            // Test information
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.08),
                borderRadius: BorderRadius.circular(18),
              ),
              child: const Column(
                children: [Row(mainAxisAlignment: MainAxisAlignment.center)],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
