import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../services/menu_sales_service.dart';
import '../../models/menu_model.dart';
import '../../theme/apple_theme.dart';
import '../../utils/device_performance.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import 'create_menu_screen.dart';
import 'edit_menu_screen.dart';

class MenusScreen extends StatefulWidget {
  const MenusScreen({super.key});

  @override
  State<MenusScreen> createState() => _MenusScreenState();
}

class _MenusScreenState extends State<MenusScreen> {
  String? _selectedCategory;
  final MenuSalesService _menuSalesService = MenuSalesService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');

  // Memoization cache for categories and filtering
  List<MenuModel>? _lastMenus;
  List<String>? _cachedCategories;
  List<MenuModel>? _cachedFilteredMenus;

  @override
  void initState() {
    super.initState();
    // Use listener with ValueNotifier to prevent keyboard dismiss
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final newQuery = _searchController.text;
    // Update ValueNotifier without setState to prevent keyboard dismiss
    if (_searchQueryNotifier.value != newQuery) {
      _searchQueryNotifier.value = newQuery;
    }
  }

  @override
  void dispose() {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;
    if (user?.restaurantId != null) {
      _menuSalesService.dispose(user!.restaurantId!);
    }
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchQueryNotifier.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context, listen: false);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'จัดการเมนู'),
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
      appBar: BlurAppBar(
        title: 'จัดการเมนู',
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'เพิ่มเมนูใหม่',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const CreateMenuScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<MenuModel>>(
        stream: DatabaseService().getMenusByRestaurantStream(
          user!.restaurantId!,
        ),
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
            );
          }

          final menus = snapshot.data ?? [];

          // Memoize categories - only recompute if menus changed
          if (_lastMenus != menus) {
            _cachedCategories =
                menus
                    .where((m) => m.category != null && m.category!.isNotEmpty)
                    .map((m) => m.category!)
                    .toSet()
                    .toList()
                  ..sort();
            _lastMenus = menus;
          }

          final categories = _cachedCategories ?? [];

          // Memoize filtered menus - only recompute if menus or filter changed
          if (_lastMenus != menus || _cachedFilteredMenus == null) {
            _cachedFilteredMenus = _selectedCategory == null
                ? menus
                : menus.where((m) => m.category == _selectedCategory).toList();
          }

          List<MenuModel> filteredMenus = _cachedFilteredMenus ?? [];

          if (menus.isEmpty) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXXXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      size: 64,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      'ยังไม่มีเมนู',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                    const SizedBox(height: AppleTheme.spacingXL),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const CreateMenuScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('เพิ่มเมนูใหม่'),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: AppleTheme.posAccent,
                        foregroundColor: Colors.white,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingXL,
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
                  ],
                ),
              ),
            );
          }

          return Column(
            children: [
              // Category Filter
              // Hide category filter when searching
              ValueListenableBuilder<String>(
                valueListenable: _searchQueryNotifier,
                builder: (context, searchQuery, _) {
                  if (categories.isNotEmpty && searchQuery.isEmpty) {
                    return Container(
                      height: 50,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppleTheme.spacingS,
                      ),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        // Optimize for high refresh rate (120Hz)
                        physics: DevicePerformance.getScrollPhysics(context),
                        padding: EdgeInsets.symmetric(
                          horizontal: kIsWeb && MediaQuery.of(context).size.width < 600
                              ? 12.0
                              : AppleTheme.spacingM,
                        ),
                        itemCount: categories.length + 1,
                        itemBuilder: (context, index) {
                          if (index == 0) {
                            return Padding(
                              padding: const EdgeInsets.only(
                                right: AppleTheme.spacingS,
                              ),
                              child: FilterChip(
                                label: const Text('ทั้งหมด'),
                                selected: _selectedCategory == null,
                                onSelected: (selected) {
                                  setState(() {
                                    _selectedCategory = null;
                                    _cachedFilteredMenus = null; // Invalidate cache
                                  });
                                },
                                selectedColor: AppleTheme.posAccent,
                                labelStyle: TextStyle(
                                  color: _selectedCategory == null
                                      ? Colors.white
                                      : AppleTheme.label,
                                  fontWeight: FontWeight.w600,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppleTheme.radiusL,
                                  ),
                                ),
                              ),
                            );
                          }
                          final category = categories[index - 1];
                          return Padding(
                            padding: const EdgeInsets.only(
                              right: AppleTheme.spacingS,
                            ),
                            child: FilterChip(
                              label: Text(category),
                              selected: _selectedCategory == category,
                              onSelected: (selected) {
                                setState(() {
                                  _selectedCategory = selected ? category : null;
                                  _cachedFilteredMenus = null; // Invalidate cache
                                });
                              },
                              selectedColor: AppleTheme.posAccent,
                              labelStyle: TextStyle(
                                color: _selectedCategory == category
                                    ? Colors.white
                                    : AppleTheme.label,
                                fontWeight: FontWeight.w600,
                              ),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(
                                  AppleTheme.radiusL,
                                ),
                              ),
                            ),
                          );
                        },
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),

              // Search Bar (works on both app and web mobile) - Orange Theme
              // Place search bar below filter
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: kIsWeb && MediaQuery.of(context).size.width < 600
                      ? 12.0
                      : AppleTheme.spacingM,
                  vertical: AppleTheme.spacingS,
                ),
                child: ValueListenableBuilder<String>(
                  valueListenable: _searchQueryNotifier,
                  builder: (context, searchQuery, _) {
                    return Container(
                      constraints: const BoxConstraints(
                        minHeight: 56,
                      ),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [
                            AppleTheme.posAccentLight,
                            AppleTheme.instagramBackground,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                        boxShadow: [
                          BoxShadow(
                            color: AppleTheme.posAccent.withOpacity(0.2),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: TextField(
                        key: const ValueKey('search_field'),
                        controller: _searchController,
                        focusNode: _searchFocusNode,
                        decoration: InputDecoration(
                        hintText: 'ค้นหาเมนู...',
                        hintStyle: AppleTheme.body.copyWith(
                          color: AppleTheme.posAccentDark.withOpacity(0.6),
                        ),
                        prefixIcon: Icon(
                          Icons.search_rounded,
                          color: AppleTheme.posAccent,
                          size: 24,
                        ),
                        suffixIcon: searchQuery.isNotEmpty
                            ? IconButton(
                                icon: Icon(
                                  Icons.clear_rounded,
                                  color: AppleTheme.posAccent,
                                  size: 20,
                                ),
                                onPressed: () {
                                  _searchController.clear();
                                  _searchQueryNotifier.value = '';
                                },
                              )
                            : null,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                          borderSide: BorderSide(
                            color: AppleTheme.instagramBorder.withOpacity(0.5),
                            width: 1.5,
                          ),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                          borderSide: BorderSide(
                            color: AppleTheme.instagramBorder.withOpacity(0.5),
                            width: 1.5,
                          ),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                          borderSide: BorderSide(
                            color: AppleTheme.posAccent,
                            width: 2.5,
                          ),
                        ),
                          filled: true,
                          fillColor: Colors.white.withOpacity(0.7),
                          contentPadding: const EdgeInsets.symmetric(
                            horizontal: AppleTheme.spacingM,
                            vertical: AppleTheme.spacingM,
                          ),
                        ),
                        style: AppleTheme.body.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w500,
                        ),
                        textInputAction: TextInputAction.search,
                        // onChanged is handled by _searchController listener to prevent keyboard dismiss
                        onSubmitted: (value) {
                          // Keep focus after submit
                          _searchFocusNode.requestFocus();
                        },
                      ),
                    );
                  },
                ),
              ),

              // Menu List with Top Selling Ranks
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: _searchQueryNotifier,
                  builder: (context, searchQuery, _) {
                    return StreamBuilder<List<MenuSaleRank>>(
                      stream: user.restaurantId != null
                          ? _menuSalesService.getTopSellingMenus(
                              user.restaurantId!,
                              limit: 100, // Get all ranks for display
                            )
                          : Stream.value(<MenuSaleRank>[]),
                      builder: (context, salesSnapshot) {
                        // Create a map of menuId -> rank (1-based)
                        final rankMap = <String, int>{};
                        if (salesSnapshot.hasData && salesSnapshot.data != null) {
                          for (var i = 0; i < salesSnapshot.data!.length; i++) {
                            rankMap[salesSnapshot.data![i].menuId] = i + 1;
                          }
                        }

                        // Apply search filter if there's a search query
                        List<MenuModel> finalFilteredMenus = filteredMenus;
                        if (searchQuery.isNotEmpty) {
                          finalFilteredMenus = _filterMenusBySearch(filteredMenus, searchQuery);
                        }

                        if (finalFilteredMenus.isEmpty) {
                          return Center(
                            child: AppleCard(
                              padding: const EdgeInsets.all(AppleTheme.spacingXXXL),
                              child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Icon(
                                    searchQuery.isNotEmpty
                                        ? Icons.search_off_rounded
                                        : Icons.restaurant_menu_rounded,
                                    size: 64,
                                    color: AppleTheme.tertiaryLabel,
                                  ),
                                  const SizedBox(height: AppleTheme.spacingM),
                                  Text(
                                    searchQuery.isNotEmpty
                                        ? 'ไม่พบเมนูที่ค้นหา "$searchQuery"'
                                        : 'ยังไม่มีเมนู',
                                    style: AppleTheme.headline.copyWith(
                                      color: AppleTheme.secondaryLabel,
                                    ),
                                    textAlign: TextAlign.center,
                                  ),
                                ],
                              ),
                            ),
                          );
                        }

                        return ListView.builder(
                          // Optimize for high refresh rate (120Hz)
                          cacheExtent: DevicePerformance.getCacheExtent(context),
                          physics: DevicePerformance.getScrollPhysics(context),
                          padding: EdgeInsets.all(
                            kIsWeb && MediaQuery.of(context).size.width < 600
                                ? 12.0
                                : AppleTheme.spacingM,
                          ),
                          itemCount: finalFilteredMenus.length,
                          itemBuilder: (context, index) {
                            final menu = finalFilteredMenus[index];
                            final rank = rankMap[menu.id] ?? 0;
                            return RepaintBoundary(
                              child: _buildMenuCard(
                                context,
                                menu,
                                rank > 0 ? rank : null,
                              ),
                            );
                          },
                        );
                      },
                    );
                  },
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildMenuCard(BuildContext context, MenuModel menu, int? rank) {
    return Stack(
      children: [
        AppleCard(
          margin: const EdgeInsets.only(bottom: AppleTheme.spacingM),
          padding: const EdgeInsets.all(AppleTheme.spacingM),
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (context) => EditMenuScreen(menu: menu),
              ),
            );
          },
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image
              ClipRRect(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                child: menu.imageUrl != null && menu.imageUrl!.isNotEmpty
                    ? CachedNetworkImage(
                        imageUrl: menu.imageUrl!,
                        width: 80,
                        height: 80,
                        fit: BoxFit.cover,
                        memCacheWidth: 160,
                        memCacheHeight: 160,
                        maxWidthDiskCache: 320,
                        maxHeightDiskCache: 320,
                        placeholder: (context, url) => Container(
                          width: 80,
                          height: 80,
                          color: AppleTheme.tertiarySystemBackground,
                          child: const Center(
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                        errorWidget: (context, url, error) => Container(
                          width: 80,
                          height: 80,
                          color: AppleTheme.tertiarySystemBackground,
                          child: Icon(
                            Icons.restaurant_rounded,
                            size: 32,
                            color: AppleTheme.tertiaryLabel,
                          ),
                        ),
                      )
                    : Container(
                        width: 80,
                        height: 80,
                        decoration: BoxDecoration(
                          color: AppleTheme.posAccent.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                        child: Icon(
                          Icons.restaurant_rounded,
                          size: 32,
                          color: AppleTheme.posAccent,
                        ),
                      ),
              ),
              const SizedBox(width: AppleTheme.spacingM),
              // Content
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            menu.name,
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w700,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        if (!menu.isAvailable)
                          Container(
                            margin: const EdgeInsets.only(
                              left: AppleTheme.spacingS,
                            ),
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppleTheme.spacingS,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: AppleTheme.systemRed.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusS,
                              ),
                            ),
                            child: Text(
                              'หมด',
                              style: AppleTheme.caption1.copyWith(
                                color: AppleTheme.systemRed,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                    if (menu.description != null &&
                        menu.description!.isNotEmpty) ...[
                      const SizedBox(height: AppleTheme.spacingXS),
                      Text(
                        menu.description!,
                        style: AppleTheme.subheadline.copyWith(
                          color: AppleTheme.secondaryLabel,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    const SizedBox(height: AppleTheme.spacingS),
                    Wrap(
                      spacing: AppleTheme.spacingS,
                      runSpacing: AppleTheme.spacingXS,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: AppleTheme.spacingM,
                            vertical: AppleTheme.spacingXS,
                          ),
                          decoration: BoxDecoration(
                            color: AppleTheme.posAccent,
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
                          ),
                          child: Text(
                            '฿${menu.price.toStringAsFixed(0)}',
                            style: AppleTheme.headline.copyWith(
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                              fontSize: 16,
                            ),
                          ),
                        ),
                        if (menu.category != null && menu.category!.isNotEmpty)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppleTheme.spacingM,
                              vertical: AppleTheme.spacingXS,
                            ),
                            decoration: BoxDecoration(
                              color: AppleTheme.tertiarySystemBackground,
                              borderRadius: BorderRadius.circular(
                                AppleTheme.radiusL,
                              ),
                            ),
                            child: Text(
                              menu.category!,
                              style: AppleTheme.caption1.copyWith(
                                color: AppleTheme.secondaryLabel,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
              // Actions
              Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  IconButton(
                    icon: Icon(
                      menu.isAvailable
                          ? Icons.check_circle_rounded
                          : Icons.cancel_rounded,
                      color: menu.isAvailable
                          ? AppleTheme.systemGreen
                          : AppleTheme.systemRed,
                    ),
                    onPressed: () {
                      _toggleMenuAvailability(context, menu);
                    },
                  ),
                  IconButton(
                    icon: const Icon(Icons.delete_outline_rounded),
                    color: AppleTheme.systemRed,
                    onPressed: () {
                      _deleteMenu(context, menu.id);
                    },
                  ),
                ],
              ),
            ],
          ),
        ),
        // 🔥 Rank Badge สำหรับเมนูแนะนำ (Top 5) - มุมบนซ้าย (ไม่ทับกับไอคอนทางขวา)
        if (rank != null && rank > 0 && rank <= 5)
          Positioned(
            top: 8,
            left: 8,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.orange.shade400, Colors.red.shade500],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.orange.withOpacity(0.4),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('🔥', style: TextStyle(fontSize: 14)),
                  const SizedBox(width: 4),
                  Text(
                    '$rank',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _toggleMenuAvailability(
    BuildContext context,
    MenuModel menu,
  ) async {
    try {
      final updatedMenu = MenuModel(
        id: menu.id,
        restaurantId: menu.restaurantId,
        name: menu.name,
        description: menu.description,
        price: menu.price,
        imageUrl: menu.imageUrl,
        category: menu.category,
        isAvailable: !menu.isAvailable,
        createdAt: menu.createdAt,
      );
      await DatabaseService().updateMenu(updatedMenu);
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              menu.isAvailable ? 'ปิดการขายเมนูแล้ว' : 'เปิดการขายเมนูแล้ว',
            ),
            duration: const Duration(seconds: 1),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('เกิดข้อผิดพลาด: $e'),
            backgroundColor: AppleTheme.systemRed,
            duration: const Duration(seconds: 3),
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
          ),
        );
      }
    }
  }

  Future<void> _deleteMenu(BuildContext context, String menuId) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: AppleTheme.instagramWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusL),
        ),
        title: Text(
          'ยืนยันการลบ',
          style: AppleTheme.headline.copyWith(color: AppleTheme.label),
        ),
        content: Text(
          'คุณต้องการลบเมนูนี้หรือไม่?',
          style: AppleTheme.body.copyWith(color: AppleTheme.secondaryLabel),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: Text(
              'ยกเลิก',
              style: TextStyle(color: AppleTheme.secondaryLabel),
            ),
          ),
          TextButton(
            onPressed: () => Navigator.of(context).pop(true),
            style: TextButton.styleFrom(foregroundColor: AppleTheme.systemRed),
            child: const Text('ลบ'),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        await DatabaseService().deleteMenu(menuId);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('ลบเมนูสำเร็จ'),
              backgroundColor: AppleTheme.systemGreen,
              duration: const Duration(seconds: 1),
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
            ),
          );
        }
      } catch (e) {
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('เกิดข้อผิดพลาด: $e'),
              backgroundColor: AppleTheme.systemRed,
              duration: const Duration(seconds: 3),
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

  /// Filter menus based on search query (supports Thai and English)
  List<MenuModel> _filterMenusBySearch(
    List<MenuModel> menus,
    String query,
  ) {
    if (query.trim().isEmpty) return menus;

    final lowerQuery = query.toLowerCase().trim();
    return menus.where((menu) {
      // Search in name
      final nameMatch = menu.name.toLowerCase().contains(lowerQuery);
      // Search in description
      final descriptionMatch =
          menu.description?.toLowerCase().contains(lowerQuery) ?? false;
      // Search in category
      final categoryMatch =
          menu.category?.toLowerCase().contains(lowerQuery) ?? false;
      return nameMatch || descriptionMatch || categoryMatch;
    }).toList();
  }
}
