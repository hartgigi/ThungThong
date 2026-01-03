import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../services/stock_notification_service.dart';
import '../../models/order_model.dart';
import '../../models/menu_model.dart';
import '../../models/restaurant_model.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/apple_card.dart';
import '../../widgets/apple_section.dart';
import '../../widgets/apple_stat_card.dart';
import '../../widgets/blur_app_bar.dart';
import '../../utils/device_performance.dart';
import 'dart:ui';
import 'tables_screen.dart';
import 'menus_screen.dart';
import 'restaurant_setup_screen.dart';
import 'restaurant_profile_screen.dart';
import 'restaurant_edit_screen.dart';
import 'orders_screen.dart';
import 'order_detail_screen.dart';
import '../feed/feed_screen.dart';
import 'printer/printer_settings_screen.dart';
import 'restaurant_settings_screen.dart';
import 'pos/pos_screen.dart';
import '../../services/order_print_listener.dart';
import '../../services/notification_listener.dart' as notification;
import '../../services/stock_deduction_listener.dart';
import '../../services/revenue_listener.dart';

class RestaurantHomeScreen extends StatefulWidget {
  const RestaurantHomeScreen({super.key});

  @override
  State<RestaurantHomeScreen> createState() => _RestaurantHomeScreenState();
}

class _RestaurantHomeScreenState extends State<RestaurantHomeScreen> {
  int _currentIndex = 0;

