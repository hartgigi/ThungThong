import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../theme/apple_theme.dart';
import '../models/menu_model.dart';
import '../utils/device_performance.dart';

/// Instagram-style menu card with large image, clean layout
class InstagramMenuCard extends StatelessWidget {
  final MenuModel menu;
  final VoidCallback onTap;
  final VoidCallback? onAddToCart;
  final int? rank; // อันดับ 1-5 สำหรับเมนูแนะนำ (null = ไม่ติดอันดับ)

  const InstagramMenuCard({
    super.key,
    required this.menu,
    required this.onTap,
    this.onAddToCart,
    this.rank,
  });

  @override
  Widget build(BuildContext context) {
    // Wrap with RepaintBoundary to prevent unnecessary repaints
    return RepaintBoundary(
      child: Builder(
        builder: (context) {
          final isWeb = kIsWeb;
          final screenWidth = MediaQuery.of(context).size.width;

          // สำหรับเว็บมือถือ: ใช้ horizontal layout (รูปซ้าย ข้อความขวา)
          // ปรับ threshold เป็น 768 เพื่อให้ครอบคลุมมือถือมากขึ้น
          final isWebMobile = isWeb && screenWidth <= 768;
          if (isWebMobile) {
            debugPrint(
              'InstagramMenuCard: Using web mobile horizontal layout (width: $screenWidth)',
            );
            return _buildWebMobileHorizontalCard(context);
          }

          // สำหรับเว็บ tablet/desktop: ใช้ horizontal layout (รูปซ้าย ข้อความขวา)
          final isWideWebViewport = isWeb && screenWidth > 768;
          if (isWideWebViewport) {
            return _buildHorizontalCard(context, isWeb);
          }

          // สำหรับแอปมือถือ: ใช้ vertical layout (รูปบน ข้อความล่าง)
          return _buildVerticalCard(context);
        },
      ),
    );
  }

