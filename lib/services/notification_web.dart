// Web implementation
import 'dart:html' as html;
import 'package:flutter/foundation.dart';

Future<void> requestWebNotificationPermission() async {
  try {
    // Use dynamic to access JavaScript Notification API
    // ignore: avoid_dynamic_calls
    final window = html.window as dynamic;
    // ignore: avoid_dynamic_calls, non_constant_identifier_names
    final notification = window.Notification;

    if (notification != null) {
      // ignore: avoid_dynamic_calls
      final permission = notification.permission;
      if (permission == 'default') {
        // ignore: avoid_dynamic_calls
        await notification.requestPermission();
      }
    }
  } catch (e) {
    debugPrint('Web notification permission error: $e');
  }
}

Future<void> showWebNotification(String title, String body) async {
  try {
    // Use dynamic to access JavaScript Notification API
    // ignore: avoid_dynamic_calls
    final window = html.window as dynamic;
    // ignore: avoid_dynamic_calls, non_constant_identifier_names
    final notification = window.Notification;

    if (notification == null) {
      debugPrint('Browser does not support notifications');
      return;
    }

    // ignore: avoid_dynamic_calls
    var permission = notification.permission;
    if (permission == 'default') {
      // ignore: avoid_dynamic_calls
      permission = await notification.requestPermission();
      if (permission != 'granted') {
        debugPrint('Notification permission denied');
        return;
      }
    }

    if (permission == 'granted') {
      // ignore: avoid_dynamic_calls
      // For iOS Safari/Chrome: sound will play automatically via playWebSound()
      // Icon path: use app icon from web/icons or favicon
      notification(title, {
        'body': body,
        'icon': '/icons/notification-icon-192.png', // ใช้ ThungThong icon
        'badge': '/icons/notification-icon-192.png',
        'tag': 'order-notification', // Allow replacing previous notifications
        'requireInteraction': false, // Auto-dismiss
      });
      debugPrint('✅ Web notification shown');

      // CRITICAL: Play sound for web (works on iOS Safari/Chrome too)
      // This ensures sound plays on all web browsers including iOS
      playWebSound().catchError((e) {
        debugPrint('⚠️ Web sound play error (non-critical): $e');
      });
    }
  } catch (e) {
    debugPrint('❌ Web notification error: $e');
  }
}

