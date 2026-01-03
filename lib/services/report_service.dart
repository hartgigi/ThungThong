import 'package:flutter/foundation.dart';
import 'revenue_listener.dart';
import '../models/revenue_model.dart';

/// Service สำหรับ generate revenue reports
class ReportService {
  final RevenueListener _revenueListener = RevenueListener();

  /// Generate daily revenue report
  Future<RevenueReport> getDailyReport(DateTime date) async {
    try {
      final startDate = DateTime(date.year, date.month, date.day, 0, 0, 0);
      final endDate = DateTime(date.year, date.month, date.day, 23, 59, 59);

      return await _generateReport(startDate: startDate, endDate: endDate);
    } catch (e) {
      debugPrint('⚠️ [ReportService] Error generating daily report: $e');
      rethrow;
    }
  }

  /// Generate monthly revenue report
  Future<RevenueReport> getMonthlyReport(int year, int month) async {
    try {
      final startDate = DateTime(year, month, 1, 0, 0, 0);
      final endDate = DateTime(year, month + 1, 0, 23, 59, 59);

      return await _generateReport(startDate: startDate, endDate: endDate);
    } catch (e) {
      debugPrint('⚠️ [ReportService] Error generating monthly report: $e');
      rethrow;
    }
  }

  /// Generate custom period revenue report
  Future<RevenueReport> getCustomPeriodReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      // Normalize dates (start at 00:00:00, end at 23:59:59)
      final normalizedStartDate = DateTime(
        startDate.year,
        startDate.month,
        startDate.day,
        0,
        0,
        0,
      );
      final normalizedEndDate = DateTime(
        endDate.year,
        endDate.month,
        endDate.day,
        23,
        59,
        59,
      );

      return await _generateReport(
        startDate: normalizedStartDate,
        endDate: normalizedEndDate,
      );
    } catch (e) {
      debugPrint('⚠️ [ReportService] Error generating custom period report: $e');
      rethrow;
    }
  }

  /// Generate revenue report for a date range
  Future<RevenueReport> _generateReport({
    required DateTime startDate,
    required DateTime endDate,
  }) async {
    try {
      // Get revenue entries from RevenueListener
      final entries = await _revenueListener.getRevenueEntries(
        startDate: startDate,
        endDate: endDate,
      );

      // Filter entries by date range (double check)
      final filteredEntries = entries.where((entry) {
        final paidAt = entry.paidAt;
        return paidAt.isAfter(startDate.subtract(const Duration(seconds: 1))) &&
            paidAt.isBefore(endDate.add(const Duration(seconds: 1)));
      }).toList();

      // Calculate total revenue
      final totalRevenue = filteredEntries.fold<double>(
        0.0,
        (sum, entry) => sum + entry.amount,
      );

      // Create report
      return RevenueReport(
        totalRevenue: totalRevenue,
        totalOrders: filteredEntries.length,
        startDate: startDate,
        endDate: endDate,
        entries: filteredEntries,
      );
    } catch (e) {
      debugPrint('⚠️ [ReportService] Error in _generateReport: $e');
      rethrow;
    }
  }

  /// Get today's revenue
  Future<RevenueReport> getTodayReport() async {
    return await getDailyReport(DateTime.now());
  }

  /// Get this month's revenue
  Future<RevenueReport> getThisMonthReport() async {
    final now = DateTime.now();
    return await getMonthlyReport(now.year, now.month);
  }

  /// Get revenue summary (total revenue and order count) for a date range
  Future<Map<String, dynamic>> getRevenueSummary({
    DateTime? startDate,
    DateTime? endDate,
  }) async {
    try {
      final report = await _generateReport(
        startDate: startDate ?? DateTime(2000, 1, 1),
        endDate: endDate ?? DateTime.now(),
      );

      return {
        'totalRevenue': report.totalRevenue,
        'totalOrders': report.totalOrders,
        'averageOrderValue': report.totalOrders > 0
            ? report.totalRevenue / report.totalOrders
            : 0.0,
        'startDate': report.startDate.toIso8601String(),
        'endDate': report.endDate.toIso8601String(),
      };
    } catch (e) {
      debugPrint('⚠️ [ReportService] Error getting revenue summary: $e');
      rethrow;
    }
  }
}

