import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../theme/apple_theme.dart';
import 'scan_qr_screen.dart';
import 'customer_profile_screen.dart';
import 'customer_orders_screen.dart';
import '../feed/feed_screen.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const CustomerDashboardScreen(),
    const FeedScreen(),
    const CustomerProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      body: _screens[_currentIndex],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppleTheme.instagramWhite,
          border: Border(
            top: BorderSide(
              color: AppleTheme.posAccentLight.withOpacity(0.5),
              width: 1,
            ),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _currentIndex,
          backgroundColor: Colors.transparent,
          selectedItemColor: AppleTheme.posAccent,
          unselectedItemColor: AppleTheme.secondaryLabel,
          onTap: (index) {
            setState(() {
              _currentIndex = index;
            });
          },
          items: const [
            BottomNavigationBarItem(
              icon: Icon(Icons.qr_code_scanner),
              label: 'สแกน QR',
            ),
            BottomNavigationBarItem(icon: Icon(Icons.feed), label: 'Feed'),
            BottomNavigationBarItem(icon: Icon(Icons.person), label: 'โปรไฟล์'),
          ],
        ),
      ),
    );
  }
}

class CustomerDashboardScreen extends StatelessWidget {
  const CustomerDashboardScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: AppBar(
        title: Text(
          'สแกน QR Code',
          style: AppleTheme.headline.copyWith(
            color: AppleTheme.label,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: AppleTheme.instagramWhite,
        elevation: 0,
        actions: [
          IconButton(
            icon: Icon(Icons.logout, color: AppleTheme.posAccent),
            onPressed: () async {
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.of(context).pushReplacementNamed('/login');
              }
            },
          ),
        ],
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.qr_code_scanner,
                size: 120,
                color: AppleTheme.posAccent,
              ),
              const SizedBox(height: 32),
              Text(
                'สแกน QR Code ที่โต๊ะ',
                style: AppleTheme.title1.copyWith(
                  color: AppleTheme.label,
                  fontWeight: FontWeight.w700,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 16),
              Text(
                'สแกน QR Code เพื่อดูเมนูอาหารและสั่งอาหาร',
                style: AppleTheme.body.copyWith(
                  color: AppleTheme.secondaryLabel,
                ),
                textAlign: TextAlign.center,
              ),
              const SizedBox(height: 48),
              ElevatedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const ScanQrScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.qr_code_scanner, size: 28),
                label: const Text('เริ่มสแกน', style: TextStyle(fontSize: 18)),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  backgroundColor: AppleTheme.posAccent,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (context) => const CustomerOrdersScreen(),
                    ),
                  );
                },
                icon: const Icon(Icons.receipt_long),
                label: const Text(
                  'ดูออเดอร์ของฉัน',
                  style: TextStyle(fontSize: 16),
                ),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 32,
                    vertical: 16,
                  ),
                  foregroundColor: AppleTheme.posAccent,
                  side: BorderSide(color: AppleTheme.posAccent, width: 1.5),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              Text(
                'ยินดีต้อนรับ, ${user?.displayName ?? "ลูกค้า"}',
                style: AppleTheme.body.copyWith(
                  color: AppleTheme.secondaryLabel,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
