import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../../models/menu_model.dart';
import '../../../providers/cart_provider.dart';
import '../../../providers/auth_provider.dart';
import '../../../services/database_service.dart';
import '../../../services/cache_service.dart';
import '../../../theme/apple_theme.dart';
import '../../../widgets/blur_app_bar.dart';
import '../../../widgets/apple_card.dart';
import '../../../widgets/ios_category_chip.dart';
import '../../../utils/device_performance.dart';
import 'pos_cart_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  String? _selectedCategory;
  List<MenuModel>? _cachedMenus;
  final TextEditingController _searchController = TextEditingController();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');

  // Memoization cache for menu organization
  List<MenuModel>? _lastMenus;
  Map<String, List<MenuModel>>? _cachedMenusByCategory;
  List<String>? _cachedCategories;

  @override
  void initState() {
    super.initState();
    _prefetchMenus();
    _searchController.addListener(_onSearchChanged);
  }

  void _onSearchChanged() {
    final newQuery = _searchController.text;
    if (_searchQueryNotifier.value != newQuery) {
      _searchQueryNotifier.value = newQuery;
    }
  }

  @override
  void dispose() {
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchQueryNotifier.dispose();
    super.dispose();
  }

  /// Pre-fetch menus from cache first, then update from server
  Future<void> _prefetchMenus() async {
    try {
      final authProvider = Provider.of<AuthProvider>(context, listen: false);
      final user = authProvider.user;
      if (user?.restaurantId == null) return;

      final restaurantId = user!.restaurantId!;

      // โหลดจาก cache ก่อน
      final cachedMenus = await CacheService().getCachedMenus(
        restaurantId,
      );
      if (cachedMenus.isNotEmpty && mounted) {
        setState(() {
          _cachedMenus = cachedMenus;
        });
      }

      // โหลดจาก server และ update cache
      final menus = await DatabaseService().getMenusByRestaurant(
        restaurantId,
      );
      if (menus.isNotEmpty) {
        await CacheService().cacheMenus(restaurantId, menus);
        if (mounted) {
          setState(() {
            _cachedMenus = menus;
          });
        }
      }
    } catch (e) {
      debugPrint('Error prefetching menus: $e');
    }
  }

  Map<String, List<MenuModel>> _organizeMenusByCategory(List<MenuModel> menus) {
    final availableMenus = menus.where((m) => m.isAvailable).toList();
    final Map<String, List<MenuModel>> organized = {};
    final Set<String> categories = {'ทั้งหมด'};

    for (var menu in availableMenus) {
      final category = menu.category?.trim() ?? 'อื่นๆ';
      categories.add(category);
      if (!organized.containsKey(category)) {
        organized[category] = [];
      }
      organized[category]!.add(menu);
    }

    return organized;
  }

  List<String> _getCategories(Map<String, List<MenuModel>> menusByCategory) {
    final Set<String> categories = {'ทั้งหมด'};
    categories.addAll(menusByCategory.keys);
    return categories.toList()..sort();
  }

  /// Filter menus based on search query
  List<MenuModel> _filterMenusBySearch(List<MenuModel> menus, String query) {
    if (query.trim().isEmpty) return menus;

    final lowerQuery = query.toLowerCase().trim();
    return menus.where((menu) {
      final nameMatch = menu.name.toLowerCase().contains(lowerQuery);
      final descriptionMatch =
          menu.description?.toLowerCase().contains(lowerQuery) ?? false;
      final categoryMatch =
          menu.category?.toLowerCase().contains(lowerQuery) ?? false;
      return nameMatch || descriptionMatch || categoryMatch;
    }).toList();
  }

  void _showAddToCartDialog(BuildContext context, MenuModel menu) {
    final quantityController = TextEditingController(text: '1');
    final notesController = TextEditingController();
    final cartProvider = Provider.of<CartProvider>(context, listen: false);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: AppleTheme.instagramWhite,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(AppleTheme.radiusXL),
            topRight: Radius.circular(AppleTheme.radiusXL),
          ),
        ),
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppleTheme.spacingL),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Handle bar
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppleTheme.spacingL),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiaryLabel,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),

              // Menu name
              Text(
                menu.name,
                style: AppleTheme.title2.copyWith(
                  color: AppleTheme.label,
                  fontWeight: FontWeight.w700,
                ),
              ),

              const SizedBox(height: AppleTheme.spacingXS),

              // Price
              Text(
                '${menu.price.toStringAsFixed(0)} บาท',
                style: AppleTheme.headline.copyWith(
                  color: AppleTheme.secondaryLabel,
                ),
              ),

              const SizedBox(height: AppleTheme.spacingXL),

              // Quantity
              Text(
                'จำนวน',
                style: AppleTheme.subheadline.copyWith(
                  color: AppleTheme.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppleTheme.spacingS),
              TextField(
                controller: quantityController,
                decoration: InputDecoration(
                  hintText: '1',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                keyboardType: TextInputType.number,
                style: AppleTheme.body,
              ),

              const SizedBox(height: AppleTheme.spacingL),

              // Notes
              Text(
                'หมายเหตุ (ไม่บังคับ)',
                style: AppleTheme.subheadline.copyWith(
                  color: AppleTheme.label,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: AppleTheme.spacingS),
              TextField(
                controller: notesController,
                decoration: InputDecoration(
                  hintText: 'เช่น ไม่ใส่ผัก',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                ),
                maxLines: 2,
                style: AppleTheme.body,
              ),

              const SizedBox(height: AppleTheme.spacingXL),

              // Add button with animation
              _AnimatedAddButton(
                onPressed: () {
                  final quantity = int.tryParse(quantityController.text) ?? 1;
                  if (quantity > 0) {
                    // Close dialog first with animation
                    Navigator.of(context).pop();
                    
                    // Add to cart
                    cartProvider.addItem(
                      menu,
                      quantity: quantity,
                      notes: notesController.text.trim().isEmpty
                          ? null
                          : notesController.text.trim(),
                    );
                    
                    // Show animated snackbar with bounce effect
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: TweenAnimationBuilder<double>(
                          tween: Tween(begin: 0.0, end: 1.0),
                          duration: const Duration(milliseconds: 400),
                          curve: Curves.elasticOut,
                          builder: (context, value, child) {
                            return Transform.scale(
                              scale: value,
                              child: Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  const Icon(
                                    Icons.check_circle,
                                    color: Colors.white,
                                    size: 20,
                                  ),
                                  const SizedBox(width: AppleTheme.spacingS),
                                  const Text('เพิ่มลงตะกร้าแล้ว'),
                                ],
                              ),
                            );
                          },
                        ),
                        backgroundColor: AppleTheme.systemGreen,
                        behavior: SnackBarBehavior.floating,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                        ),
                        duration: const Duration(seconds: 2),
                      ),
                    );
                  }
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    // ตรวจสอบว่า login แล้วหรือไม่
    if (user == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'POS หน้าร้าน'),
        body: Center(
          child: AppleCard(
            padding: const EdgeInsets.all(AppleTheme.spacingXL),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.lock_outline,
                  size: 64,
                  color: AppleTheme.tertiaryLabel,
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Text(
                  'กรุณาเข้าสู่ระบบก่อน',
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

    if (user.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'POS หน้าร้าน'),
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
        title: 'POS หน้าร้าน',
        actions: [
          Selector<CartProvider, int>(
            selector: (_, cart) => cart.totalItems,
            builder: (context, totalItems, _) {
              if (totalItems == 0) return const SizedBox.shrink();
              return Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    icon: const Icon(Icons.shopping_bag_outlined),
                    onPressed: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const PosCartScreen(),
                        ),
                      );
                    },
                  ),
                  Positioned(
                    right: 8,
                    top: 8,
                    child: Container(
                      padding: const EdgeInsets.all(4),
                      decoration: const BoxDecoration(
                        color: AppleTheme.systemRed,
                        shape: BoxShape.circle,
                      ),
                      constraints: const BoxConstraints(
                        minWidth: 18,
                        minHeight: 18,
                      ),
                      child: Center(
                        child: Text(
                          totalItems > 99 ? '99+' : '$totalItems',
                          style: AppleTheme.caption2.copyWith(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<MenuModel>>(
        stream: DatabaseService().getMenusByRestaurantStream(
          user.restaurantId!,
        ),
        initialData: _cachedMenus,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting &&
              _cachedMenus == null) {
            return Center(
              child: CircularProgressIndicator(color: AppleTheme.posAccent),
            );
          }

          if (snapshot.hasError) {
            if (_cachedMenus != null && _cachedMenus!.isNotEmpty) {
              // ใช้ cached data แทน
            } else {
              return Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.error_outline,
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
                  ],
                ),
              );
            }
          }

          final menus = snapshot.data ?? _cachedMenus ?? [];

          // Update cache when new data arrives
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            CacheService().cacheMenus(user.restaurantId!, snapshot.data!);
          }

          // Memoize menu organization
          if (_lastMenus != menus) {
            _cachedMenusByCategory = _organizeMenusByCategory(menus);
            _cachedCategories = _getCategories(_cachedMenusByCategory!);
            _lastMenus = menus;
          }

          final menusByCategory = _cachedMenusByCategory ?? {};
          final categories = _cachedCategories ?? ['ทั้งหมด'];

          // Update selected category if needed
          String selectedCategory = _selectedCategory ?? 'ทั้งหมด';
          if (!categories.contains(selectedCategory)) {
            selectedCategory = 'ทั้งหมด';
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted) {
                setState(() {
                  _selectedCategory = selectedCategory;
                });
              }
            });
          }

          if (menusByCategory.isEmpty) {
            return const Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.restaurant_menu_outlined,
                    size: 64,
                    color: AppleTheme.tertiaryLabel,
                  ),
                  SizedBox(height: AppleTheme.spacingM),
                  Text('ยังไม่มีเมนู', style: AppleTheme.headline),
                ],
              ),
            );
          }

          // Get menus to display based on selected category
          List<MenuModel> menusToShow = selectedCategory == 'ทั้งหมด'
              ? menusByCategory.values.expand((list) => list).toList()
              : menusByCategory[selectedCategory] ?? [];

          return Column(
            children: [
              // Search Bar
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: AppleTheme.spacingM,
                  vertical: AppleTheme.spacingS,
                ),
                child: Container(
                  constraints: const BoxConstraints(minHeight: 56),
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
                  child: ValueListenableBuilder<String>(
                    valueListenable: _searchQueryNotifier,
                    builder: (context, searchQuery, _) {
                      return TextField(
                        controller: _searchController,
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
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
                            borderSide: BorderSide(
                              color: AppleTheme.instagramBorder.withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
                            borderSide: BorderSide(
                              color: AppleTheme.instagramBorder.withOpacity(0.5),
                              width: 1.5,
                            ),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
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
                      );
                    },
                  ),
                ),
              ),

              // Category Filter
              ValueListenableBuilder<String>(
                valueListenable: _searchQueryNotifier,
                builder: (context, searchQuery, _) {
                  if (categories.length > 1 && searchQuery.isEmpty) {
                    return Container(
                      height: 56,
                      padding: const EdgeInsets.symmetric(
                        vertical: AppleTheme.spacingS,
                      ),
                      child: ListView.builder(
                        scrollDirection: Axis.horizontal,
                        physics: DevicePerformance.getScrollPhysics(context),
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                        ),
                        itemCount: categories.length,
                        itemBuilder: (context, index) {
                          final category = categories[index];
                          final isSelected = selectedCategory == category;
                          return Padding(
                            padding: const EdgeInsets.only(
                              right: AppleTheme.spacingS,
                            ),
                            child: IOSCategoryChip(
                              label: category,
                              isSelected: isSelected,
                              onTap: () {
                                if (mounted) {
                                  setState(() {
                                    _selectedCategory = category;
                                  });
                                }
                              },
                            ),
                          );
                        },
                      ),
                    );
                  }
                  return const SizedBox.shrink();
                },
              ),

              // Menu Grid
              Expanded(
                child: ValueListenableBuilder<String>(
                  valueListenable: _searchQueryNotifier,
                  builder: (context, searchQuery, _) {
                    // Apply search filter if there's a search query
                    List<MenuModel> finalMenusToShow = menusToShow;
                    if (searchQuery.isNotEmpty) {
                      finalMenusToShow = _filterMenusBySearch(
                        menusToShow,
                        searchQuery,
                      );
                    }

                    return finalMenusToShow.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(
                                  Icons.restaurant_menu_outlined,
                                  size: 64,
                                  color: AppleTheme.tertiaryLabel,
                                ),
                                const SizedBox(height: AppleTheme.spacingM),
                                Text(
                                  searchQuery.isNotEmpty
                                      ? 'ไม่พบเมนูที่ค้นหา "$searchQuery"'
                                      : selectedCategory == 'ทั้งหมด'
                                          ? 'ยังไม่มีเมนู'
                                          : 'ไม่มีเมนูในหมวดหมู่ $selectedCategory',
                                  style: AppleTheme.headline.copyWith(
                                    color: AppleTheme.secondaryLabel,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ],
                            ),
                          )
                        : GridView.builder(
                            padding: const EdgeInsets.all(AppleTheme.spacingM),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                              crossAxisCount: 2,
                              crossAxisSpacing: AppleTheme.spacingM,
                              mainAxisSpacing: AppleTheme.spacingM,
                              childAspectRatio: 0.75,
                            ),
                            itemCount: finalMenusToShow.length,
                            itemBuilder: (context, index) {
                              final menu = finalMenusToShow[index];
                              return AppleCard(
                                onTap: () {
                                  _showAddToCartDialog(context, menu);
                                },
                                padding: const EdgeInsets.all(AppleTheme.spacingM),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    // Menu image placeholder
                                    Expanded(
                                      child: Container(
                                        width: double.infinity,
                                        decoration: BoxDecoration(
                                          color: AppleTheme.tertiarySystemBackground,
                                          borderRadius: BorderRadius.circular(
                                            AppleTheme.radiusM,
                                          ),
                                        ),
                                        child: menu.imageUrl != null &&
                                                menu.imageUrl!.isNotEmpty
                                            ? ClipRRect(
                                                borderRadius: BorderRadius.circular(
                                                  AppleTheme.radiusM,
                                                ),
                                                child: Image.network(
                                                  menu.imageUrl!,
                                                  fit: BoxFit.cover,
                                                  errorBuilder:
                                                      (context, error, stackTrace) {
                                                    return Icon(
                                                      Icons.restaurant_menu,
                                                      color: AppleTheme.tertiaryLabel,
                                                      size: 32,
                                                    );
                                                  },
                                                ),
                                              )
                                            : Icon(
                                                Icons.restaurant_menu,
                                                color: AppleTheme.tertiaryLabel,
                                                size: 32,
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: AppleTheme.spacingS),
                                    Text(
                                      menu.name,
                                      style: AppleTheme.headline.copyWith(
                                        color: AppleTheme.label,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: AppleTheme.spacingXS),
                                    Text(
                                      '${menu.price.toStringAsFixed(0)} บาท',
                                      style: AppleTheme.subheadline.copyWith(
                                        color: AppleTheme.posAccent,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
                                ),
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
      // Bottom Cart Bar
      bottomNavigationBar: Selector<
          CartProvider,
          ({bool isEmpty, int totalItems, double totalPrice})>(
        selector: (_, cart) => (
          isEmpty: cart.isEmpty,
          totalItems: cart.totalItems,
          totalPrice: cart.totalPrice,
        ),
        builder: (context, cartData, _) {
          if (cartData.isEmpty) return const SizedBox.shrink();
          return Container(
            decoration: BoxDecoration(
              color: AppleTheme.blurBackground.withOpacity(0.95),
              border: Border(
                top: BorderSide(
                  color: AppleTheme.posAccentLight.withOpacity(0.3),
                  width: 0.5,
                ),
              ),
            ),
            child: GestureDetector(
              onTap: () {
                Navigator.of(context).push(
                  MaterialPageRoute(
                    builder: (context) => const PosCartScreen(),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                  vertical: AppleTheme.spacingM,
                  horizontal: AppleTheme.spacingL,
                ),
                decoration: BoxDecoration(
                  color: AppleTheme.posAccent,
                  borderRadius: BorderRadius.circular(AppleTheme.radiusL),
                ),
                margin: const EdgeInsets.all(AppleTheme.spacingM),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Icon(
                      Icons.shopping_bag_outlined,
                      color: Colors.white,
                      size: 20,
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    Text(
                      'ตะกร้า (${cartData.totalItems})',
                      style: AppleTheme.headline.copyWith(
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    Text(
                      '${cartData.totalPrice.toStringAsFixed(0)} บาท',
                      style: AppleTheme.subheadline.copyWith(
                        color: Colors.white.withOpacity(0.9),
                        fontWeight: FontWeight.w400,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// Animated button with scale animation
class _AnimatedAddButton extends StatefulWidget {
  final VoidCallback onPressed;

  const _AnimatedAddButton({required this.onPressed});

  @override
  State<_AnimatedAddButton> createState() => _AnimatedAddButtonState();
}

class _AnimatedAddButtonState extends State<_AnimatedAddButton>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _scaleAnimation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
    );
    _scaleAnimation = Tween<double>(begin: 1.0, end: 0.95).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleTap() {
    // Animate button press with smooth bounce
    _controller.forward().then((_) {
      _controller.reverse();
    });
    // Call callback after a short delay for better UX
    Future.delayed(const Duration(milliseconds: 100), () {
      widget.onPressed();
    });
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: double.infinity,
      child: AnimatedBuilder(
        animation: _scaleAnimation,
        builder: (context, child) {
          return Transform.scale(
            scale: _scaleAnimation.value,
            child: ElevatedButton(
              onPressed: _handleTap,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppleTheme.posAccent,
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(
                  vertical: AppleTheme.spacingM,
                ),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                ),
                elevation: _scaleAnimation.value < 1.0 ? 2 : 4,
              ),
              child: Text(
                'เพิ่มลงตะกร้า',
                style: AppleTheme.headline.copyWith(
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

