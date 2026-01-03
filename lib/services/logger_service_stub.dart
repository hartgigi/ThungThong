// Stub file for platforms where Firebase Crashlytics/Performance may not be available
// This file is used as fallback when packages are not installed

/// Stub for FirebaseCrashlytics
class FirebaseCrashlytics {
  static FirebaseCrashlytics get instance => FirebaseCrashlytics();
  Future<void> setCrashlyticsCollectionEnabled(bool enabled) async {}
  void recordFlutterFatalError(dynamic error) {}
  void recordError(
    dynamic error,
    dynamic stackTrace, {
    String? reason,
    List<String>? information,
    bool fatal = false,
  }) {}
}

/// Stub for FirebasePerformance
class FirebasePerformance {
  static FirebasePerformance get instance => FirebasePerformance();
  TraceStub newTrace(String name) => TraceStub();
}

/// Stub for Trace
class TraceStub {
  Future<void> start() async {}
  Future<void> stop() async {}
  Future<void> setMetric(String name, int value) async {}
  void putAttribute(String name, String value) {}
}
