import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/restaurant_model.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import 'restaurant_edit_screen.dart';
import '../feed/shared_posts_screen.dart';

class RestaurantProfileScreen extends StatefulWidget {
  const RestaurantProfileScreen({super.key});

  @override
  State<RestaurantProfileScreen> createState() =>
      _RestaurantProfileScreenState();
}

class _RestaurantProfileScreenState extends State<RestaurantProfileScreen> {
  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'โปรไฟล์ร้าน'),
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
      body: StreamBuilder<RestaurantModel?>(
        stream: DatabaseService().streamRestaurant(user!.restaurantId!),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return Scaffold(
              backgroundColor: AppleTheme.instagramBackground,
              appBar: BlurAppBar(title: 'โปรไฟล์ร้าน'),
              body: const Center(child: CircularProgressIndicator()),
            );
          }

          if (snapshot.hasError) {
            return Scaffold(
              backgroundColor: AppleTheme.instagramBackground,
              appBar: BlurAppBar(title: 'โปรไฟล์ร้าน'),
              body: Center(
                child: AppleCard(
                  padding: const EdgeInsets.all(AppleTheme.spacingXL),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline_rounded,
                        size: 48,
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
              ),
            );
          }

          final restaurant = snapshot.data;

          if (restaurant == null) {
            return Scaffold(
              backgroundColor: AppleTheme.instagramBackground,
              appBar: BlurAppBar(title: 'โปรไฟล์ร้าน'),
              body: Center(
                child: AppleCard(
                  padding: const EdgeInsets.all(AppleTheme.spacingXL),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.store_outlined,
                        size: 48,
                        color: AppleTheme.tertiaryLabel,
                      ),
                      const SizedBox(height: AppleTheme.spacingM),
                      Text(
                        'ไม่พบข้อมูลร้าน',
                        style: AppleTheme.headline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }

          return CustomScrollView(
            slivers: [
              // Hero Image with App Bar
              SliverAppBar(
                expandedHeight: 280,
                floating: false,
                pinned: true,
                elevation: 0,
                backgroundColor: AppleTheme.posAccent,
                flexibleSpace: FlexibleSpaceBar(
                  background: Stack(
                    fit: StackFit.expand,
                    children: [
                      // Restaurant Image
                      restaurant.imageUrl != null &&
                              restaurant.imageUrl!.isNotEmpty
                          ? CachedNetworkImage(
                              imageUrl: restaurant.imageUrl!,
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                color: AppleTheme.posAccent.withOpacity(0.3),
                                child: const Center(
                                  child: CircularProgressIndicator(),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: AppleTheme.posAccent.withOpacity(0.3),
                                child: Icon(
                                  Icons.store_rounded,
                                  size: 80,
                                  color: Colors.white.withOpacity(0.7),
                                ),
                              ),
                            )
                          : Container(
                              color: AppleTheme.posAccent.withOpacity(0.3),
                              child: Icon(
                                Icons.store_rounded,
                                size: 80,
                                color: Colors.white.withOpacity(0.7),
                              ),
                            ),
                      // Gradient Overlay
                      Container(
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [
                              Colors.transparent,
                              AppleTheme.posAccent.withOpacity(0.8),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                leading: IconButton(
                  icon: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.arrow_back_rounded,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                actions: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: IconButton(
                      icon: Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.2),
                          shape: BoxShape.circle,
                        ),
                        child: const Icon(
                          Icons.edit_rounded,
                          color: Colors.white,
                          size: 20,
                        ),
                      ),
                      onPressed: () async {
                        await Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const RestaurantEditScreen(),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
              // Content
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(
                    AppleTheme.spacingM,
                    AppleTheme.spacingL,
                    AppleTheme.spacingM,
                    AppleTheme.spacingXL,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Restaurant Name
                      Text(
                        restaurant.name,
                        style: AppleTheme.largeTitle.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingL),
                      // Description
                      if (restaurant.description != null &&
                          restaurant.description!.isNotEmpty) ...[
                        AppleCard(
                          padding: const EdgeInsets.all(AppleTheme.spacingL),
                          child: Text(
                            restaurant.description!,
                            style: AppleTheme.body.copyWith(
                              color: AppleTheme.secondaryLabel,
                              height: 1.6,
                            ),
                          ),
                        ),
                        const SizedBox(height: AppleTheme.spacingL),
                      ],
                      // Restaurant Info Card
                      AppleCard(
                        padding: const EdgeInsets.all(AppleTheme.spacingL),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Container(
                                  width: 48,
                                  height: 48,
                                  decoration: BoxDecoration(
                                    color: AppleTheme.posAccent.withOpacity(
                                      0.15,
                                    ),
                                    borderRadius: BorderRadius.circular(
                                      AppleTheme.radiusM,
                                    ),
                                  ),
                                  child: Icon(
                                    Icons.info_outline_rounded,
                                    color: AppleTheme.posAccent,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(width: AppleTheme.spacingM),
                                Text(
                                  'ข้อมูลร้าน',
                                  style: AppleTheme.title3.copyWith(
                                    color: AppleTheme.label,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: AppleTheme.spacingL),
                            _buildInfoRow(
                              Icons.calendar_today_rounded,
                              'สร้างเมื่อ',
                              _formatDate(restaurant.createdAt),
                              AppleTheme.systemBlue,
                            ),
                            const SizedBox(height: AppleTheme.spacingL),
                            _buildInfoRow(
                              Icons.person_rounded,
                              'เจ้าของร้าน',
                              user.displayName ?? 'ไม่ระบุ',
                              AppleTheme.systemPurple,
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingL),
                      // Action Buttons
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            await Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) =>
                                    const RestaurantEditScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.edit_rounded, size: 20),
                          label: const Text('แก้ไขโปรไฟล์ร้าน'),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppleTheme.posAccent,
                            foregroundColor: Colors.white,
                            padding: const EdgeInsets.symmetric(
                              vertical: AppleTheme.spacingM,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusM,
                              ),
                            ),
                            elevation: 0,
                          ),
                        ),
                      ),
                      const SizedBox(height: AppleTheme.spacingM),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => const SharedPostsScreen(),
                              ),
                            );
                          },
                          icon: const Icon(Icons.share_rounded, size: 20),
                          label: const Text('โพสต์ที่แชร์'),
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
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusM,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildInfoRow(IconData icon, String label, String value, Color color) {
    return Row(
      children: [
        Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color.withOpacity(0.15),
            borderRadius: BorderRadius.circular(AppleTheme.radiusM),
          ),
          child: Icon(icon, size: 22, color: color),
        ),
        const SizedBox(width: AppleTheme.spacingM),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: AppleTheme.caption1.copyWith(
                  color: AppleTheme.secondaryLabel,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const SizedBox(height: 4),
              Text(
                value,
                style: AppleTheme.body.copyWith(
                  color: AppleTheme.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  String _formatDate(DateTime date) {
    final months = [
      'มกราคม',
      'กุมภาพันธ์',
      'มีนาคม',
      'เมษายน',
      'พฤษภาคม',
      'มิถุนายน',
      'กรกฎาคม',
      'สิงหาคม',
      'กันยายน',
      'ตุลาคม',
      'พฤศจิกายน',
      'ธันวาคม',
    ];
    return '${date.day} ${months[date.month - 1]} ${date.year + 543}';
  }
}
