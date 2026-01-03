import 'tts_service_stub.dart'
    if (dart.library.io) 'tts_service_io.dart'
    if (dart.library.html) 'tts_service_web.dart';

class TtsService {
  static Future<void> speak(String text, {String? language}) async {
    await platformSpeak(text, language: language ?? 'th-TH');
  }

  static Future<void> stop() async {
    await platformStop();
  }
}