Future<void> playWebSound() async {
  try {
    const beepData =
        'UklGRgQWAABXQVZFZm10IBAAAAABAAEAQB8AAIA+AAACABAAZGF0YeAVAAAAAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrgAAllG7fSpwHi9y2O6TA4FhqPf3PEv6e9BzgDYr4HOYQoCyovXvlUS7eQJ3qj0E6GGdAYBhnQToqj0Cd7t5lUT177KiQoBzmCvggDbQc/p7PEv392GoA4Huk3LYHi8qcLt9llEAAGquRYLWj+LQjicSbP1+n1cJCMS0BoQwjIDJ1R+NZ75/Tl0LEGu7RYb+iFbC/BefYv9/n2L8F1bC/ohFhmu7CxBOXb5/jWfVH4DJMIwGhMS0CQifV/1+EmyOJ+LQ1o9FgmquAACWUbt9KnAeL3LY7pMDgWGo9/c8S/p70HOANivgc5hCgLKi9e+VRLt5AneqPQToYZ0BgGGdBOiqPQJ3u3mVRPXvsqJCgHOYK+CANtBz+ns8S/f3YagDge6TctgeLypwu32WUQAAaq5FgtaP4tCOJxJs/X6fVwkIxLQGhDCMgMnVH41nvn9OXQsQa7tFhv6IVsL8F59i/3+fYvwXVsL+iEWGa7sLEE5dvn+NZ9UfgMkwjAaExLQJCJ9X/X4SbI4n4tDWj0WCaq4AAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrgAAllG7fSpwHi9y2O6TA4FhqPf3PEv6e9BzgDYr4HOYQoCyovXvlUS7eQJ3qj0E6GGdAYBhnQToqj0Cd7t5lUT177KiQoBzmCvggDbQc/p7PEv392GoA4Huk3LYHi8qcLt9llEAAGquRYLWj+LQjicSbP1+n1cJCMS0BoQwjIDJ1R+NZ75/Tl0LEGu7RYb+iFbC/BefYv9/n2L8F1bC/ohFhmu7CxBOXb5/jWfVH4DJMIwGhMS0CQifV/1+EmyOJ+LQ1o9FgmquAACWUbt9KnAeL3LY7pMDgWGo9/c8S/p70HOANivgc5hCgLKi9e+VRLt5AneqPQToYZ0BgGGdBOiqPQJ3u3mVRPXvsqJCgHOYK+CANtBz+ns8S/f3YagDge6TctgeLypwu32WUQAAaq5FgtaP4tCOJxJs/X6fVwkIxLQGhDCMgMnVH41nvn9OXQsQa7tFhv6IVsL8F59i/3+fYvwXVsL+iEWGa7sLEE5dvn+NZ9UfgMkwjAaExLQJCJ9X/X4SbI4n4tDWj0WCaq4AAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrgAAllG7fSpwHi9y2O6TA4FhqPf3PEv6e9BzgDYr4HOYQoCyovXvlUS7eQJ3qj0E6GGdAYBhnQToqj0Cd7t5lUT177KiQoBzmCvggDbQc/p7PEv392GoA4Huk3LYHi8qcLt9llEAAGquRYLWj+LQjicSbP1+n1cJCMS0BoQwjIDJ1R+NZ75/Tl0LEGu7RYb+iFbC/BefYv9/n2L8F1bC/ohFhmu7CxBOXb5/jWfVH4DJMIwGhMS0CQifV/1+EmyOJ+LQ1o9FgmquAACWUbt9KnAeL3LY7pMDgWGo9/c8S/p70HOANivgc5hCgLKi9e+VRLt5AneqPQToYZ0BgGGdBOiqPQJ3u3mVRPXvsqJCgHOYK+CANtBz+ns8S/f3YagDge6TctgeLypwu32WUQAAaq5FgtaP4tCOJxJs/X6fVwkIxLQGhDCMgMnVH41nvn9OXQsQa7tFhv6IVsL8F59i/3+fYvwXVsL+iEWGa7sLEE5dvn+NZ9UfgMkwjAaExLQJCJ9X/X4SbI4n4tDWj0WCaq4AAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrgAAllG7fSpwHi9y2O6TA4FhqPf3PEv6e9BzgDYr4HOYQoCyovXvlUS7eQJ3qj0E6GGdAYBhnQToqj0Cd7t5lUT177KiQoBzmCvggDbQc/p7PEv392GoA4Huk3LYHi8qcLt9llEAAGquRYLWj+LQjicSbP1+n1cJCMS0BoQwjIDJ1R+NZ75/Tl0LEGu7RYb+iFbC/BefYv9/n2L8F1bC/ohFhmu7CxBOXb5/jWfVH4DJMIwGhMS0CQifV/1+EmyOJ+LQ1o9FgmquAACWUbt9KnAeL3LY7pMDgWGo9/c8S/p70HOANivgc5hCgLKi9e+VRLt5AneqPQToYZ0BgGGdBOiqPQJ3u3mVRPXvsqJCgHOYK+CANtBz+ns8S/f3YagDge6TctgeLypwu32WUQAAaq5FgtaP4tCOJxJs/X6fVwkIxLQGhDCMgMnVH41nvn9OXQsQa7tFhv6IVsL8F59i/3+fYvwXVsL+iEWGa7sLEE5dvn+NZ9UfgMkwjAaExLQJCJ9X/X4SbI4n4tDWj0WCaq4AAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrgAAllG7fSpwHi9y2O6TA4FhqPf3PEv6e9BzgDYr4HOYQoCyovXvlUS7eQJ3qj0E6GGdAYBhnQToqj0Cd7t5lUT177KiQoBzmCvggDbQc/p7PEv392GoA4Huk3LYHi8qcLt9llEAAGquRYLWj+LQjicSbP1+n1cJCMS0BoQwjIDJ1R+NZ75/Tl0LEGu7RYb+iFbC/BefYv9/n2L8F1bC/ohFhmu7CxBOXb5/jWfVH4DJMIwGhMS0CQifV/1+EmyOJ+LQ1o9FgmquAACWUbt9KnAeL3LY7pMDgWGo9/c8S/p70HOANivgc5hCgLKi9e+VRLt5AneqPQToYZ0BgGGdBOiqPQJ3u3mVRPXvsqJCgHOYK+CANtBz+ns8S/f3YagDge6TctgeLypwu32WUQAAaq5FgtaP4tCOJxJs/X6fVwkIxLQGhDCMgMnVH41nvn9OXQsQa7tFhv6IVsL8F59i/3+fYvwXVsL+iEWGa7sLEE5dvn+NZ9UfgMkwjAaExLQJCJ9X/X4SbI4n4tDWj0WCaq4AAJZRu30qcB4vctjukwOBYaj39zxL+nvQc4A2K+BzmEKAsqL175VEu3kCd6o9BOhhnQGAYZ0E6Ko9Ane7eZVE9e+yokKAc5gr4IA20HP6ezxL9/dhqAOB7pNy2B4vKnC7fZZRAABqrkWC1o/i0I4nEmz9fp9XCQjEtAaEMIyAydUfjWe+f05dCxBru0WG/ohWwvwXn2L/f59i/BdWwv6IRYZruwsQTl2+f41n1R+AyTCMBoTEtAkIn1f9fhJsjifi0NaPRYJqrg==';

    // CRITICAL FIX: Await each audio play to ensure it actually plays
    // Play beep sound 3 times for web with proper delays
    for (int i = 0; i < 3; i++) {
      final audio = html.AudioElement()
        ..src = 'data:audio/wav;base64,$beepData'
        ..volume = 1.0
        ..preload = 'auto'; // Preload for faster playback

      try {
        // CRITICAL: Await play() to ensure audio actually starts
        await audio.play();
        debugPrint('🔊 Web sound beep ${i + 1}/3 played');

        // Wait for sound to complete before playing next (beep is ~0.5s)
        if (i < 2) {
          await Future.delayed(const Duration(milliseconds: 600));
        }
      } catch (e) {
        debugPrint('❌ Web sound play error (beep ${i + 1}/3): $e');
        // Continue to next beep even if one fails
      }
    }

    debugPrint('✅ Web sound playback completed');
  } catch (e) {
    debugPrint('❌ Web sound error: $e');
  }
}
