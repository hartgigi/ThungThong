import 'package:flutter/foundation.dart';
import 'dart:html' as html;

bool _isTtsSupported() {
  try {
    return html.window.speechSynthesis != null;
  } catch (e) {
    return false;
  }
}

Future<void> platformSpeak(String text, {String? language}) async {
  try {
    debugPrint('🔊 [TTS Web] Attempting to speak: $text');
    
    if (!_isTtsSupported()) {
      debugPrint('⚠️ [TTS Web] TTS not supported on this browser');
      return;
    }
    
    final synth = html.window.speechSynthesis;
    if (synth == null) {
      debugPrint('⚠️ [TTS Web] speechSynthesis is null');
      return;
    }
    
    // Cancel any ongoing speech
    synth.cancel();
    
    // Wait a bit for cancel to complete
    await Future.delayed(const Duration(milliseconds: 100));
    
    final utterance = html.SpeechSynthesisUtterance(text);
    utterance.lang = language ?? 'th-TH';
    utterance.rate = 1.0;
    utterance.pitch = 1.0;
    utterance.volume = 1.0;
    
    // Add event handlers for better debugging
    bool hasError = false;
    bool hasStarted = false;
    
    utterance.onError.listen((event) {
      debugPrint('❌ [TTS Web] Utterance error occurred');
      hasError = true;
    });
    
    utterance.onStart.listen((_) {
      debugPrint('✅ [TTS Web] TTS started speaking');
      hasStarted = true;
    });
    
    utterance.onEnd.listen((_) {
      debugPrint('✅ [TTS Web] TTS finished speaking');
    });
    
    // Speak with timeout
    synth.speak(utterance);
    debugPrint('🔊 [TTS Web] speak() called, waiting for confirmation...');
    
    // Wait a bit to check if error occurred
    await Future.delayed(const Duration(milliseconds: 300));
    
    if (hasStarted) {
      debugPrint('✅ [TTS Web] TTS is speaking: $text');
    } else if (hasError) {
      debugPrint('❌ [TTS Web] TTS failed to start: $text');
    } else {
      debugPrint('⚠️ [TTS Web] TTS status unclear - may need user interaction first');
    }
  } catch (e, stackTrace) {
    debugPrint('❌ [TTS Web] TTS error: $e');
    debugPrint('   Stack trace: $stackTrace');
  }
}

Future<void> platformStop() async {
  try {
    html.window.speechSynthesis?.cancel();
  } catch (e) {
    debugPrint('TTS stop error: $e');
  }
}

