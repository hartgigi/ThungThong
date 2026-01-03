import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:image/image.dart' as img;

/// Production-ready Image Optimizer
/// Compress และ resize รูปภาพก่อน upload เพื่อประหยัด bandwidth และ storage
class ImageOptimizer {
  /// Optimize image สำหรับ post (max 1920x1920, quality 85%)
  static Future<File> optimizeForPost(File imageFile) async {
    return await _optimizeImage(
      imageFile,
      maxWidth: 1920,
      maxHeight: 1920,
      quality: 85,
    );
  }

  /// Optimize image สำหรับ menu (max 1200x1200, quality 90%)
  static Future<File> optimizeForMenu(File imageFile) async {
    return await _optimizeImage(
      imageFile,
      maxWidth: 1200,
      maxHeight: 1200,
      quality: 90,
    );
  }

  /// Optimize image สำหรับ restaurant (max 1600x1600, quality 90%)
  static Future<File> optimizeForRestaurant(File imageFile) async {
    return await _optimizeImage(
      imageFile,
      maxWidth: 1600,
      maxHeight: 1600,
      quality: 90,
    );
  }

  /// Optimize image สำหรับ profile (max 800x800, quality 85%)
  static Future<File> optimizeForProfile(File imageFile) async {
    return await _optimizeImage(
      imageFile,
      maxWidth: 800,
      maxHeight: 800,
      quality: 85,
    );
  }

  /// Core optimization function
  static Future<File> _optimizeImage(
    File imageFile, {
    required int maxWidth,
    required int maxHeight,
    required int quality,
  }) async {
    try {
      // Read image bytes
      final imageBytes = await imageFile.readAsBytes();

      // Decode image
      final originalImage = img.decodeImage(imageBytes);
      if (originalImage == null) {
        debugPrint('⚠️ Failed to decode image, returning original');
        return imageFile;
      }

      // Calculate new dimensions (maintain aspect ratio)
      int newWidth = originalImage.width;
      int newHeight = originalImage.height;

      if (newWidth > maxWidth || newHeight > maxHeight) {
        final aspectRatio = newWidth / newHeight;

        if (newWidth > newHeight) {
          newWidth = maxWidth;
          newHeight = (maxWidth / aspectRatio).round();
          if (newHeight > maxHeight) {
            newHeight = maxHeight;
            newWidth = (maxHeight * aspectRatio).round();
          }
        } else {
          newHeight = maxHeight;
          newWidth = (maxHeight * aspectRatio).round();
          if (newWidth > maxWidth) {
            newWidth = maxWidth;
            newHeight = (maxWidth / aspectRatio).round();
          }
        }
      }

      // Resize image
      img.Image resizedImage;
      if (newWidth != originalImage.width ||
          newHeight != originalImage.height) {
        resizedImage = img.copyResize(
          originalImage,
          width: newWidth,
          height: newHeight,
          interpolation: img.Interpolation.linear,
        );
      } else {
        resizedImage = originalImage;
      }

      // Encode as JPEG with quality
      final optimizedBytes = Uint8List.fromList(
        img.encodeJpg(resizedImage, quality: quality),
      );

      // Check if optimization actually reduced size
      if (optimizedBytes.length >= imageBytes.length) {
        debugPrint('ℹ️ Image optimization did not reduce size, using original');
        return imageFile;
      }

      // Write optimized image to temporary file
      final tempFile = File('${imageFile.path}.optimized');
      await tempFile.writeAsBytes(optimizedBytes);

      debugPrint(
        '✅ Image optimized: ${(imageBytes.length / 1024).toStringAsFixed(1)}KB → ${(optimizedBytes.length / 1024).toStringAsFixed(1)}KB',
      );

      return tempFile;
    } catch (e) {
      debugPrint('⚠️ Image optimization failed: $e, using original');
      return imageFile;
    }
  }

  /// Get file size in KB
  static Future<double> getFileSizeKB(File file) async {
    final bytes = await file.length();
    return bytes / 1024;
  }
}
