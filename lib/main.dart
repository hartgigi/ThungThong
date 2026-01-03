import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:provider/provider.dart';
import 'firebase_options.dart';
import 'providers/auth_provider.dart';
import 'providers/cart_provider.dart';
import 'providers/stock_filter_provider.dart';
import 'providers/printer_provider.dart';
import 'services/notification_service.dart';
import 'services/network_service.dart';
import 'services/offline_queue_service.dart';
import 'services/logger_service.dart';
import 'services/analytics_service.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'models/user_model.dart';
import 'theme/apple_theme.dart';
import 'utils/device_performance.dart';
import 'screens/auth/login_screen.dart';
import 'screens/auth/role_selection_screen.dart';
import 'screens/restaurant/restaurant_home_screen.dart';
import 'screens/customer/customer_home_screen.dart';
import 'screens/customer/web_guest_entry_screen.dart';
import 'screens/splash_screen.dart';

String _resolveInitialRoute() {
  if (kIsWeb) {
    final uri = Uri.base;
    final fragment = uri.fragment;
    if (fragment.startsWith('/guest')) {
      return '/guest';
    }
    if (fragment.contains('guest=1') || fragment.contains('guest=true')) {
      return '/guest';
    }
    final guestQuery = uri.queryParameters['guest'];
    if (guestQuery != null &&
        (guestQuery == '1' || guestQuery.toLowerCase() == 'true')) {
      return '/guest';
    }
    final path = uri.path;
    if (path.startsWith('/guest')) {
      return '/guest';
    }
  }
  return '/';
}

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Initialize performance optimizations
  // Flutter automatically uses the highest refresh rate available:
  // - High-end devices (120Hz displays) → 120 FPS
  // - Mid-range devices (60Hz displays) → 60 FPS
  // - Low-end devices → Optimized to maintain 50+ FPS
  DevicePerformance.initializeFramePolicy();

  // ตั้งค่า global error handler สำหรับ production
  // Integrate with Firebase Crashlytics
  FlutterError.onError = (FlutterErrorDetails details) {
    // ส่งไปยัง Firebase Crashlytics
    FirebaseCrashlytics.instance.recordFlutterFatalError(details);

    // ใน production mode ไม่แสดง error dialog
    if (kDebugMode) {
      FlutterError.presentError(details);
    }

    // Log error ด้วย production logger
    logger.error(
      'Flutter Error: ${details.exception}',
      error: details.exception,
      stackTrace: details.stack,
      data: {
        'library': details.library,
        'context': details.context?.toString(),
      },
    );

    // ไม่ throw error เพื่อไม่ให้แอปเด้ง
  };

  // ตั้งค่า error handler สำหรับ async errors (production-ready)
  // Integrate with Firebase Crashlytics
  PlatformDispatcher.instance.onError = (error, stack) {
    // ส่งไปยัง Firebase Crashlytics
    FirebaseCrashlytics.instance.recordError(error, stack, fatal: true);

    logger.error('Async Error: $error', error: error, stackTrace: stack);

    // ไม่ throw error เพื่อไม่ให้แอปเด้ง
    return true; // บอกว่าเราได้จัดการ error แล้ว
  };

  // Initialize Firebase
  try {
    await Firebase.initializeApp(
      options: DefaultFirebaseOptions.currentPlatform,
    );

    // ตั้งค่า Firestore สำหรับ production
    final firestore = FirebaseFirestore.instance;

    // เปิดใช้งาน persistence และ cache
    try {
      await firestore.enablePersistence(
        const PersistenceSettings(synchronizeTabs: true),
      );
    } catch (e) {
      // บน web อาจไม่รองรับ persistence
      debugPrint('Firestore persistence not available: $e');
    }

    // ตั้งค่า timeout และ retry settings สำหรับ production
    firestore.settings = const Settings(
      persistenceEnabled: true,
      cacheSizeBytes: Settings.CACHE_SIZE_UNLIMITED,
    );

    logger.info(
      'Firebase initialized with production settings',
      data: {
        'projectId': DefaultFirebaseOptions.currentPlatform.projectId,
        'persistenceEnabled': true,
      },
    );

    // Initialize Logger Service (for Crashlytics and Performance)
    await logger.initialize();
    logger.info('LoggerService initialized with Firebase integrations');

    // Initialize Analytics Service
    await analytics.initialize();
    logger.info('AnalyticsService initialized');
  } catch (e, stackTrace) {
    logger.error(
      'Firebase initialization failed',
      error: e,
      stackTrace: stackTrace,
      data: {
        'message': 'กรุณาตรวจสอบไฟล์ firebase_options.dart และตั้งค่า Firebase',
      },
    );
    // ไม่ throw error เพื่อไม่ให้แอปเด้ง แต่ log error
  }

  // Initialize Network Service
  try {
    await NetworkService().initialize();
    logger.info('NetworkService initialized successfully');
  } catch (e, stackTrace) {
    logger.error(
      'NetworkService initialization failed',
      error: e,
      stackTrace: stackTrace,
    );
  }

  // Initialize Offline Queue Service
  try {
    await OfflineQueueService().initialize();
    logger.info('OfflineQueueService initialized successfully');
  } catch (e, stackTrace) {
    logger.error(
      'OfflineQueueService initialization failed',
      error: e,
      stackTrace: stackTrace,
    );
  }

  // Initialize Notifications (skip on web)
  if (!kIsWeb) {
    try {
      await NotificationService().initialize();
      logger.info('NotificationService initialized successfully');
    } catch (e, stackTrace) {
      logger.error(
        'NotificationService initialization failed',
        error: e,
        stackTrace: stackTrace,
      );
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
    }
  }

  runApp(const MyApp());
}

