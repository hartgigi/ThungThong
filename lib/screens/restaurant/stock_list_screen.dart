import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/stock_filter_provider.dart';
import '../../services/database_service.dart';
import '../../models/stock_item_model.dart';
import '../../utils/stock_formatter.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import '../../widgets/apple_section.dart';
import 'add_edit_stock_screen.dart';

class StockListScreen extends StatelessWidget {
  const StockListScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'สต๊อก'),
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
        title: 'สต๊อก',
        actions: [
          _FilterMenuButton(),
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'เพิ่มสต๊อกใหม่',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const AddEditStockScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<StockItem>>(
        stream: DatabaseService().getStockItemsByRestaurantStream(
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

          final allStocks = snapshot.data ?? [];

          if (allStocks.isEmpty) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.inventory_2_outlined,
                      size: 64,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      'ยังไม่มีสต๊อก',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.label,
                      ),
                    ),
                    const SizedBox(height: AppleTheme.spacingS),
                    Text(
                      'กดปุ่ม + เพื่อเพิ่มสต๊อกใหม่',
                      style: AppleTheme.body.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }

          return _StockListContent(stocks: allStocks);
        },
      ),
    );
  }
}

// Widget แยกสำหรับ filter menu เพื่อลด rebuild
class _FilterMenuButton extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return Consumer<StockFilterProvider>(
      builder: (context, filterProvider, _) {
        return PopupMenuButton<String>(
          icon: const Icon(Icons.filter_list_rounded),
          onSelected: (value) {
            filterProvider.setFilter(value);
          },
          itemBuilder: (context) => [
            PopupMenuItem(
              value: 'all',
              child: Row(
                children: [
                  Icon(
                    Icons.list_rounded,
                    size: 20,
                    color: filterProvider.filterType == 'all'
                        ? AppleTheme.posAccent
                        : AppleTheme.secondaryLabel,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  const Text('ทั้งหมด'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'low',
              child: Row(
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    size: 20,
                    color: filterProvider.filterType == 'low'
                        ? AppleTheme.systemOrange
                        : AppleTheme.secondaryLabel,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  const Text('ใกล้หมด'),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'veryLow',
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline_rounded,
                    size: 20,
                    color: filterProvider.filterType == 'veryLow'
                        ? AppleTheme.systemRed
                        : AppleTheme.secondaryLabel,
                  ),
                  const SizedBox(width: AppleTheme.spacingS),
                  const Text('ใกล้หมดมาก'),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

// Widget สำหรับแสดง stock list content (แยกเพื่อ optimize rebuild)
class _StockListContent extends StatelessWidget {
  final List<StockItem> stocks;

  const _StockListContent({required this.stocks});

  @override
  Widget build(BuildContext context) {
    return Consumer<StockFilterProvider>(
      builder: (context, filterProvider, _) {
        // Filter stocks (optimize: filter ก่อน grouping)
        final filteredStocks = _filterStocks(stocks, filterProvider.filterType);

        if (filteredStocks.isEmpty) {
          return Center(
            child: AppleCard(
              padding: const EdgeInsets.all(AppleTheme.spacingXL),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.inventory_2_outlined,
                    size: 64,
                    color: AppleTheme.tertiaryLabel,
                  ),
                  const SizedBox(height: AppleTheme.spacingM),
                  Text(
                    filterProvider.filterType == 'all'
                        ? 'ยังไม่มีสต๊อก'
                        : filterProvider.filterType == 'low'
                        ? 'ไม่มีสต๊อกใกล้หมด'
                        : 'ไม่มีสต๊อกใกล้หมดมาก',
                    style: AppleTheme.headline.copyWith(
                      color: AppleTheme.label,
                    ),
                  ),
                  const SizedBox(height: AppleTheme.spacingS),
                  Text(
                    'กดปุ่ม + เพื่อเพิ่มสต๊อกใหม่',
                    style: AppleTheme.body.copyWith(
                      color: AppleTheme.secondaryLabel,
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        // Group by category (optimize: group หลังจาก filter)
        final stocksByCategory = _groupByCategory(filteredStocks);

        // สร้าง list ของ category entries สำหรับ ListView
        final categoryEntries = stocksByCategory.entries.toList()
          ..sort((a, b) => a.key.compareTo(b.key));

        return CustomScrollView(
          slivers: [
            // Summary Card
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(AppleTheme.spacingM),
                child: _SummaryCard(stocks: filteredStocks),
              ),
            ),

            // Stock List by Category (ใช้ ListView.builder)
            SliverList(
              delegate: SliverChildBuilderDelegate((context, index) {
                final entry = categoryEntries[index];
                final category = entry.key;
                final categoryStocks = entry.value;

                return Padding(
                  padding: EdgeInsets.only(
                    left: AppleTheme.spacingM,
                    right: AppleTheme.spacingM,
                    bottom: AppleTheme.spacingL,
                  ),
                  child: AppleSection(
                    title: category,
                    child: _CategoryStockList(stocks: categoryStocks),
                  ),
                );
              }, childCount: categoryEntries.length),
            ),

            // Bottom padding
            const SliverToBoxAdapter(
              child: SizedBox(height: AppleTheme.spacingXL),
            ),
          ],
        );
      },
    );
  }

  // Filter stocks (optimize: filter function แยก)
  List<StockItem> _filterStocks(List<StockItem> stocks, String filterType) {
    switch (filterType) {
      case 'low':
        return stocks.where((s) => s.isLowStock).toList();
      case 'veryLow':
        return stocks.where((s) => s.isVeryLowStock).toList();
      default:
        return stocks;
    }
  }

  // Group by category (optimize: group function แยก)
  Map<String, List<StockItem>> _groupByCategory(List<StockItem> stocks) {
    final grouped = <String, List<StockItem>>{};
    for (final stock in stocks) {
      final category = stock.category ?? 'อื่นๆ';
      grouped.putIfAbsent(category, () => []).add(stock);
    }
    return grouped;
  }
}

// Widget สำหรับแสดง summary card (แยกเพื่อลด rebuild)
class _SummaryCard extends StatelessWidget {
  final List<StockItem> stocks;

  const _SummaryCard({required this.stocks});

  @override
  Widget build(BuildContext context) {
    final totalStocks = stocks.length;
    final lowStocks = stocks.where((s) => s.isLowStock).length;
    final veryLowStocks = stocks.where((s) => s.isVeryLowStock).length;

    return AppleCard(
      padding: const EdgeInsets.all(AppleTheme.spacingL),
      child: Row(
        children: [
          Expanded(
            child: _SummaryItem(
              label: 'ทั้งหมด',
              value: totalStocks.toString(),
              color: AppleTheme.systemBlue,
            ),
          ),
          Container(width: 1, height: 40, color: AppleTheme.separator),
          Expanded(
            child: _SummaryItem(
              label: 'ใกล้หมด',
              value: lowStocks.toString(),
              color: AppleTheme.systemOrange,
            ),
          ),
          Container(width: 1, height: 40, color: AppleTheme.separator),
          Expanded(
            child: _SummaryItem(
              label: 'ใกล้หมดมาก',
              value: veryLowStocks.toString(),
              color: AppleTheme.systemRed,
            ),
          ),
        ],
      ),
    );
  }
}

// Widget สำหรับ summary item (แยกเพื่อลด rebuild)
class _SummaryItem extends StatelessWidget {
  final String label;
  final String value;
  final Color color;

  const _SummaryItem({
    required this.label,
    required this.value,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: AppleTheme.title2.copyWith(
            color: color,
            fontWeight: FontWeight.w700,
          ),
        ),
        const SizedBox(height: AppleTheme.spacingXS),
        Text(
          label,
          style: AppleTheme.caption1.copyWith(color: AppleTheme.secondaryLabel),
        ),
      ],
    );
  }
}

// Widget สำหรับแสดง stock list ในแต่ละ category (ใช้ ListView.builder)
class _CategoryStockList extends StatelessWidget {
  final List<StockItem> stocks;

  const _CategoryStockList({required this.stocks});

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: stocks.length,
      separatorBuilder: (context, index) =>
          const SizedBox(height: AppleTheme.spacingM),
      itemBuilder: (context, index) {
        return _StockCard(stock: stocks[index]);
      },
    );
  }
}

// Widget สำหรับแสดง stock card (แยกเพื่อ optimize rebuild)
class _StockCard extends StatelessWidget {
  final StockItem stock;

  const _StockCard({required this.stock});

  @override
  Widget build(BuildContext context) {
    final isLow = stock.isLowStock;
    final isVeryLow = stock.isVeryLowStock;

    return AppleCard(
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => AddEditStockScreen(stockItem: stock),
          ),
        );
      },
      padding: const EdgeInsets.all(AppleTheme.spacingM),
      child: Row(
        children: [
          // Status Icon
          Container(
            width: 48,
            height: 48,
            decoration: BoxDecoration(
              color: isVeryLow
                  ? AppleTheme.systemRed.withOpacity(0.15)
                  : isLow
                  ? AppleTheme.systemOrange.withOpacity(0.15)
                  : AppleTheme.systemGreen.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
            child: Icon(
              isVeryLow
                  ? Icons.error_outline_rounded
                  : isLow
                  ? Icons.warning_amber_rounded
                  : Icons.check_circle_outline_rounded,
              color: isVeryLow
                  ? AppleTheme.systemRed
                  : isLow
                  ? AppleTheme.systemOrange
                  : AppleTheme.systemGreen,
              size: 24,
            ),
          ),
          const SizedBox(width: AppleTheme.spacingM),
          // Stock Info
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  stock.name,
                  style: AppleTheme.headline.copyWith(
                    color: AppleTheme.label,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (stock.description.isNotEmpty) ...[
                  const SizedBox(height: AppleTheme.spacingXS),
                  Text(
                    stock.description,
                    style: AppleTheme.subheadline.copyWith(
                      color: AppleTheme.secondaryLabel,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
                const SizedBox(height: AppleTheme.spacingXS),
                Row(
                  children: [
                    Text(
                      StockFormatter.formatQuantityWithUnit(
                        stock.currentQuantity,
                        stock.unit,
                      ),
                      style: AppleTheme.body.copyWith(
                        color: isVeryLow
                            ? AppleTheme.systemRed
                            : isLow
                            ? AppleTheme.systemOrange
                            : AppleTheme.label,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(width: AppleTheme.spacingS),
                    Text(
                      '/ ${StockFormatter.formatQuantityWithUnit(stock.minQuantity, stock.unit)}',
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.tertiaryLabel,
                      ),
                    ),
                  ],
                ),
                // Progress Bar
                const SizedBox(height: AppleTheme.spacingXS),
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppleTheme.radiusS),
                  child: LinearProgressIndicator(
                    value: stock.stockPercentage / 100,
                    minHeight: 4,
                    backgroundColor: AppleTheme.tertiarySystemBackground,
                    valueColor: AlwaysStoppedAnimation<Color>(
                      isVeryLow
                          ? AppleTheme.systemRed
                          : isLow
                          ? AppleTheme.systemOrange
                          : AppleTheme.systemGreen,
                    ),
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.chevron_right_rounded, color: AppleTheme.tertiaryLabel),
        ],
      ),
    );
  }
}
