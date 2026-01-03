import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter/services.dart';
import 'package:qr_flutter/qr_flutter.dart';
import '../../providers/auth_provider.dart';
import '../../services/database_service.dart';
import '../../models/table_model.dart';
import '../../theme/apple_theme.dart';
import '../../widgets/blur_app_bar.dart';
import '../../widgets/apple_card.dart';
import 'create_table_screen.dart';
import 'edit_table_screen.dart';

const String _guestOrderHost = 'newapp-72003.web.app';

class TablesScreen extends StatelessWidget {
  const TablesScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final authProvider = Provider.of<AuthProvider>(context);
    final user = authProvider.user;

    if (user?.restaurantId == null) {
      return Scaffold(
        backgroundColor: AppleTheme.instagramBackground,
        appBar: BlurAppBar(title: 'จัดการโต๊ะ'),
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
        title: 'จัดการโต๊ะ',
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded),
            tooltip: 'สร้างโต๊ะใหม่',
            onPressed: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (context) => const CreateTableScreen(),
                ),
              );
            },
          ),
        ],
      ),
      body: StreamBuilder<List<TableModel>>(
        stream: DatabaseService().getTablesByRestaurant(user!.restaurantId!),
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

          final tables = snapshot.data ?? [];
          final sortedTables = _sortTables(tables);

          if (sortedTables.isEmpty) {
            return Center(
              child: AppleCard(
                padding: const EdgeInsets.all(AppleTheme.spacingXXXL),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.table_restaurant_rounded,
                      size: 64,
                      color: AppleTheme.tertiaryLabel,
                    ),
                    const SizedBox(height: AppleTheme.spacingM),
                    Text(
                      'ยังไม่มีโต๊ะ',
                      style: AppleTheme.headline.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                    const SizedBox(height: AppleTheme.spacingXL),
                    ElevatedButton.icon(
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (context) => const CreateTableScreen(),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('สร้างโต๊ะใหม่'),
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

          return ListView.builder(
            padding: const EdgeInsets.all(AppleTheme.spacingM),
            itemCount: sortedTables.length,
            itemBuilder: (context, index) {
              final table = sortedTables[index];
              return _buildTableCard(context, table);
            },
          );
        },
      ),
    );
  }

  Widget _buildTableCard(BuildContext context, TableModel table) {
    return AppleCard(
      margin: const EdgeInsets.only(bottom: AppleTheme.spacingM),
      padding: const EdgeInsets.all(AppleTheme.spacingM),
      onTap: () {
        Navigator.of(context).push(
          MaterialPageRoute(
            builder: (context) => EditTableScreen(table: table),
          ),
        );
      },
      child: Row(
        children: [
          // Table Icon
          Container(
            width: 56,
            height: 56,
            decoration: BoxDecoration(
              color: AppleTheme.posAccent.withOpacity(0.15),
              borderRadius: BorderRadius.circular(AppleTheme.radiusM),
            ),
            child: Icon(
              Icons.table_restaurant_rounded,
              size: 28,
              color: AppleTheme.posAccent,
            ),
          ),
          const SizedBox(width: AppleTheme.spacingM),
          // Content
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'โต๊ะ ${table.tableNumber}',
                  style: AppleTheme.headline.copyWith(
                    color: AppleTheme.label,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingXS),
                Row(
                  children: [
                    Icon(
                      Icons.restaurant_menu_rounded,
                      size: 14,
                      color: AppleTheme.secondaryLabel,
                    ),
                    const SizedBox(width: AppleTheme.spacingXS),
                    Text(
                      '${table.menuIds.length} เมนู',
                      style: AppleTheme.caption1.copyWith(
                        color: AppleTheme.secondaryLabel,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // QR Code Button
          OutlinedButton.icon(
            onPressed: () {
              _showQrCodeDialog(context, table);
            },
            icon: const Icon(Icons.qr_code_rounded, size: 18),
            label: const Text('QR'),
            style: OutlinedButton.styleFrom(
              foregroundColor: AppleTheme.posAccent,
              side: BorderSide(
                color: AppleTheme.posAccent.withOpacity(0.5),
                width: 1.5,
              ),
              padding: const EdgeInsets.symmetric(
                horizontal: AppleTheme.spacingM,
                vertical: AppleTheme.spacingS,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(AppleTheme.radiusM),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// เรียงลำดับโต๊ะตาม tableNumber: ตัวเลข -> ไทย (ก-ฮ) -> อังกฤษ (A-Z)
  List<TableModel> _sortTables(List<TableModel> tables) {
    return List<TableModel>.from(tables)..sort((a, b) {
      final aNum = a.tableNumber.trim();
      final bNum = b.tableNumber.trim();

      final aParts = _parseTableNumber(aNum);
      final bParts = _parseTableNumber(bNum);

      for (int i = 0; i < 3; i++) {
        final aPart = aParts[i];
        final bPart = bParts[i];

        if (aPart == null && bPart == null) continue;
        if (aPart == null) return 1;
        if (bPart == null) return -1;

        if (i == 0) {
          final aInt = int.tryParse(aPart) ?? 0;
          final bInt = int.tryParse(bPart) ?? 0;
          final numCompare = aInt.compareTo(bInt);
          if (numCompare != 0) return numCompare;
        } else if (i == 1) {
          final thaiCompare = aPart.compareTo(bPart);
          if (thaiCompare != 0) return thaiCompare;
        } else {
          final engCompare = aPart.toLowerCase().compareTo(bPart.toLowerCase());
          if (engCompare != 0) return engCompare;
        }
      }

      return aNum.compareTo(bNum);
    });
  }

  List<String?> _parseTableNumber(String tableNumber) {
    final parts = <String?>[null, null, null];

    final numericMatch = RegExp(r'\d+').firstMatch(tableNumber);
    if (numericMatch != null) {
      parts[0] = numericMatch.group(0);
    }

    final thaiMatch = RegExp(r'[\u0E01-\u0E5B]+').firstMatch(tableNumber);
    if (thaiMatch != null) {
      parts[1] = thaiMatch.group(0);
    }

    final englishMatch = RegExp(r'[A-Za-z]+').firstMatch(tableNumber);
    if (englishMatch != null) {
      parts[2] = englishMatch.group(0);
    }

    return parts;
  }

  void _showQrCodeDialog(BuildContext context, TableModel table) {
    final guestOrderingUrl = Uri(
      scheme: 'https',
      host: _guestOrderHost,
      path: '/',
      queryParameters: {
        'guest': '1',
        'code': table.qrCodeData,
        'tableId': table.id,
      },
    ).toString();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: AppleTheme.instagramWhite,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppleTheme.radiusXL),
        ),
        child: Padding(
          padding: const EdgeInsets.all(AppleTheme.spacingXL),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  'QR Code สำหรับโต๊ะ',
                  style: AppleTheme.title2.copyWith(
                    color: AppleTheme.label,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingS),
                Text(
                  'โต๊ะ ${table.tableNumber}',
                  style: AppleTheme.headline.copyWith(
                    color: AppleTheme.secondaryLabel,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingXL),
                // App QR Code
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'QR สำหรับผู้ใช้แอพ',
                    style: AppleTheme.headline.copyWith(
                      color: AppleTheme.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Container(
                  padding: const EdgeInsets.all(AppleTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiarySystemBackground,
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  child: QrImageView(
                    data: table.qrCodeData,
                    version: QrVersions.auto,
                    size: 200.0,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingXL),
                // Web QR Code
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'QR สำหรับลูกค้าที่ไม่โหลดแอพ (เว็บ)',
                    style: AppleTheme.headline.copyWith(
                      color: AppleTheme.label,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingM),
                Container(
                  padding: const EdgeInsets.all(AppleTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiarySystemBackground,
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  child: QrImageView(
                    data: guestOrderingUrl,
                    version: QrVersions.auto,
                    size: 200.0,
                    backgroundColor: Colors.white,
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingM),
                // URL
                Container(
                  padding: const EdgeInsets.all(AppleTheme.spacingM),
                  decoration: BoxDecoration(
                    color: AppleTheme.tertiarySystemBackground,
                    borderRadius: BorderRadius.circular(AppleTheme.radiusM),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: SelectableText(
                          guestOrderingUrl,
                          style: AppleTheme.caption1.copyWith(
                            color: AppleTheme.secondaryLabel,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.copy_rounded),
                        tooltip: 'คัดลอกลิงก์เว็บ',
                        onPressed: () async {
                          await Clipboard.setData(
                            ClipboardData(text: guestOrderingUrl),
                          );
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('คัดลอกลิงก์เว็บเรียบร้อย'),
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(
                                    AppleTheme.radiusM,
                                  ),
                                ),
                              ),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: AppleTheme.spacingL),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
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
                    child: const Text('ปิด'),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
