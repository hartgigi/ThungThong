import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/post_model.dart';
import '../../models/user_model.dart';
import '../../utils/thai_provinces.dart';
import '../../utils/device_performance.dart';
import '../../widgets/blur_app_bar.dart';
import '../../theme/apple_theme.dart';
import 'create_post_screen.dart';
import 'post_card.dart';
import 'notifications_screen.dart';

class FeedScreen extends StatefulWidget {
  const FeedScreen({super.key});

  @override
  State<FeedScreen> createState() => _FeedScreenState();
}

class _FeedScreenState extends State<FeedScreen> {
  String? _selectedProvince;
  bool _showNearbyOnly = false;

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    final isCustomer = user?.role == UserRole.customer;

    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(
        title: 'Feed',
        actions: [
          _buildNotificationIcon(context, user?.uid ?? ''),
          if (isCustomer && _selectedProvince != null)
            IconButton(
              icon: const Icon(Icons.clear),
              tooltip: 'ล้างตัวกรอง',
              padding: EdgeInsets.zero, // ลด padding เพื่อไม่ให้ซ้อนทับ
              constraints: const BoxConstraints(), // ใช้ constraints เริ่มต้น
              onPressed: () {
                setState(() {
                  _selectedProvince = null;
                  _showNearbyOnly = false;
                });
              },
            ),
          IconButton(
            icon: const Icon(Icons.add),
            padding: EdgeInsets.zero, // ลด padding เพื่อไม่ให้ซ้อนทับ
            constraints: const BoxConstraints(), // ใช้ constraints เริ่มต้น
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const CreatePostScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // ปุ่ม "ใกล้ฉัน" สำหรับลูกค้า
          if (isCustomer)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () {
                        _showProvinceSelector(context);
                      },
                      icon: Icon(
                        _showNearbyOnly
                            ? Icons.location_on
                            : Icons.location_off,
                        color: _showNearbyOnly ? Colors.deepOrange : null,
                      ),
                      label: Text(
                        _showNearbyOnly && _selectedProvince != null
                            ? 'ใกล้ฉัน: $_selectedProvince'
                            : 'ใกล้ฉัน',
                      ),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: _showNearbyOnly
                            ? Colors.deepOrange
                            : null,
                        side: BorderSide(
                          color: _showNearbyOnly
                              ? Colors.deepOrange
                              : Colors.grey,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          // Feed List
          Expanded(
            child: StreamBuilder<List<PostModel>>(
              stream: DatabaseService().getPosts(
                province: _showNearbyOnly ? _selectedProvince : null,
              ),
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (snapshot.hasError) {
                  return Center(
                    child: Text('เกิดข้อผิดพลาด: ${snapshot.error}'),
                  );
                }

                final posts = snapshot.data ?? [];

                if (posts.isEmpty) {
                  return Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.feed, size: 64, color: Colors.grey),
                        const SizedBox(height: 16),
                        Text(
                          _showNearbyOnly && _selectedProvince != null
                              ? 'ยังไม่มีโพสต์ใน $_selectedProvince'
                              : 'ยังไม่มีโพสต์',
                        ),
                        const SizedBox(height: 16),
                        ElevatedButton(
                          onPressed: () {
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (context) => const CreatePostScreen(),
                              ),
                            );
                          },
                          child: const Text('สร้างโพสต์แรก'),
                        ),
                      ],
                    ),
                  );
                }

                // Get optimized scroll physics and cache extent for high refresh rate
                final cacheExtent = DevicePerformance.getCacheExtent(context);
                final physics = DevicePerformance.getScrollPhysics(context);
                
                return RefreshIndicator(
                  onRefresh: () async {
                    setState(() {});
                  },
                  child: ListView.builder(
                    padding: const EdgeInsets.all(16),
                    cacheExtent: cacheExtent,
                    physics: physics,
                    itemCount: posts.length,
                    itemBuilder: (context, index) {
                      return RepaintBoundary(
                        child: PostCard(post: posts[index]),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _showProvinceSelector(BuildContext context) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return Container(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'เลือกจังหวัด',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 16),
              Expanded(
                child: ListView.builder(
                  shrinkWrap: true,
                  itemCount: ThaiProvinces.provinces.length,
                  itemBuilder: (context, index) {
                    final province = ThaiProvinces.provinces[index];

                    final isSelected = _selectedProvince == province;
                    return ListTile(
                      title: Text(province),
                      leading: Radio<String>(
                        value: province,
                        groupValue: _selectedProvince,
                        onChanged: (value) {
                          setState(() {
                            _selectedProvince = value;
                            _showNearbyOnly = true;
                          });
                          Navigator.of(context).pop();
                        },
                      ),
                      selected: isSelected,
                      onTap: () {
                        setState(() {
                          _selectedProvince = province;
                          _showNearbyOnly = true;
                        });
                        Navigator.of(context).pop();
                      },
                    );
                  },
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildNotificationIcon(BuildContext context, String userId) {
    if (userId.isEmpty) {
      return const SizedBox.shrink();
    }

    return StreamBuilder<int>(
      stream: DatabaseService().getUnreadFeedNotificationCount(userId),
      builder: (context, snapshot) {
        final unreadCount = snapshot.data ?? 0;

        return Stack(
          clipBehavior: Clip.none,
          children: [
            IconButton(
              icon: const Icon(Icons.notifications),
              padding: EdgeInsets.zero, // ลด padding เพื่อไม่ให้ซ้อนทับ
              constraints: const BoxConstraints(), // ใช้ constraints เริ่มต้น
              onPressed: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const NotificationsScreen(),
                  ),
                );
              },
            ),
            if (unreadCount > 0)
              Positioned(
                right: 4, // ปรับตำแหน่งให้เหมาะสมกับ mobile
                top: 4,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(
                    color: Colors.red,
                    shape: BoxShape.circle,
                  ),
                  constraints: const BoxConstraints(
                    minWidth: 16,
                    minHeight: 16,
                  ),
                  child: Text(
                    unreadCount > 99 ? '99+' : '$unreadCount',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 9,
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
