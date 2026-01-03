import 'package:flutter/material.dart';
import '../utils/device_performance.dart';

/// A widget wrapper that automatically applies performance optimizations
/// based on device tier (RepaintBoundary, const constructors, etc.)
class PerformanceOptimizedWidget extends StatelessWidget {
  final Widget child;
  final bool forceRepaintBoundary;
  final bool useConst;

  const PerformanceOptimizedWidget({
    super.key,
    required this.child,
    this.forceRepaintBoundary = false,
    this.useConst = false,
  });

  @override
  Widget build(BuildContext context) {
    Widget result = child;
    
    // Apply RepaintBoundary for low-end devices or if forced
    if (forceRepaintBoundary || DevicePerformance.shouldUseRepaintBoundary(context)) {
      result = RepaintBoundary(
        child: result,
      );
    }
    
    return result;
  }
}

/// Optimized GridView that automatically adjusts for device performance
class OptimizedGridView extends StatelessWidget {
  final int itemCount;
  final IndexedWidgetBuilder itemBuilder;
  final double? childAspectRatio;
  final int crossAxisCount;
  final double crossAxisSpacing;
  final double mainAxisSpacing;
  final EdgeInsetsGeometry? padding;

  const OptimizedGridView({
    super.key,
    required this.itemCount,
    required this.itemBuilder,
    this.childAspectRatio,
    required this.crossAxisCount,
    this.crossAxisSpacing = 0.0,
    this.mainAxisSpacing = 0.0,
    this.padding,
  });

  @override
  Widget build(BuildContext context) {
    // Get optimized aspect ratio based on device tier
    final optimizedRatio = childAspectRatio ?? 
        DevicePerformance.getOptimizedAspectRatio(context);
    
    return GridView.builder(
      padding: padding,
      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: crossAxisCount,
        childAspectRatio: optimizedRatio,
        crossAxisSpacing: crossAxisSpacing,
        mainAxisSpacing: mainAxisSpacing,
      ),
      itemCount: itemCount,
      itemBuilder: itemBuilder,
    );
  }
}

/// Optimized ListView that automatically adjusts cache extent for device performance
class OptimizedListView extends StatelessWidget {
  final int? itemCount;
  final IndexedWidgetBuilder? itemBuilder;
  final List<Widget>? children;
  final EdgeInsetsGeometry? padding;
  final ScrollController? controller;

  const OptimizedListView({
    super.key,
    this.itemCount,
    this.itemBuilder,
    this.children,
    this.padding,
    this.controller,
  }) : assert(
         (itemCount != null && itemBuilder != null) || children != null,
         'Either itemCount/itemBuilder or children must be provided',
       );

  @override
  Widget build(BuildContext context) {
    // Get optimized cache extent based on device tier
    final cacheExtent = DevicePerformance.getCacheExtent(context);
    // Get optimized scroll physics for high refresh rate devices
    final physics = DevicePerformance.getScrollPhysics(context);
    
    if (itemCount != null && itemBuilder != null) {
      return ListView.builder(
        padding: padding,
        controller: controller,
        cacheExtent: cacheExtent,
        physics: physics,
        itemCount: itemCount,
        itemBuilder: itemBuilder!,
      );
    } else {
      return ListView(
        padding: padding,
        controller: controller,
        cacheExtent: cacheExtent,
        physics: physics,
        children: children!,
      );
    }
  }
}

