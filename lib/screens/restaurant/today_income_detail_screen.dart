import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../services/revenue_password_service.dart';
import '../../models/order_model.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import '../../widgets/apple_section.dart';

class TodayIncomeDetailScreen extends StatefulWidget {
  const TodayIncomeDetailScreen({super.key});

  @override
  State<TodayIncomeDetailScreen> createState() =>
      _TodayIncomeDetailScreenState();
}

class _TodayIncomeDetailScreenState extends State<TodayIncomeDetailScreen> {
  @override
  void initState() {
    super.initState();
    // ไม่ต้องตรวจสอบ unlock status เพราะเราจะลบเมื่อออกจากหน้าจอ
  }

  @override
  void dispose() {
    // เมื่อออกจากหน้าจอ ให้ลบ unlock status เพื่อให้ต้องใส่รหัสใหม่ทุกครั้ง
    RevenuePasswordService().lock();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'รายได้วันนี้'),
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
      appBar: BlurAppBar(title: 'รายได้วันนี้'),
      body: StreamBuilder<List<OrderModel>>(
        stream: DatabaseService().getOrdersByRestaurant(user!.restaurantId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }

          if (snapshot.hasError) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.error_outline_rounded,
                      size: 64,
                      color: AppleTheme.systemRed,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      'เกิดข้อผิดพลาด',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.label,
                      ),
                    ),
                    const SizedBox(height: AppleTheme.spacingS),
                    Text(
                      '${snapshot.error}',
                      style: AppleTheme.body.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              ),
            );
          }

          final allOrders = snapshot.data ?? [];
          final today = DateTime.now();
          final todayStart = DateTime(today.year, today.month, today.day);
          final todayEnd = todayStart.add(const Duration(days: 1));

          // แสดงเฉพาะออเดอร์ที่สร้างวันนี้และมี status เป็น completed หรือ paid
          final todayOrders = allOrders.where((order) {
            final orderDate = order.createdAt;
            final isToday =
                orderDate.isAfter(todayStart) && orderDate.isBefore(todayEnd);
            final isCompletedOrPaid =
                order.status == OrderStatus.completed ||
                order.status == OrderStatus.paid;
            return isToday && isCompletedOrPaid;
          }).toList();

          final todayRevenue = todayOrders.fold<double>(
            0.0,
            (sum, order) => sum + order.totalPrice,
          );

          return SingleChildScrollView(
            padding: const EdgeInsets.all(AppleTheme.spacingM),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Summary Card
                AppleCard(
                  padding: const EdgeInsets.all(AppleTheme.spacingXL),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            width: 64,
                            height: 64,
                            decoration: BoxDecoration(
                              color: AppleTheme.systemGreen.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusL,
                              ),
                            ),
                            child: Icon(
                              Icons.account_balance_wallet_rounded,
                              size: 32,
                              color: AppleTheme.systemGreen,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: AppleTheme.spacingL),
                      Text(
                        'รายได้รวมวันนี้',
                        style: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingXS),
                      Text(
                        '฿${todayRevenue.toStringAsFixed(2)}',
                        style: AppleTheme.largeTitle.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingM),
                      Text(
                        'จำนวนออเดอร์: ${todayOrders.length} ออเดอร์',
                        style: AppleTheme.body.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingL),

                // Orders List
                AppleSection(
                  title: 'รายการออเดอร์',
                  child: todayOrders.isEmpty
                      ? AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingXXXL),
                          child: Center(
                            child: Column(
                              children: [
                                Icon(
                                  Icons.receipt_long_outlined,
                                  size: 48,
                                  color: AppleTheme.tertiaryLabel,
                                ),
                                const SizedBox(height: AppleTheme.spacingM),
                                Text(
                                  'ยังไม่มีรายได้วันนี้',
                                  style: AppleTheme.body.copyWith(
                                    color: AppleTheme.secondaryLabel,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        )
                      : AppleCard(
                          padding: EdgeInsets.zero,
                          child: Column(
                            children: todayOrders.asMap().entries.map((entry) {
                              final index = entry.key;
                              final order = entry.value;
                              final isLast = index == todayOrders.length - 1;

                              return Column(
                                children: [
                                  ListTile(
                                    contentPadding: const EdgeInsets.symmetric(
                                      horizontal: AppleTheme.spacingM,
                                      vertical: AppleTheme.spacingS,
                                    ),
                                    leading: Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppleTheme.systemGreen
                                            .withOpacity(0.15),
                                        borderRadius: BorderRadius.circular(
                                          AppleTheme.radiusM,
                                        ),
                                      ),
                                      child: Icon(
                                        Icons.receipt_long_rounded,
                                        color: AppleTheme.systemGreen,
                                        size: 22,
                                      ),
                                    ),
                                    title: Text(
                                      'โต๊ะ ${order.tableNumber}',
                                      style: AppleTheme.headline.copyWith(
                                        color: AppleTheme.label,
                                      ),
                                    ),
                                    subtitle: Text(
                                      _formatOrderTime(order.createdAt),
                                      style: AppleTheme.subheadline.copyWith(
                                        color: AppleTheme.secondaryLabel,
                                      ),
                                    ),
                                    trailing: Text(
                                      '฿${order.totalPrice.toStringAsFixed(2)}',
                                      style: AppleTheme.headline.copyWith(
                                        color: AppleTheme.systemGreen,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                  ),
                                  if (!isLast)
                                    Divider(
                                      height: 1,
                                      indent: AppleTheme.spacingM,
                                      endIndent: AppleTheme.spacingM,
                                      color: AppleTheme.separator,
                                    ),
                                ],
                              );
                            }).toList(),
                          ),
                        ),
                ),
                const SizedBox(height: AppleTheme.spacingXL),
              ],
            ),
          );
        },
      ),
    );
  }

  String _formatOrderTime(DateTime dateTime) {
    final now = DateTime.now();
    final difference = now.difference(dateTime);

    if (difference.inMinutes < 1) {
      return 'เมื่อสักครู่';
    } else if (difference.inMinutes < 60) {
      return '${difference.inMinutes} นาทีที่แล้ว';
    } else if (difference.inHours < 24) {
      return '${difference.inHours} ชั่วโมงที่แล้ว';
    } else {
      return '${difference.inDays} วันที่แล้ว';
    }
  }
}
