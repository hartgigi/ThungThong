import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/revenue_password_service.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import '../../widgets/apple_section.dart';
import '../../widgets/password_dialogs.dart';
import 'today_income_detail_screen.dart';
import 'printer/printer_settings_screen.dart';
import 'stock_list_screen.dart';

class RestaurantSettingsScreen extends StatefulWidget {
  const RestaurantSettingsScreen({super.key});

  @override
  State<RestaurantSettingsScreen> createState() =>
      _RestaurantSettingsScreenState();
}

class _RestaurantSettingsScreenState extends State<RestaurantSettingsScreen> {
  Future<void> _handleIncomeCardTap() async {
    if (!mounted) return;

    // Capture Navigator และ ScaffoldMessenger ก่อน await
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    final passwordService = RevenuePasswordService();
    final hasPassword = await passwordService.hasPassword();

    if (!hasPassword) {
      // ยังไม่มีรหัสผ่าน - แสดง dialog ให้ตั้งรหัสผ่าน
      if (!mounted) return;
      final password = await showSetPasswordDialog(context);
      if (password != null && password.isNotEmpty) {
        await passwordService.setPassword(password);
        // หลังจากตั้งรหัสผ่านสำเร็จ ให้ยืนยันอีกครั้ง
        if (!mounted) return;
        final verifyPassword = await showVerifyPasswordDialog(context);
        if (verifyPassword != null && verifyPassword.isNotEmpty) {
          final isValid = await passwordService.verifyPassword(verifyPassword);
          if (isValid && mounted) {
            // ไม่ต้องเก็บ unlock status - ให้ต้องใส่รหัสทุกครั้ง
            if (!mounted) return;
            // รอให้ dialog ปิดก่อน navigate
            await Future.delayed(const Duration(milliseconds: 200));
            if (!mounted) return;
            navigator.push(
              MaterialPageRoute(
                builder: (context) => const TodayIncomeDetailScreen(),
              ),
            );
          } else if (mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: const Text('รหัสผ่านไม่ถูกต้อง'),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
              ),
            );
          }
        }
      }
    } else {
      // มีรหัสผ่านแล้ว - ต้องยืนยันรหัสผ่านทุกครั้ง (ไม่ตรวจสอบ unlock status)
      if (!mounted) return;
      final verifyPassword = await showVerifyPasswordDialog(context);
      if (verifyPassword != null && verifyPassword.isNotEmpty) {
        try {
          final isValid = await passwordService.verifyPassword(verifyPassword);
          if (isValid && mounted) {
            // ไม่ต้องเก็บ unlock status - ให้ต้องใส่รหัสทุกครั้ง
            if (!mounted) return;
            // รอให้ dialog ปิดก่อน navigate
            await Future.delayed(const Duration(milliseconds: 200));
            if (!mounted) return;
            navigator.push(
              MaterialPageRoute(
                builder: (context) => const TodayIncomeDetailScreen(),
              ),
            );
          } else if (mounted) {
            debugPrint('❌ Password verification failed');
            messenger.showSnackBar(
              SnackBar(
                content: const Text('รหัสผ่านไม่ถูกต้อง'),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
              ),
            );
          }
        } catch (e) {
          debugPrint('❌ Error verifying password: $e');
          if (mounted) {
            messenger.showSnackBar(
              SnackBar(
                content: Text('เกิดข้อผิดพลาด: ${e.toString()}'),
                behavior: SnackBarBehavior.floating,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
              ),
            );
          }
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'การตั้งค่า'),
        body: Center(
          child: AppleCard(
            padding: const EdgeInsets.all(AppleTheme.spacingXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.store_outlined,
                  size: 64,
                  color: AppleTheme.tertiaryLabel,
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Text(
                  'กรุณาตั้งค่าร้านก่อน',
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

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(title: 'การตั้งค่า'),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AppleTheme.spacingM),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Today's Income Card
            AppleSection(
              title: 'รายได้วันนี้',
              child: AppleCard(
                onTap: _handleIncomeCardTap,
                padding: const EdgeInsets.all(AppleTheme.spacingL),
                child: Row(
                  children: [
                    Container(
                      width: 56,
                      height: 56,
                      decoration: BoxDecoration(
                        color: AppleTheme.systemGreen.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                      ),
                      child: Icon(
                        Icons.account_balance_wallet_rounded,
                        color: AppleTheme.systemGreen,
                        size: 28,
                      ),
                    ),
                    const SizedBox(width: AppleTheme.spacingM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'รายได้วันนี้',
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: AppleTheme.spacingXS),
                          Text(
                            'กดเพื่อดูรายละเอียด',
                            style: AppleTheme.subheadline.copyWith(
                              color: AppleTheme.secondaryLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: AppleTheme.tertiaryLabel,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: AppleTheme.spacingL),

            // Other Settings
            AppleSection(
              title: 'การตั้งค่าอื่นๆ',
              child: Column(
                children: [
                  AppleCard(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const StockListScreen(),
                        ),
                      );
                    },
                    padding: const EdgeInsets.all(AppleTheme.spacingM),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppleTheme.systemBlue.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                          child: Icon(
                            Icons.inventory_2_rounded,
                            color: AppleTheme.systemBlue,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: AppleTheme.spacingM),
                        Expanded(
                          child: Text(
                            'สต๊อก',
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppleTheme.tertiaryLabel,
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppleTheme.spacingM),
                  AppleCard(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => const PrinterSettingsScreen(),
                        ),
                      );
                    },
                    padding: const EdgeInsets.all(AppleTheme.spacingM),
                    child: Row(
                      children: [
                        Container(
                          width: 40,
                          height: 40,
                          decoration: BoxDecoration(
                            color: AppleTheme.systemIndigo.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                          child: Icon(
                            Icons.print_rounded,
                            color: AppleTheme.systemIndigo,
                            size: 22,
                          ),
                        ),
                        const SizedBox(width: AppleTheme.spacingM),
                        Expanded(
                          child: Text(
                            'ตั้งค่าเครื่องพิมพ์',
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        Icon(
                          Icons.chevron_right_rounded,
                          color: AppleTheme.tertiaryLabel,
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppleTheme.spacingXL),
          ],
        ),
      ),
    );
  }
}