class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    final resolvedInitialRoute = _resolveInitialRoute();

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProvider(create: (_) => CartProvider()),
        ChangeNotifierProvider(create: (_) => StockFilterProvider()),
        ChangeNotifierProxyProvider<AuthProvider, PrinterProvider>(
          create: (_) => PrinterProvider(),
          update: (_, auth, printer) {
            printer ??= PrinterProvider();
            unawaited(printer.attachRestaurant(auth.user?.restaurantId));
            return printer;
          },
        ),
      ],
      child: MaterialApp(
        title: 'Thungthong',
        debugShowCheckedModeBanner: false,
        theme: AppleThemeData.lightTheme,
        initialRoute: resolvedInitialRoute,
        onGenerateRoute: (settings) {
          final name = settings.name ?? '/';

          if (name.startsWith('/guest')) {
            return MaterialPageRoute(
              builder: (context) => const WebGuestEntryScreen(),
              settings: settings,
            );
          }

          switch (name) {
            case '/':
            case '/home':
              // สำหรับ web ใช้ AuthWrapper, สำหรับ mobile ใช้ SplashScreen
              if (kIsWeb) {
                return MaterialPageRoute(
                  builder: (context) => const AuthWrapper(),
                  settings: settings,
                );
              } else {
                return MaterialPageRoute(
                  builder: (context) => const SplashScreen(),
                  settings: settings,
                );
              }
            case '/login':
              return MaterialPageRoute(
                builder: (context) => const LoginScreen(),
                settings: settings,
              );
            default:
              if (kIsWeb) {
                return MaterialPageRoute(
                  builder: (context) => const AuthWrapper(),
                  settings: settings,
                );
              } else {
                return MaterialPageRoute(
                  builder: (context) => const SplashScreen(),
                  settings: settings,
                );
              }
          }
        },
      ),
    );
  }
}

class AuthWrapper extends StatelessWidget {
  const AuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    return Consumer<AuthProvider>(
      builder: (context, authProvider, _) {
        // Show loading while checking auth state
        if (authProvider.isLoading) {
          return const Scaffold(
            body: Center(child: CircularProgressIndicator()),
          );
        }

        // If not authenticated, show login screen
        if (!authProvider.isAuthenticated) {
          return const LoginScreen();
        }

        final user = authProvider.user;

        // If user exists but no role, show role selection
        if (user == null) {
          return const RoleSelectionScreen();
        }

        // Navigate based on user role
        switch (user.role) {
          case UserRole.restaurant:
            return const RestaurantHomeScreen();
          case UserRole.customer:
            return const CustomerHomeScreen();
        }
      },
    );
  }
}
