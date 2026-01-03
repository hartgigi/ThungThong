import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:provider/provider.dart';
import '../../models/table_model.dart';
import '../../models/restaurant_model.dart';
import '../../models/menu_model.dart';
import '../../services/database_service.dart';
import '../../services/cache_service.dart';
import '../../services/menu_sales_service.dart';
import '../../providers/cart_provider.dart';
import '../../theme/apple_theme.dart';
import '../../utils/device_performance.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/instagram_menu_card.dart';
import '../../widgets/blur_bottom_bar.dart';
import '../../widgets/ios_category_chip.dart';
import 'cart_screen.dart';

class MenuViewScreen extends StatefulWidget {
  final TableModel table;
  final RestaurantModel? restaurant;

  const MenuViewScreen({super.key, required this.table, this.restaurant});

  @override
  State<MenuViewScreen> createState() => _MenuViewScreenState();
}

class _MenuViewScreenState extends State<MenuViewScreen> {
  String? _selectedCategory;
  final ScrollController _scrollController = ScrollController();
  List<MenuModel>? _cachedMenus;
  final MenuSalesService _menuSalesService = MenuSalesService();
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final ValueNotifier<String> _searchQueryNotifier = ValueNotifier<String>('');

  // Memoization cache for menu organization
  List<MenuModel>? _lastMenus;
  Map<String, List<MenuModel>>? _cachedMenusByCategory;
  List<String>? _cachedCategories;

  @override
  void initState() {
    super.initState();
    _prefetchMenus();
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
    _menuSalesService.dispose(widget.table.restaurantId);
    _scrollController.dispose();
    _searchController.removeListener(_onSearchChanged);
    _searchController.dispose();
    _searchFocusNode.dispose();
    _searchQueryNotifier.dispose();
    super.dispose();
  }