  /// Horizontal layout สำหรับเว็บ/tablet (รูปซ้าย ข้อความขวา)
  Widget _buildHorizontalCard(BuildContext context, bool isWeb) {
    // กำหนด maxHeight สำหรับเว็บ tablet/desktop
    const maxHeight = 140.0;
    final imageSize = 140.0; // Fixed size สำหรับทุก viewport

    return SizedBox(
      height: maxHeight,
      child: Container(
        margin: const EdgeInsets.only(bottom: 4.0),
        decoration: BoxDecoration(
          color: AppleTheme.instagramWhite,
          borderRadius: BorderRadius.circular(8.0),
          border: Border.all(color: AppleTheme.posAccentLight, width: 1),
          boxShadow: [
            BoxShadow(
              color: AppleTheme.posAccentLight.withOpacity(0.15),
              blurRadius: 4,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            // รูปภาพทางซ้าย - fixed size
            GestureDetector(
              onTap: onTap,
              child: ClipRRect(
                borderRadius: const BorderRadius.only(
                  topLeft: Radius.circular(8.0),
                  bottomLeft: Radius.circular(8.0),
                ),
                child: Container(
                  width: imageSize,
                  height: imageSize,
                  color: AppleTheme.tertiarySystemBackground,
                  child: menu.imageUrl != null && menu.imageUrl!.isNotEmpty
                      ? Builder(
                          builder: (context) {
                            final cacheWidth =
                                DevicePerformance.getImageCacheWidth(context);
                            return CachedNetworkImage(
                              imageUrl: menu.imageUrl!,
                              fit: BoxFit.cover,
                              memCacheWidth: cacheWidth,
                              maxWidthDiskCache: 1000, // Limit disk cache size
                              maxHeightDiskCache: 1000,
                              fadeInDuration: const Duration(milliseconds: 200),
                              fadeOutDuration: const Duration(milliseconds: 100),
                              placeholder: (context, url) => Container(
                                color: AppleTheme.tertiarySystemBackground,
                                child: Center(
                                  child: SizedBox(
                                    width: 32,
                                    height: 32,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppleTheme.tertiaryLabel,
                                    ),
                                  ),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                color: AppleTheme.tertiarySystemBackground,
                                child: Icon(
                                  Icons.restaurant_menu_outlined,
                                  size: 48,
                                  color: AppleTheme.tertiaryLabel,
                                ),
                              ),
                            );
                          },
                        )
                      : Icon(
                          Icons.restaurant_menu_outlined,
                          size: 48,
                          color: AppleTheme.tertiaryLabel,
                        ),
                ),
              ),
            ),

            // เนื้อหาทางขวา
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 14.0,
                  vertical: 10.0,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // ชื่อเมนูและ Badge (Top 5) ในแถวเดียวกัน
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: Text(
                            menu.name,
                            style: AppleTheme.subheadline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w600,
                              fontSize: 17,
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        // 🔥 Rank Badge สำหรับเมนูแนะนำ (Top 5)
                        if (rank != null && rank! > 0 && rank! <= 5)
                          Padding(
                            padding: const EdgeInsets.only(left: 8.0),
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    Colors.orange.shade400,
                                    Colors.red.shade500,
                                  ],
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
                                  const Text(
                                    '🔥',
                                    style: TextStyle(fontSize: 14),
                                  ),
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
                    ),

                    const SizedBox(height: 8.0),

                    // ราคาและปุ่มในแถวเดียวกัน
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.center,
                      children: [
                        // ราคา - ใช้ Flexible เพื่อไม่ให้ดันปุ่มออก
                        Flexible(
                          child: Text(
                            '${menu.price.toStringAsFixed(0)} บาท',
                            style: AppleTheme.headline.copyWith(
                              color: AppleTheme.label,
                              fontWeight: FontWeight.w700,
                              fontSize: 18,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),

                        const SizedBox(width: 8.0),

                        // ปุ่มเพิ่ม - fixed size
                        if (menu.isAvailable && onAddToCart != null)
                          GestureDetector(
                            onTap: onAddToCart,
                            child: Container(
                              width: 40,
                              height: 40,
                              decoration: BoxDecoration(
                                color: AppleTheme.posAccent,
                                borderRadius: BorderRadius.circular(8.0),
                              ),
                              child: const Icon(
                                Icons.add,
                                color: Colors.white,
                                size: 22,
                              ),
                            ),
                          )
                        else
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8.0,
                              vertical: 4.0,
                            ),
                            decoration: BoxDecoration(
                              color: AppleTheme.systemRed.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6.0),
                            ),
                            child: Text(
                              'ไม่พร้อม',
                              style: AppleTheme.caption2.copyWith(
                                color: AppleTheme.systemRed,
                                fontWeight: FontWeight.w600,
                                fontSize: 11,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// Vertical layout สำหรับแอปมือถือ (รูปบน ข้อความล่าง)
  Widget _buildVerticalCard(BuildContext context) {
    // สำหรับแอปมือถือ: ใช้ vertical layout (รูปบน ข้อความล่าง)
    final contentPadding = const EdgeInsets.all(AppleTheme.spacingM);
    final cardMargin = const EdgeInsets.only(bottom: AppleTheme.spacingL);
    final borderRadius = AppleTheme.radiusXL;

    return Container(
      margin: cardMargin,
      decoration: BoxDecoration(
        color: AppleTheme.instagramWhite,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppleTheme.posAccentLight, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppleTheme.posAccentLight.withOpacity(0.3),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // Image Section
          GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: BorderRadius.circular(borderRadius),
              child: AspectRatio(
                aspectRatio: 1.0,
                child: _buildImageWidget(context),
              ),
            ),
          ),

          // Content Section
          Padding(
            padding: contentPadding,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Category Badge
                if (menu.category != null && menu.category!.isNotEmpty) ...[
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: AppleTheme.spacingS,
                      vertical: AppleTheme.spacingXS,
                    ),
                    decoration: BoxDecoration(
                      color: AppleTheme.posAccentLight,
                      borderRadius: BorderRadius.circular(AppleTheme.radiusS),
                    ),
                    child: Text(
                      menu.category!,
                      style: AppleTheme.caption2.copyWith(
                        color: AppleTheme.posAccentDark,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(height: AppleTheme.spacingS),
                ],

                // Menu Name และ Badge (Top 5) ในแถวเดียวกัน
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Text(
                        menu.name,
                        style: AppleTheme.headline.copyWith(
                          color: AppleTheme.label,
                          fontWeight: FontWeight.w600,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    // 🔥 Rank Badge สำหรับเมนูแนะนำ (Top 5)
                    if (rank != null && rank! > 0 && rank! <= 5)
                      Padding(
                        padding: const EdgeInsets.only(left: 8.0),
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 10,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: [
                                Colors.orange.shade400,
                                Colors.red.shade500,
                              ],
                              begin: Alignment.topLeft,
                              end: Alignment.bottomRight,
                            ),
                            borderRadius: BorderRadius.circular(16),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.orange.withOpacity(0.4),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                                spreadRadius: 1,
                              ),
                            ],
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Text('🔥', style: TextStyle(fontSize: 16)),
                              const SizedBox(width: 4),
                              Text(
                                '$rank',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w700,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),

                // Description
                if (menu.description != null &&
                    menu.description!.isNotEmpty) ...[
                  const SizedBox(height: AppleTheme.spacingXS),
                  Text(
                    menu.description!,
                    style: AppleTheme.caption1.copyWith(
                      color: AppleTheme.secondaryLabel,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],

                const SizedBox(height: AppleTheme.spacingM),

                // Price and Add Button Row
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    // Price
                    Text(
                      '${menu.price.toStringAsFixed(0)} บาท',
                      style: AppleTheme.title3.copyWith(
                        color: AppleTheme.label,
                        fontWeight: FontWeight.w700,
                      ),
                    ),

                    // Add Button
                    if (menu.isAvailable && onAddToCart != null)
                      GestureDetector(
                        onTap: onAddToCart,
                        child: Container(
                          width: 44,
                          height: 44,
                          decoration: BoxDecoration(
                            color: AppleTheme.posAccent,
                            borderRadius: BorderRadius.circular(
                              AppleTheme.radiusM,
                            ),
                          ),
                          child: const Icon(
                            Icons.add,
                            color: Colors.white,
                            size: 24,
                          ),
                        ),
                      )
                    else
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppleTheme.spacingM,
                          vertical: AppleTheme.spacingS,
                        ),
                        decoration: BoxDecoration(
                          color: AppleTheme.systemRed.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(
                            AppleTheme.radiusM,
                          ),
                        ),
                        child: Text(
                          'ไม่พร้อม',
                          style: AppleTheme.caption2.copyWith(
                            color: AppleTheme.systemRed,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Horizontal layout สำหรับเว็บมือถือ (รูปซ้าย ข้อความขวา)
  Widget _buildWebMobileHorizontalCard(BuildContext context) {
    const imageWidth = 150.0; // ความกว้างของรูปภาพ
    const cardHeight = 150.0; // ความสูงของการ์ด
    const borderRadius = 12.0;
    const cardMargin = EdgeInsets.only(bottom: 10.0);

    return Container(
      margin: cardMargin,
      height: cardHeight,
      decoration: BoxDecoration(
        color: AppleTheme.instagramWhite,
        borderRadius: BorderRadius.circular(borderRadius),
        border: Border.all(color: AppleTheme.posAccentLight, width: 1),
        boxShadow: [
          BoxShadow(
            color: AppleTheme.posAccentLight.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // รูปภาพทางซ้าย - ชิดขอบ
          GestureDetector(
            onTap: onTap,
            child: ClipRRect(
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(borderRadius),
                bottomLeft: Radius.circular(borderRadius),
              ),
              child: SizedBox(
                width: imageWidth,
                height: cardHeight, // กำหนด height ให้เท่ากับ card
                child: Container(
                  color: Colors.amber.shade100, // สีเหลืองอ่อนเป็น background
                  child: menu.imageUrl != null && menu.imageUrl!.isNotEmpty
                      ? Builder(
                          builder: (context) {
                            final cacheWidth =
                                DevicePerformance.getImageCacheWidth(context);
                            return CachedNetworkImage(
                              imageUrl: menu.imageUrl!,
                              fit: BoxFit.cover,
                              width: imageWidth,
                              height: cardHeight,
                              memCacheWidth: cacheWidth,
                              maxWidthDiskCache: 1000,
                              maxHeightDiskCache: 1000,
                              fadeInDuration: const Duration(milliseconds: 200),
                              fadeOutDuration: const Duration(milliseconds: 100),
                              placeholder: (context, url) => Container(
                                width: imageWidth,
                                height: cardHeight,
                                color: Colors.amber.shade200,
                                child: Center(
                                  child: SizedBox(
                                    width: 24,
                                    height: 24,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: Colors.amber.shade700,
                                    ),
                                  ),
                                ),
                              ),
                              errorWidget: (context, url, error) => Container(
                                width: imageWidth,
                                height: cardHeight,
                                color: Colors.amber.shade200,
                                child: Icon(
                                  Icons.restaurant_menu_outlined,
                                  size: 48,
                                  color: Colors.amber.shade800,
                                ),
                              ),
                            );
                          },
                        )
                      : Container(
                          width: imageWidth,
                          height: cardHeight,
                          color: Colors.amber.shade200,
                          child: Icon(
                            Icons.restaurant_menu_outlined,
                            size: 48, // เพิ่มจาก 36
                            color: Colors.amber.shade800,
                          ),
                        ),
                ),
              ),
            ),
          ),

          // เนื้อหาทางขวา (ชื่อ, หมวดหมู่, ราคา) - ใช้ Stack เพื่อวาง badge ที่มุมบนขวา
          Expanded(
            child: Stack(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 14.0,
                    vertical: 12.0,
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      // หมวดหมู่
                      if (menu.category != null &&
                          menu.category!.isNotEmpty) ...[
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7.0,
                            vertical: 3.0,
                          ),
                          decoration: BoxDecoration(
                            color: AppleTheme.posAccentLight,
                            borderRadius: BorderRadius.circular(5.0),
                          ),
                          child: Text(
                            menu.category!,
                            style: AppleTheme.caption2.copyWith(
                              fontSize: 11.0,
                              color: AppleTheme.posAccentDark,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 6.0),
                      ],

                      // ชื่อเมนู
                      Expanded(
                        child: Text(
                          menu.name,
                          style: AppleTheme.title2.copyWith(
                            fontSize: 18.0,
                            color: AppleTheme.label,
                            fontWeight: FontWeight.w600,
                          ),
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),

                      const SizedBox(height: 8.0),

                      // ราคาและปุ่มเพิ่ม
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          // ราคา - ใช้ Flexible เพื่อไม่ให้ดันปุ่มออก
                          Flexible(
                            child: Text(
                              '${menu.price.toStringAsFixed(0)} บาท',
                              style: AppleTheme.headline.copyWith(
                                fontSize: 17.0,
                                color: AppleTheme.label,
                                fontWeight: FontWeight.w700,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),

                          const SizedBox(width: 8.0),

                          // ปุ่มเพิ่ม - fixed size
                          if (menu.isAvailable && onAddToCart != null)
                            GestureDetector(
                              onTap: onAddToCart,
                              child: Container(
                                width: 40,
                                height: 40,
                                decoration: BoxDecoration(
                                  color: AppleTheme.posAccent,
                                  borderRadius: BorderRadius.circular(8.0),
                                ),
                                child: const Icon(
                                  Icons.add,
                                  color: Colors.white,
                                  size: 22,
                                ),
                              ),
                            )
                          else
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8.0,
                                vertical: 4.0,
                              ),
                              decoration: BoxDecoration(
                                color: AppleTheme.systemRed.withOpacity(0.1),
                                borderRadius: BorderRadius.circular(5.0),
                              ),
                              child: Text(
                                'ไม่พร้อม',
                                style: AppleTheme.caption2.copyWith(
                                  fontSize: 11.0,
                                  color: AppleTheme.systemRed,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
                // 🔥 Rank Badge สำหรับเมนูแนะนำ (Top 5) - มุมบนขวา
                if (rank != null && rank! > 0 && rank! <= 5)
                  Positioned(
                    top: 8,
                    right: 8,
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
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
            ),
          ),
        ],
      ),
    );
  }

  /// Helper method สำหรับสร้างรูปภาพ widget
  Widget _buildImageWidget(BuildContext context) {
    return menu.imageUrl != null && menu.imageUrl!.isNotEmpty
        ? Builder(
            builder: (context) {
              final cacheWidth = DevicePerformance.getImageCacheWidth(context);
              return CachedNetworkImage(
                imageUrl: menu.imageUrl!,
                fit: BoxFit.cover,
                memCacheWidth: cacheWidth,
                maxWidthDiskCache: 1000,
                maxHeightDiskCache: 1000,
                fadeInDuration: const Duration(milliseconds: 200),
                fadeOutDuration: const Duration(milliseconds: 100),
                placeholder: (context, url) => Container(
                  color: AppleTheme.tertiarySystemBackground,
                  child: Center(
                    child: SizedBox(
                      width: 32,
                      height: 32,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppleTheme.tertiaryLabel,
                      ),
                    ),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: AppleTheme.tertiarySystemBackground,
                  child: Icon(
                    Icons.restaurant_menu_outlined,
                    size: 48,
                    color: AppleTheme.tertiaryLabel,
                  ),
                ),
              );
            },
          )
        : Container(
            color: AppleTheme.tertiarySystemBackground,
            child: Icon(
              Icons.restaurant_menu_outlined,
              size: 48,
              color: AppleTheme.tertiaryLabel,
            ),
          );
  }
}
