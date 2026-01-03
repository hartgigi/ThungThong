import 'package:flutter/foundation.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'dart:io';

FlutterTts? _tts;
bool _isInitialized = false;

Future<FlutterTts> _getTts({String? language}) async {
  if (_tts == null) {
    debugPrint('🔧 Creating new TTS instance...');
    _tts = FlutterTts();
    
    // For Android, use shared instance (important for background playback)
    if (Platform.isAndroid) {
      try {
        await _tts!.setSharedInstance(true);
        debugPrint('✅ TTS shared instance set for Android');
      } catch (e) {
        debugPrint('⚠️ Could not set shared instance: $e');
      }
    }
  }
  
  if (!_isInitialized) {
    debugPrint('🔧 Initializing TTS...');
    // Set language with fallback
    final lang = language ?? 'th-TH';
    List<dynamic> languages = [];
    try {
      languages = await _tts!.getLanguages;
      debugPrint('📋 Available TTS languages: $languages');
    } catch (e) {
      debugPrint('⚠️ Error getting languages: $e');
    }
    
    String supportedLang = 'en-US'; // Default fallback
    if (languages.isNotEmpty) {
      if (languages.contains(lang)) {
        supportedLang = lang;
      } else if (languages.contains('th')) {
        supportedLang = 'th';
      } else if (languages.contains('th-TH')) {
        supportedLang = 'th-TH';
      } else {
        supportedLang = languages.first.toString();
      }
    }
    
    try {
      await _tts!.setLanguage(supportedLang);
      debugPrint('✅ TTS language set to: $supportedLang');
    } catch (e) {
      debugPrint('⚠️ Error setting language: $e, using default');
    }
    
    try {
      await _tts!.setSpeechRate(0.5); // Slower for clarity
      await _tts!.setVolume(1.0);
      await _tts!.setPitch(1.0);
      debugPrint('✅ TTS settings configured (rate: 0.5, volume: 1.0, pitch: 1.0)');
    } catch (e) {
      debugPrint('⚠️ Error setting TTS parameters: $e');
    }
    
    _isInitialized = true;
    debugPrint('✅ TTS initialized successfully');
  } else {
    debugPrint('ℹ️ TTS already initialized, reusing instance');
  }
  
  return _tts!;
}

Future<void> platformSpeak(String text, {String? language}) async {
  try {
    debugPrint('🔊 TTS attempting to speak: "$text"');
    
    // Get TTS instance and ensure it's initialized
    final tts = await _getTts(language: language);
    debugPrint('✅ TTS instance obtained');
    
    // Stop any ongoing speech first
    try {
      await tts.stop();
      debugPrint('🛑 Stopped any ongoing TTS');
    } catch (e) {
      debugPrint('ℹ️ No ongoing TTS to stop: $e');
    }
    
    // Wait a bit to ensure stop completes
    await Future.delayed(const Duration(milliseconds: 300));
    
    // CRITICAL: Ensure TTS is ready before speaking
    // Check if TTS engine is available
    try {
      final languages = await tts.getLanguages;
      debugPrint('📋 Available TTS languages: $languages');
    } catch (e) {
      debugPrint('⚠️ Could not get TTS languages: $e');
    }
    
    // Speak the text and await completion
    debugPrint('🗣️ Starting TTS speak...');
    final result = await tts.speak(text);
    debugPrint('📊 TTS speak result: $result (1=success, 0=failed)');
    
    if (result == 0) {
      debugPrint('⚠️ TTS speak returned 0 (failed) - trying again...');
      await Future.delayed(const Duration(milliseconds: 500));
      
      // Try to reinitialize TTS
      try {
        await tts.setLanguage(language ?? 'th-TH');
        await tts.setSpeechRate(0.5);
        await tts.setVolume(1.0);
        debugPrint('🔄 TTS reinitialized for retry');
      } catch (e) {
        debugPrint('⚠️ TTS reinit error: $e');
      }
      
      final retryResult = await tts.speak(text);
      debugPrint('📊 TTS retry result: $retryResult');
      
      if (retryResult == 0) {
        debugPrint('❌ TTS retry also failed - TTS may not be available');
      } else {
        debugPrint('✅ TTS retry succeeded');
      }
    } else {
      debugPrint('✅ TTS speak succeeded');
    }
  } catch (e, stackTrace) {
    debugPrint('❌ TTS error: $e');
    debugPrint('Stack trace: $stackTrace');
    
    // Final fallback: try one more time with minimal setup
    try {
      debugPrint('🔄 Final TTS fallback attempt...');
      final fallbackTts = FlutterTts();
      if (Platform.isAndroid) {
        await fallbackTts.setSharedInstance(true);
      }
      await fallbackTts.setLanguage('th-TH');
      await fallbackTts.setSpeechRate(0.5);
      await fallbackTts.setVolume(1.0);
      await fallbackTts.speak(text);
      debugPrint('✅ Final fallback TTS succeeded');
    } catch (e2) {
      debugPrint('❌ Final TTS fallback also failed: $e2');
    }
  }
}

Future<void> platformStop() async {
  try {
    await _tts?.stop();
  } catch (e) {
    debugPrint('TTS stop error: $e');
  }
}