  @override
  void initState() {
    super.initState();
    // Setup global order listener when screen is created
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      debugPrint('🔧 [RestaurantHomeScreen] Starting listener setup...');
      await _setupNotificationListener(); // Setup notification listener (decoupled from order creation)
      await _setupOrderPrintListener(); // Setup order print listener (decoupled from order creation)
      _setupStockDeductionListener(); // Setup stock deduction listener (decoupled from order payment)
      _setupRevenueListener(); // Setup revenue listener (decoupled from order payment)
      _setupGlobalOrderListener(); // Setup stock notification listener (still needed)
      _cleanupOldOrders(); // ลบออเดอร์เก่าที่ผ่านไปแล้ว 1 วัน
      debugPrint('✅ [RestaurantHomeScreen] All listeners setup complete');
    });
  }

  // ลบออเดอร์เก่าที่ผ่านไปแล้ว 1 วันอัตโนมัติ
  Future<void> _cleanupOldOrders() async {
    try {
      // รอสักครู่เพื่อไม่ให้กระทบการโหลดหน้าจอ
      await Future.delayed(const Duration(seconds: 2));

      // ตรวจสอบว่า widget ยัง mounted อยู่ก่อนใช้ context
      if (!mounted) return;

      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;

      // ลบเฉพาะออเดอร์ของร้านค้านี้เท่านั้น
      if (user?.restaurantId != null) {
        final deletedCount = await DatabaseService().deleteOldOrders(
          restaurantId: user!.restaurantId!,
          daysOld: 1,
        );
        if (deletedCount > 0) {
          debugPrint('✅ ลบออเดอร์เก่าแล้ว $deletedCount ออเดอร์');
        }
      }
    } catch (e) {
      debugPrint('⚠️ เกิดข้อผิดพลาดในการลบออเดอร์เก่า: $e');
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
    }
  }

  @override
  void dispose() {
    // ⚠️ ไม่ dispose listeners ที่นี่ - ให้ listeners เป็น persistent
    // เพราะ listeners ต้องทำงานต่อแม้จะ navigate ไปหน้าอื่น
    // listeners จะถูก dispose เมื่อ user logout หรือแอปถูกปิด
    // StockNotificationService().stopStockListener(); // ยังคงหยุด stock listener เพราะมันใช้ Firestore stream โดยตรง
    StockNotificationService().stopStockListener();
    super.dispose();
  }

  /// ตั้งค่า NotificationListener สำหรับแจ้งเตือนเมื่อ order ถูกสร้างหรือ status เปลี่ยนแปลง
  /// ใช้ event system แทนการฟัง Firestore stream โดยตรง
  Future<void> _setupNotificationListener() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      final restaurantId = user?.restaurantId;

      if (restaurantId == null) {
        debugPrint(
          '⚠️ [NotificationListener] No restaurant ID - listener not initialized',
        );
        return;
      }

      // Initialize NotificationListener สำหรับร้านนี้
      debugPrint(
        '🔔 [RestaurantHomeScreen] Initializing NotificationListener for restaurant: $restaurantId',
      );
      await notification.NotificationListener().initialize(restaurantId);
      debugPrint(
        '✅ [NotificationListener] Initialized for restaurant: $restaurantId',
      );
    } catch (e, stackTrace) {
      debugPrint('❌ [NotificationListener] Error setting up listener: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ไม่ throw error - notification error ไม่ควรทำให้ order fail
    }
  }

  /// ตั้งค่า StockDeductionListener สำหรับหัก stock เมื่อ order ถูกจ่ายเงิน
  /// ใช้ event system แทนการเรียก stock deduction โดยตรง
  void _setupStockDeductionListener() {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      final restaurantId = user?.restaurantId;

      if (restaurantId == null) {
        debugPrint(
          '⚠️ [StockDeductionListener] No restaurant ID - listener not initialized',
        );
        return;
      }

      // Initialize StockDeductionListener สำหรับร้านนี้
      StockDeductionListener().initialize(restaurantId);
      debugPrint(
        '✅ [StockDeductionListener] Initialized for restaurant: $restaurantId',
      );
    } catch (e, stackTrace) {
      debugPrint('❌ [StockDeductionListener] Error setting up listener: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ไม่ throw error - stock deduction error ไม่ควรทำให้ order payment fail
    }
  }

  /// ตั้งค่า RevenueListener สำหรับบันทึกรายได้เมื่อ order ถูกจ่ายเงิน
  /// ใช้ event system แทนการบันทึกรายได้โดยตรง
  void _setupRevenueListener() {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      final restaurantId = user?.restaurantId;

      if (restaurantId == null) {
        debugPrint(
          '⚠️ [RevenueListener] No restaurant ID - listener not initialized',
        );
        return;
      }

      // Initialize RevenueListener สำหรับร้านนี้
      RevenueListener().initialize(restaurantId);
      debugPrint(
        '✅ [RevenueListener] Initialized for restaurant: $restaurantId',
      );
    } catch (e, stackTrace) {
      debugPrint('❌ [RevenueListener] Error setting up listener: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ไม่ throw error - revenue logging error ไม่ควรทำให้ order payment fail
    }
  }

  void _setupGlobalOrderListener() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    if (user?.restaurantId != null) {
      final restaurantId = user!.restaurantId!;

      // Start stock notification listener (สำหรับแจ้งเตือน stock ต่ำ)
      // Note: StockDeductionListener จัดการ stock deduction เมื่อ order paid แล้ว
      StockNotificationService().startStockListener(restaurantId);
    }
  }

  /// ตั้งค่า OrderPrintListener สำหรับพิมพ์อัตโนมัติ
  /// ใช้ event system แทนการเรียก printer โดยตรง
  Future<void> _setupOrderPrintListener() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      final restaurantId = user?.restaurantId;

      if (restaurantId == null) {
        debugPrint(
          '⚠️ [OrderPrintListener] No restaurant ID - listener not initialized',
        );
        return;
      }

      // Initialize OrderPrintListener สำหรับร้านนี้
      debugPrint(
        '🖨️ [RestaurantHomeScreen] Initializing OrderPrintListener for restaurant: $restaurantId',
      );
      await OrderPrintListener().initialize(restaurantId);

      // Set error alert callback (optional - แสดง alert เมื่อพิมพ์ไม่ได้)
      OrderPrintListener().onPrintErrorAlert = (message, {details}) {
        // Show snackbar notification
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    message,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                  if (details != null && details.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(top: 4),
                      child: Text(
                        details,
                        style: const TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
              backgroundColor: Colors.red,
              duration: const Duration(seconds: 5),
              behavior: SnackBarBehavior.floating,
            ),
          );
        }
      };

      debugPrint(
        '✅ [OrderPrintListener] Initialized for restaurant: $restaurantId',
      );

      // [DEPRECATED] BackgroundPrintWorker - ไม่จำเป็นแล้วเพราะ OrderPrintListener จัดการแล้ว
      // เก็บไว้เพื่อ backward compatibility แต่จะไม่ initialize
      // Note: OrderPrintListener จัดการ printing, offline queue, และ retry แล้ว
      // BackgroundPrintWorker().initialize() - Commented out, use OrderPrintListener instead
    } catch (e, stackTrace) {
      debugPrint('❌ [OrderPrintListener] Error setting up listener: $e');
      debugPrint('   Stack trace: $stackTrace');
      // ไม่ throw error - แค่ log (order flow ต้องไม่พัง)
    }
  }

  // [DEPRECATED] _setupAutoPrint() - ใช้ OrderPrintListener แทนแล้ว

  List<Widget> get _screens {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    final hasRestaurant = user?.restaurantId != null;

    return [
      const RestaurantDashboardScreen(),
      const OrdersScreen(),
      const TablesScreen(),
      const MenusScreen(),
      if (hasRestaurant)
        const RestaurantProfileScreen()
      else
        const FeedScreen(),
      if (hasRestaurant) const FeedScreen(),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;
    final hasRestaurant = user?.restaurantId != null;
    final screens = _screens;

    // Reset index if it's out of bounds
    if (_currentIndex >= screens.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          setState(() {
            _currentIndex = 0;
          });
        }
      });
    }

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      body: screens[_currentIndex.clamp(0, screens.length - 1)],
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: AppleTheme.blurBackground.withOpacity(0.95),
          border: Border(
            top: BorderSide(
              color: AppleTheme.posAccentLight.withOpacity(0.3),
              width: 0.5,
            ),
          ),
        ),
        child: Builder(
          builder: (context) {
            // Optimize blur for low-end devices
            final sigma = DevicePerformance.getBlurSigma(context);
            final enableBlur = DevicePerformance.shouldEnableBlur(context);

            final bottomNavBar = BottomNavigationBar(
              currentIndex: _currentIndex.clamp(0, screens.length - 1),
              onTap: (index) {
                setState(() {
                  _currentIndex = index;
                });
              },
              type: BottomNavigationBarType.fixed,
              backgroundColor: Colors.transparent,
              elevation: 0,
              selectedItemColor: AppleTheme.posAccent,
              unselectedItemColor: AppleTheme.secondaryLabel,
              selectedLabelStyle: AppleTheme.caption1.copyWith(
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: AppleTheme.caption1,
              items: hasRestaurant
                  ? [
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.dashboard_outlined),
                        activeIcon: Icon(Icons.dashboard),
                        label: 'หน้าหลัก',
                      ),
                      BottomNavigationBarItem(
                        icon: _buildOrderIconWithBadge(context),
                        label: 'ออเดอร์',
                      ),
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.table_restaurant_outlined),
                        activeIcon: Icon(Icons.table_restaurant),
                        label: 'โต๊ะ',
                      ),
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.restaurant_menu_outlined),
                        activeIcon: Icon(Icons.restaurant_menu),
                        label: 'เมนู',
                      ),
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.person_outline),
                        activeIcon: Icon(Icons.person),
                        label: 'โปรไฟล์',
                      ),
                      const BottomNavigationBarItem(
                        icon: Icon(Icons.feed_outlined),
                        activeIcon: Icon(Icons.feed),
                        label: 'Feed',
                      ),
                    ]
                  : const [
                      BottomNavigationBarItem(
                        icon: Icon(Icons.dashboard_outlined),
                        activeIcon: Icon(Icons.dashboard),
                        label: 'หน้าหลัก',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.table_restaurant_outlined),
                        activeIcon: Icon(Icons.table_restaurant),
                        label: 'โต๊ะ',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.restaurant_menu_outlined),
                        activeIcon: Icon(Icons.restaurant_menu),
                        label: 'เมนู',
                      ),
                      BottomNavigationBarItem(
                        icon: Icon(Icons.feed_outlined),
                        activeIcon: Icon(Icons.feed),
                        label: 'Feed',
                      ),
                    ],
            );

            // Apply blur only if enabled and sigma > 0
            if (enableBlur && sigma > 0) {
              return ClipRect(
                child: BackdropFilter(
                  filter: ImageFilter.blur(sigmaX: sigma, sigmaY: sigma),
                  child: bottomNavBar,
                ),
              );
            }

            // Fallback: no blur for very low-end devices
            return bottomNavBar;
          },
        ),
      ),
    );
  }

  Widget _buildOrderIconWithBadge(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return const Icon(Icons.receipt_long);
    }

    return StreamBuilder<List<OrderModel>>(
      stream: DatabaseService().getPendingOrdersByRestaurant(
        user!.restaurantId!,
      ),
      builder: (context, snapshot) {
        final pendingCount = snapshot.data?.length ?? 0;

        if (pendingCount == 0) {
          return const Icon(Icons.receipt_long);
        }

        return Stack(
          clipBehavior: Clip.none,
          children: [
            const Icon(Icons.receipt_long),
            Positioned(
              right: -8,
              top: -8,
              child: Container(
                padding: const EdgeInsets.all(4),
                decoration: const BoxDecoration(
                  color: AppleTheme.systemRed,
                  shape: BoxShape.circle,
                ),
                constraints: const BoxConstraints(minWidth: 16, minHeight: 16),
                child: Text(
                  pendingCount > 99 ? '99+' : '$pendingCount',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                  ),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}

class RestaurantDashboardScreen extends StatefulWidget {
  const RestaurantDashboardScreen({super.key});

  @override
  State<RestaurantDashboardScreen> createState() =>
      _RestaurantDashboardScreenState();
}

class _RestaurantDashboardScreenState extends State<RestaurantDashboardScreen> {
  // Password protection removed - using AppleStatCard instead

  @override
  Widget build(BuildContext context) {
    if (!mounted) return const SizedBox.shrink();
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(
        title: 'หน้าหลัก',
        actions: [
          IconButton(
            icon: const Icon(Icons.logout_outlined),
            tooltip: 'ออกจากระบบ',
            onPressed: () async {
              await authProvider.signOut();
              if (context.mounted) {
                Navigator.of(context).pushReplacementNamed('/login');
              }
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.only(top: AppleTheme.spacingS),
          child: user?.restaurantId == null
              ? _buildNoRestaurantView(context)
              : _buildRestaurantView(context, user!.restaurantId!),
        ),
      ),
    );
  }

  Widget _buildNoRestaurantView(BuildContext context) {
    final userName =
        Provider.of<AuthProvider>(context).user?.displayName ?? 'ร้านค้า';

    return SingleChildScrollView(
      padding: const EdgeInsets.all(AppleTheme.spacingM),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Welcome Card
          AppleCard(
            padding: const EdgeInsets.all(AppleTheme.spacingXL),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppleTheme.posAccent.withOpacity(0.15),
                        borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                      ),
                      child: const Icon(
                        Icons.storefront_rounded,
                        color: AppleTheme.posAccent,
                        size: 36,
                      ),
                    ),
                    const SizedBox(width: AppleTheme.spacingM),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'ยินดีต้อนรับ',
                            style: AppleTheme.title2.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: AppleTheme.spacingXS),
                          Text(
                            userName,
                            style: AppleTheme.body.copyWith(
                              color: AppleTheme.secondaryLabel,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppleTheme.spacingXL),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const RestaurantSetupScreen(),
                        ),
                      );
                    },
                    icon: const Icon(Icons.settings_outlined, size: 20),
                    label: const Text('ตั้งค่าร้าน'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppleTheme.posAccent,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppleTheme.spacingM,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
              ],
            ),
          ),

          const SizedBox(height: AppleTheme.spacingXL),

          // Quick Actions Section
          AppleSection(title: 'เมนูด่วน', child: _buildQuickActions(context)),
        ],
      ),
    );
  }

  Widget _buildRestaurantView(BuildContext context, String restaurantId) {
    return FutureBuilder(
      future: DatabaseService().getRestaurant(restaurantId),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }

        if (snapshot.hasError) {
          return Center(child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'));
        }

        final restaurant = snapshot.data;

        return SingleChildScrollView(
          padding: const EdgeInsets.all(AppleTheme.spacingM),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // Restaurant Profile Card
              _buildRestaurantProfileCard(context, restaurant),
              const SizedBox(height: AppleTheme.spacingL),

              // Statistics Cards
              _buildStatisticsCards(context, restaurantId),
              const SizedBox(height: AppleTheme.spacingL),

              // Recent Orders Summary
              _buildRecentOrdersSummary(context, restaurantId),
              const SizedBox(height: AppleTheme.spacingL),

              // Quick Actions Section
              _buildQuickActionsSection(context),

              const SizedBox(height: AppleTheme.spacingXL),
            ],
          ),
        );
      },
    );
  }

  Widget _buildRestaurantProfileCard(
    BuildContext context,
    RestaurantModel? restaurant,
  ) {
    return AppleCard(
      padding: const EdgeInsets.all(AppleTheme.spacingL),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Hero(
                tag: 'restaurant_image_${restaurant?.id}',
                child: Container(
                  width: 72,
                  height: 72,
                  decoration: BoxDecoration(
                    color: AppleTheme.posAccent.withOpacity(0.15),
                    borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                    child:
                        restaurant?.imageUrl != null &&
                            restaurant!.imageUrl!.isNotEmpty
                        ? CachedNetworkImage(
                            imageUrl: restaurant.imageUrl!,
                            fit: BoxFit.cover,
                            placeholder: (context, url) => const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                            errorWidget: (context, url, error) => const Icon(
                              Icons.store_rounded,
                              size: 36,
                              color: AppleTheme.posAccent,
                            ),
                          )
                        : const Icon(
                            Icons.store_rounded,
                            size: 36,
                            color: AppleTheme.posAccent,
                          ),
                  ),
                ),
              ),
              const SizedBox(width: AppleTheme.spacingM),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      restaurant?.name ?? 'ร้านค้า',
                      style: AppleTheme.title2.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    if (restaurant?.description != null) ...[
                      const SizedBox(height: AppleTheme.spacingXS),
                      Text(
                        restaurant!.description!,
                        style: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: AppleTheme.spacingL),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const RestaurantEditScreen(),
                  ),
                );
              },
              icon: const Icon(Icons.edit_outlined, size: 18),
              label: const Text('จัดการโปรไฟล์ร้าน'),
              style: OutlinedButton.styleFrom(
                foregroundColor: AppleTheme.posAccent,
                side: BorderSide(
                  color: AppleTheme.posAccent.withOpacity(0.5),
                  width: 1.5,
                ),
                padding: const EdgeInsets.symmetric(
                  vertical: AppleTheme.spacingM,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatisticsCards(BuildContext context, String restaurantId) {
    return AppleSection(
      title: 'สถิติวันนี้',
      child: StreamBuilder<List<OrderModel>>(
        stream: DatabaseService().getOrdersByRestaurant(restaurantId),
        builder: (context, ordersSnapshot) {
          final allOrders = ordersSnapshot.data ?? [];
          final today = DateTime.now();
          final todayStart = DateTime(today.year, today.month, today.day);

          final todayOrders = allOrders.where((order) {
            return order.createdAt.isAfter(todayStart) &&
                (order.status == OrderStatus.completed ||
                    order.status == OrderStatus.paid);
          }).toList();

          final pendingOrders = allOrders
              .where((o) => o.status == OrderStatus.pending)
              .length;

          return StreamBuilder<List<MenuModel>>(
            stream: DatabaseService().getMenusByRestaurantStream(restaurantId),
            builder: (context, menusSnapshot) {
              final menuCount = menusSnapshot.data?.length ?? 0;

              return GridView.count(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                crossAxisCount: 2,
                crossAxisSpacing: AppleTheme.spacingM,
                mainAxisSpacing: AppleTheme.spacingM,
                childAspectRatio: 0.95, // เพิ่มพื้นที่ให้มากขึ้น
                children: [
                  AppleStatCard(
                    icon: Icons.receipt_long_rounded,
                    value: todayOrders.length.toString(),
                    label: 'ออเดอร์วันนี้',
                    iconColor: AppleTheme.systemBlue,
                  ),
                  AppleStatCard(
                    icon: Icons.access_time_rounded,
                    value: pendingOrders.toString(),
                    label: 'รอการยืนยัน',
                    iconColor: AppleTheme.posAccent,
                  ),
                  AppleStatCard(
                    icon: Icons.restaurant_menu_rounded,
                    value: menuCount.toString(),
                    label: 'เมนูทั้งหมด',
                    iconColor: AppleTheme.systemPurple,
                  ),
                ],
              );
            },
          );
        },
      ),
    );
  }

  // Removed unused methods: _buildStatCard, _buildOrdersStatCard, _buildRevenueStatCard
  // Removed password protection methods - no longer needed with AppleStatCard

  Widget _buildRecentOrdersSummary(BuildContext context, String restaurantId) {
    return AppleSection(
      title: 'ออเดอร์ล่าสุด',
      action: TextButton(
        onPressed: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const OrdersScreen()));
        },
        child: const Text('ดูทั้งหมด'),
      ),
      child: StreamBuilder<List<OrderModel>>(
        stream: DatabaseService().getOrdersByRestaurant(restaurantId),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(AppleTheme.spacingXL),
                child: CircularProgressIndicator(),
              ),
            );
          }

          final orders = snapshot.data ?? [];
          final recentOrders = orders.take(5).toList();

          if (recentOrders.isEmpty) {
            return AppleCard(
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
                      'ยังไม่มีออเดอร์',
                      style: AppleTheme.body.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return AppleCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: recentOrders.asMap().entries.map((entry) {
                final index = entry.key;
                final order = entry.value;
                final isLast = index == recentOrders.length - 1;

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
                          color: _getStatusColor(
                            order.status,
                          ).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                        child: Icon(
                          _getStatusIcon(order.status),
                          color: _getStatusColor(order.status),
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
                        '${order.totalPrice.toStringAsFixed(0)} บาท • ${_formatOrderTime(order.createdAt)}',
                        style: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                      ),
                      trailing: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: _getStatusColor(
                            order.status,
                          ).withOpacity(0.15),
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusL,
                          ),
                        ),
                        child: Text(
                          _getStatusText(order.status),
                          style: AppleTheme.caption1.copyWith(
                            fontWeight: FontWeight.w700,
                            color: _getStatusColor(order.status),
                          ),
                        ),
                      ),
                      onTap: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) =>
                                OrderDetailScreen(order: order),
                          ),
                        );
                      },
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
          );
        },
      ),
    );
  }

  Widget _buildQuickActionsSection(BuildContext context) {
    return AppleSection(title: 'เมนูด่วน', child: _buildQuickActions(context));
  }

  Color _getStatusColor(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return AppleTheme.systemOrange;
      case OrderStatus.confirmed:
        return AppleTheme.systemBlue;
      case OrderStatus.preparing:
        return AppleTheme.systemPurple;
      case OrderStatus.ready:
        return AppleTheme.systemGreen;
      case OrderStatus.completed:
        return AppleTheme.systemTeal;
      case OrderStatus.paid:
        return AppleTheme.systemGreen;
      case OrderStatus.cancelled:
        return AppleTheme.systemRed;
    }
  }

  IconData _getStatusIcon(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return Icons.access_time;
      case OrderStatus.confirmed:
        return Icons.check_circle_outline;
      case OrderStatus.preparing:
        return Icons.restaurant;
      case OrderStatus.ready:
        return Icons.restaurant_menu;
      case OrderStatus.completed:
        return Icons.check_circle;
      case OrderStatus.paid:
        return Icons.payment;
      case OrderStatus.cancelled:
        return Icons.cancel;
    }
  }

  String _getStatusText(OrderStatus status) {
    switch (status) {
      case OrderStatus.pending:
        return 'รอยืนยัน';
      case OrderStatus.confirmed:
        return 'ยืนยันแล้ว';
      case OrderStatus.preparing:
        return 'กำลังทำ';
      case OrderStatus.ready:
        return 'พร้อมเสิร์ฟ';
      case OrderStatus.completed:
        return 'เสร็จสิ้น';
      case OrderStatus.paid:
        return 'จ่ายแล้ว';
      case OrderStatus.cancelled:
        return 'ยกเลิก';
    }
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

  Widget _buildQuickActions(BuildContext context) {
    final actions = [
      _QuickActionData(
        icon: Icons.table_restaurant_rounded,
        title: 'จัดการโต๊ะ',
        color: AppleTheme.systemBlue,
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const TablesScreen()));
        },
      ),
      _QuickActionData(
        icon: Icons.restaurant_menu_rounded,
        title: 'จัดการเมนู',
        color: AppleTheme.systemGreen,
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const MenusScreen()));
        },
      ),
      _QuickActionData(
        icon: Icons.point_of_sale_rounded,
        title: 'POS หน้าร้าน',
        color: AppleTheme.posAccent,
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const PosScreen()));
        },
      ),
      _QuickActionData(
        icon: Icons.qr_code_rounded,
        title: 'QR Code',
        color: AppleTheme.systemTeal,
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const TablesScreen()));
        },
      ),
      _QuickActionData(
        icon: Icons.feed_rounded,
        title: 'Feed',
        color: AppleTheme.systemPurple,
        onTap: () {
          Navigator.of(
            context,
          ).push(MaterialPageRoute(builder: (context) => const FeedScreen()));
        },
      ),
      _QuickActionData(
        icon: Icons.print_rounded,
        title: 'เครื่องพิมพ์',
        color: AppleTheme.systemIndigo,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const PrinterSettingsScreen()),
          );
        },
      ),
      _QuickActionData(
        icon: Icons.settings_rounded,
        title: 'การตั้งค่า',
        color: AppleTheme.tertiaryLabel,
        onTap: () {
          Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const RestaurantSettingsScreen()),
          );
        },
      ),
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: AppleTheme.spacingM,
        mainAxisSpacing: AppleTheme.spacingM,
        childAspectRatio: 0.85, // เพิ่มพื้นที่ให้มากขึ้น
      ),
      itemCount: actions.length,
      itemBuilder: (context, index) {
        final action = actions[index];
        return _buildQuickActionCard(
          icon: action.icon,
          title: action.title,
          color: action.color,
          onTap: action.onTap,
        );
      },
    );
  }

  Widget _buildQuickActionCard({
    required IconData icon,
    required String title,
    required Color color,
    required VoidCallback onTap,
  }) {
    return AppleCard(
      onTap: onTap,
      padding: const EdgeInsets.all(AppleTheme.spacingM),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppleTheme.radiusL),
            ),
            child: Icon(icon, color: color, size: 28),
          ),
          const SizedBox(height: AppleTheme.spacingS),
          Flexible(
            child: Text(
              title,
              style: AppleTheme.headline.copyWith(
                color: AppleTheme.label,
                fontWeight: FontWeight.w600,
                fontSize: 15,
              ),
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _QuickActionData {
  final IconData icon;
  final String title;
  final Color color;
  final VoidCallback onTap;

  _QuickActionData({
    required this.icon,
    required this.title,
    required this.color,
    required this.onTap,
  });
}
