import 'package:flutter/material.dart';
import 'pass_screen.dart';

class _PassCompanyTheme {
  static const Color navy = Color(0xFF1B1E3D);
  static const Color background = Color(0xFFF7F7FA);
  static const Color fieldFill = Color(0xFFF0F0F3);
  static const Color subtitleGrey = Color(0xFF8A8A93);
}

class PassCompanyScreen extends StatelessWidget {
  final String deviceId;

  const PassCompanyScreen({super.key, required this.deviceId});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _PassCompanyTheme.background,
      appBar: AppBar(
        backgroundColor: _PassCompanyTheme.background,
        elevation: 0,
        centerTitle: true,
        foregroundColor: _PassCompanyTheme.navy,
        title: const Text(
          'Choose Bus Company',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
             

              const SizedBox(height: 8),

              const Text(
                'Choose the bus company you use most often.',
                style: TextStyle(
                  fontSize: 15,
                  color: _PassCompanyTheme.subtitleGrey,
                ),
              ),

              const SizedBox(height: 28),

              // Info pill — rounded panel, light fill, matches the
              // mockup's soft rounded containers
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(20),
                  color: _PassCompanyTheme.fieldFill,
                ),
                child: const Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(Icons.info_outline, size: 24, color: _PassCompanyTheme.navy),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'Your pass is valid only on buses operated by the selected company.',
                        style: TextStyle(
                          fontSize: 14,
                          height: 1.4,
                          color: _PassCompanyTheme.navy,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 28),

              const Text(
                'Select Company',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w600,
                  color: _PassCompanyTheme.navy,
                ),
              ),

              const SizedBox(height: 14),

              _CompanyCard(
                companyName: 'Mayuri',
                subtitle: 'Mayuri Bus Service',
                icon: Icons.directions_bus,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          PassScreen(deviceId: deviceId, company: 'Mayuri'),
                    ),
                  );
                },
              ),

              const SizedBox(height: 14),

              _CompanyCard(
                companyName: 'Sajha',
                subtitle: 'Sajha Yatayat',
                icon: Icons.directions_bus_outlined,
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (context) =>
                          PassScreen(deviceId: deviceId, company: 'Sajha'),
                    ),
                  );
                },
              ),

              const SizedBox(height: 30),

              Center(
                child: Text(
                  'Choose a company to continue',
                  style: TextStyle(
                    fontSize: 13,
                    color: _PassCompanyTheme.subtitleGrey,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanyCard extends StatelessWidget {
  final String companyName;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;

  const _CompanyCard({
    required this.companyName,
    required this.subtitle,
    required this.icon,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(20),
        onTap: onTap,
        child: Ink(
          padding: const EdgeInsets.all(18),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: _PassCompanyTheme.fieldFill, width: 1.5),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.04),
                blurRadius: 12,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: Row(
            children: [
              // BUS ICON — solid navy block, matching the logo mark style
              Container(
                width: 58,
                height: 58,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(18),
                  color: _PassCompanyTheme.navy,
                ),
                child: Icon(icon, size: 30, color: Colors.white),
              ),

              const SizedBox(width: 16),

              // COMPANY INFO
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      companyName,
                      style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.bold,
                        color: _PassCompanyTheme.navy,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      subtitle,
                      style: const TextStyle(
                        fontSize: 13,
                        color: _PassCompanyTheme.subtitleGrey,
                      ),
                    ),
                    const SizedBox(height: 8),
                    const Text(
                      'Pass available',
                      style: TextStyle(
                        fontSize: 12,
                        color: _PassCompanyTheme.navy,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),

              // ARROW
              const Icon(
                Icons.arrow_forward_ios,
                size: 18,
                color: _PassCompanyTheme.subtitleGrey,
              ),
            ],
          ),
        ),
      ),
    );
  }
}