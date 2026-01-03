import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import 'auth/login_screen.dart';
import 'restaurant/restaurant_home_screen.dart';
import 'customer/customer_home_screen.dart';
import '../models/user_model.dart';

class SplashScreen extends StatefulWidget {
  const SplashScreen({super.key});

  @override
  State<SplashScreen> createState() => _SplashScreenState();
}

class _SplashScreenState extends State<SplashScreen> {
  @override
  void initState() {
    super.initState();
    _navigateToHome();
  }

  Future<void> _navigateToHome() async {
    // รอให้ Firebase และระบบอื่นๆ initialize เสร็จ
    await Future.delayed(const Duration(seconds: 1));

    if (!mounted) return;

    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    
    // รอให้ auth provider โหลด user เสร็จ (รอสูงสุด 3 วินาที)
    for (int i = 0; i < 10; i++) {
      if (!mounted) return;
      
      final user = authProvider.user;
      
      // ถ้ายังไม่มี user ให้รอต่อ (อาจกำลังโหลดอยู่)
      if (user == null && i < 9) {
        await Future.delayed(const Duration(milliseconds: 300));
        continue;
      }
      
      // ถ้ามี user หรือรอครบแล้ว ให้ออกจาก loop
      break;
    }

    if (!mounted) return;

    final user = authProvider.user;

    if (user == null) {
      // ยังไม่ได้ login
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const LoginScreen()),
      );
    } else {
      // มี user แล้ว - ไปที่หน้าตาม role
      switch (user.role) {
        case UserRole.restaurant:
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const RestaurantHomeScreen()),
          );
          break;
        case UserRole.customer:
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(builder: (_) => const CustomerHomeScreen()),
          );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Container(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
            Colors.deepOrange.shade400,
            Colors.deepOrange.shade700,
            ],
          ),
        ),
        child: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // Logo หรือ Icon
              Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(24),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withValues(alpha: 0.2 * 255),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.restaurant_menu,
                  size: 80,
                  color: Colors.deepOrange,
                ),
              ),
              const SizedBox(height: 32),
              // ชื่อแอพ
              const Text(
                'Thungthong',
                style: TextStyle(
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                  letterSpacing: 2,
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'ระบบสั่งอาหารและจัดการร้าน',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.white70,
                ),
              ),
              const SizedBox(height: 48),
              // Loading indicator
              const CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