  /// Pre-fetch menus from cache first, then update from server
  Future<void> _prefetchMenus() async {
    try {
      // โหลดจาก cache ก่อน
      final cachedMenus = await CacheService().getCachedMenus(
        widget.table.restaurantId,
      );
      if (cachedMenus.isNotEmpty && mounted) {
        setState(() {
          _cachedMenus = cachedMenus;
        });
      }

      // โหลดจาก server และ update cache
      final menus = await DatabaseService().getMenusByRestaurant(
        widget.table.restaurantId,
      );
      if (menus.isNotEmpty) {
        await CacheService().cacheMenus(widget.table.restaurantId, menus);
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

  /// Filter menus based on search query (supports Thai and English)
  List<MenuModel> _filterMenusBySearch(List<MenuModel> menus, String query) {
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

              // Add button
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    final quantity = int.tryParse(quantityController.text) ?? 1;
                    if (quantity > 0) {
                      cartProvider.addItem(
                        menu,
                        quantity: quantity,
                        notes: notesController.text.trim().isEmpty
                            ? null
                            : notesController.text.trim(),
                      );
                      Navigator.of(context).pop();
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('เพิ่มลงตะกร้าแล้ว'),
                          backgroundColor: AppleTheme.systemGreen,
                          behavior: SnackBarBehavior.floating,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.all(
                              Radius.circular(AppleTheme.radiusM),
                            ),
                          ),
                        ),
                      );
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppleTheme.posAccent,
                    foregroundColor: Colors.white,
                    padding: const EdgeInsets.symmetric(
                      vertical: AppleTheme.spacingM,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                    ),
                  ),
                  child: Text(
                    'เพิ่มลงตะกร้า',
                    style: AppleTheme.headline.copyWith(
                      color: Colors.white,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppleTheme.instagramBackground,
      appBar: BlurAppBar(
        titleWidget: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              widget.restaurant?.name ?? 'ร้านอาหาร',
              style: AppleTheme.headline.copyWith(
                color: AppleTheme.label,
                fontWeight: FontWeight.w600,
              ),
            ),
            Text(
              'โต๊ะ ${widget.table.tableNumber}',
              style: AppleTheme.caption1.copyWith(
                color: AppleTheme.secondaryLabel,
              ),
            ),
          ],
        ),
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
                          builder: (context) => CartScreen(
                            table: widget.table,
                            restaurant: widget.restaurant,
                          ),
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
          const SizedBox(width: AppleTheme.spacingXS),
        ],
      ),
      body: StreamBuilder<List<MenuModel>>(
        stream: DatabaseService().getMenusByRestaurantStream(
          widget.table.restaurantId,
        ),
        initialData: _cachedMenus, // ใช้ cached menus เป็น initial data
        builder: (context, snapshot) {
          // ถ้ามี cached menus และยังไม่มี data จาก stream ให้แสดง cached data
          if (snapshot.connectionState == ConnectionState.waiting &&
              _cachedMenus != null) {
            // แสดง cached data พร้อม loading indicator
          } else if (snapshot.connectionState == ConnectionState.waiting) {
            return Center(
              child: CircularProgressIndicator(color: AppleTheme.posAccent),
            );
          }

          if (snapshot.hasError) {
            // ถ้ามี error แต่มี cached data ให้แสดง cached data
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
                    const SizedBox(height: AppleTheme.spacingXS),
                    Text(
                      '${snapshot.error}',
                      style: AppleTheme.subheadline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                      textAlign: TextAlign.center,
                    ),
                  ],
                ),
              );
            }
          }

          final menus = snapshot.data ?? _cachedMenus ?? [];

          // Update cache เมื่อมี data ใหม่
          if (snapshot.hasData && snapshot.data!.isNotEmpty) {
            CacheService().cacheMenus(
              widget.table.restaurantId,
              snapshot.data!,
            );
          }

          // Memoize menu organization - only recompute if menus changed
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

          // Stream top selling menus for real-time updates
          return Column(
            children: [
              // Search Bar (works on both app and web mobile) - Orange Theme
              Padding(
                padding: EdgeInsets.symmetric(
                  horizontal: kIsWeb && MediaQuery.of(context).size.width < 600
                      ? 12.0
                      : AppleTheme.spacingM,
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
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
                            borderSide: BorderSide(
                              color: AppleTheme.instagramBorder.withOpacity(
                                0.5,
                              ),
                              width: 1.5,
                            ),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusL,
                            ),
                            borderSide: BorderSide(
                              color: AppleTheme.instagramBorder.withOpacity(
                                0.5,
                              ),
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
                        // onChanged is handled by _searchController listener to prevent keyboard dismiss
                        onSubmitted: (value) {
                          // Keep focus after submit
                          _searchFocusNode.requestFocus();
                        },
                      );
                    },
                  ),
                ),
              ),

              // Stream top selling menus for real-time updates
              Expanded(
                child: StreamBuilder<List<MenuSaleRank>>(
                  stream: _menuSalesService.getTopSellingMenus(
                    widget.table.restaurantId,
                    limit: 5,
                  ),
                  builder: (context, salesSnapshot) {
                    debugPrint(
                      '🔥 [MenuViewScreen] Sales stream state: ${salesSnapshot.connectionState}, hasData: ${salesSnapshot.hasData}, hasError: ${salesSnapshot.hasError}',
                    );

                    if (salesSnapshot.hasError) {
                      debugPrint(
                        '⚠️ [MenuViewScreen] Sales stream error: ${salesSnapshot.error}',
                      );
                    }

                    // Create a map of menuId -> rank (1-based)
                    final rankMap = <String, int>{};
                    if (salesSnapshot.hasData && salesSnapshot.data != null) {
                      debugPrint(
                        '🔥 [MenuViewScreen] Top selling menus count: ${salesSnapshot.data!.length}',
                      );
                      for (var i = 0; i < salesSnapshot.data!.length; i++) {
                        final rank = i + 1;
                        final menuId = salesSnapshot.data![i].menuId;
                        rankMap[menuId] = rank;
                        debugPrint(
                          '   - Rank $rank: $menuId (${salesSnapshot.data![i].totalQuantity} items)',
                        );
                      }
                    } else {
                      debugPrint('⚠️ [MenuViewScreen] No sales data available');
                    }

                    return Column(
                      children: [
                        // Category Filter (Instagram-style horizontal scroll)
                        // Hide category filter when searching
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
                                  // Optimize for high refresh rate (120Hz)
                                  physics: DevicePerformance.getScrollPhysics(
                                    context,
                                  ),
                                  padding: EdgeInsets.symmetric(
                                    horizontal:
                                        kIsWeb &&
                                            MediaQuery.of(context).size.width <
                                                600
                                        ? 12.0
                                        : AppleTheme.spacingM,
                                  ),
                                  itemCount: categories.length,
                                  itemBuilder: (context, index) {
                                    final category = categories[index];
                                    final isSelected =
                                        selectedCategory == category;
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

                        // Menu Grid (Instagram feed style)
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
                                        mainAxisAlignment:
                                            MainAxisAlignment.center,
                                        children: [
                                          const Icon(
                                            Icons.restaurant_menu_outlined,
                                            size: 64,
                                            color: AppleTheme.tertiaryLabel,
                                          ),
                                          const SizedBox(
                                            height: AppleTheme.spacingM,
                                          ),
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
                                  : ListView.builder(
                                      controller: _scrollController,
                                      // Optimize for high refresh rate (120Hz)
                                      cacheExtent:
                                          DevicePerformance.getCacheExtent(
                                            context,
                                          ),
                                      physics:
                                          DevicePerformance.getScrollPhysics(
                                            context,
                                          ),
                                      padding: EdgeInsets.all(
                                        kIsWeb &&
                                                MediaQuery.of(
                                                      context,
                                                    ).size.width <
                                                    600
                                            ? 12.0 // padding สำหรับเว็บมือถือ
                                            : kIsWeb &&
                                                  MediaQuery.of(
                                                        context,
                                                      ).size.width >=
                                                      600
                                            ? 16.0 // padding สำหรับเว็บ tablet/desktop
                                            : AppleTheme.spacingM,
                                      ),
                                      itemCount: finalMenusToShow.length,
                                      itemBuilder: (context, index) {
                                        final menu = finalMenusToShow[index];
                                        final rank =
                                            rankMap[menu.id] ??
                                            0; // 0 = ไม่ติดอันดับ

                                        return RepaintBoundary(
                                          child: InstagramMenuCard(
                                            menu: menu,
                                            rank: rank > 0
                                                ? rank
                                                : null, // Pass rank only if in top 5
                                            onTap: () {
                                              _showAddToCartDialog(
                                                context,
                                                menu,
                                              );
                                            },
                                            onAddToCart: () {
                                              final cartProvider =
                                                  Provider.of<CartProvider>(
                                                    context,
                                                    listen: false,
                                                  );
                                              cartProvider.addItem(
                                                menu,
                                                quantity: 1,
                                              );
                                              ScaffoldMessenger.of(
                                                context,
                                              ).showSnackBar(
                                                const SnackBar(
                                                  content: Text(
                                                    'เพิ่มลงตะกร้าแล้ว',
                                                  ),
                                                  backgroundColor:
                                                      AppleTheme.systemGreen,
                                                  behavior:
                                                      SnackBarBehavior.floating,
                                                  shape: RoundedRectangleBorder(
                                                    borderRadius:
                                                        BorderRadius.all(
                                                          Radius.circular(
                                                            AppleTheme.radiusM,
                                                          ),
                                                        ),
                                                  ),
                                                ),
                                              );
                                            },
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
              ),
            ],
          );
        },
      ),
      // Bottom Cart Bar (Instagram-style)
      bottomNavigationBar:
          Selector<
            CartProvider,
            ({bool isEmpty, int totalItems, double totalPrice})
          >(
            selector: (_, cart) => (
              isEmpty: cart.isEmpty,
              totalItems: cart.totalItems,
              totalPrice: cart.totalPrice,
            ),
            builder: (context, cartData, _) {
              if (cartData.isEmpty) return const SizedBox.shrink();
              return BlurBottomBar(
                child: GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (context) => CartScreen(
                          table: widget.table,
                          restaurant: widget.restaurant,
                        ),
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
