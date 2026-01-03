import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, debugPrint;
import '../models/user_model.dart';
import 'network_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  // ตั้งค่าให้รองรับหลาย session/device
  // Firebase Auth รองรับหลาย session อยู่แล้ว แต่เราต้องจัดการ error handling ให้ดี

  // ตั้งค่า GoogleSignIn ตาม platform
  // สำหรับ Android: ไม่ต้องระบุ clientId (จะใช้จาก google-services.json)
  // สำหรับ iOS: ใช้ Client ID จาก GoogleService-Info.plist
  // สำหรับ Web: ใช้ meta tag ใน index.html
  final GoogleSignIn _googleSignIn = GoogleSignIn(
    // ระบุ clientId เฉพาะ iOS เท่านั้น
    // สำหรับ Android จะใช้จาก google-services.json อัตโนมัติ
    // สำหรับ Web จะใช้จาก meta tag ใน index.html
    clientId:
        defaultTargetPlatform == TargetPlatform.iOS ||
            defaultTargetPlatform == TargetPlatform.macOS
        ? '899953020880-h4jkqjr37pgnf6r1irr49sucjkh2uf6u.apps.googleusercontent.com'
        : null,
    // ระบุ scopes ที่ต้องการ
    scopes: <String>['email', 'profile'],
    // ตั้งค่าให้ sign in แบบ interactive (ไม่ใช้ cached account)
    forceCodeForRefreshToken: false,
  );

  // Get current user
  User? get currentUser => _auth.currentUser;

  // Auth state stream
  Stream<User?> get authStateChanges => _auth.authStateChanges();

  // Sign in with email and password with timeout and retry
  Future<UserCredential?> signInWithEmail(String email, String password) async {
    // ตรวจสอบการเชื่อมต่อก่อน
    final networkService = NetworkService();
    final isConnected = await networkService.checkConnection();
    if (!isConnected) {
      final connected = await networkService.waitForConnection(
        timeout: const Duration(seconds: 10),
      );
      if (!connected) {
        throw Exception(
          'ไม่สามารถเชื่อมต่ออินเทอร์เน็ตได้ กรุณาตรวจสอบการเชื่อมต่อ',
        );
      }
    }

    return await retryWithBackoff<UserCredential>(
      operation: () => withTimeout<UserCredential>(
        () =>
            _auth.signInWithEmailAndPassword(email: email, password: password),
        timeout: const Duration(seconds: 15),
        timeoutMessage: 'การเข้าสู่ระบบใช้เวลานานเกินไป กรุณาลองอีกครั้ง',
      ),
      maxRetries: 3,
      initialDelay: const Duration(milliseconds: 500),
      shouldRetry: (error) {
        // Retry ถ้าเป็น network error หรือ timeout
        final errorStr = error.toString().toLowerCase();
        return errorStr.contains('network') ||
            errorStr.contains('timeout') ||
            errorStr.contains('unavailable') ||
            errorStr.contains('deadline');
      },
    ).catchError((e) {
      debugPrint('Sign in error: $e');
      throw Exception(
        'เกิดข้อผิดพลาดในการเข้าสู่ระบบ: ${e.toString().replaceAll('Exception: ', '')}',
      );
    });
  }

  // Register with email and password
  Future<UserCredential?> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      // Update display name
      await credential.user?.updateDisplayName(displayName);

      return credential;
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการสมัครสมาชิก: $e');
    }
  }

  // Sign in with Google with timeout and retry
  Future<UserCredential?> signInWithGoogle() async {
    // ตรวจสอบการเชื่อมต่อก่อน
    final networkService = NetworkService();
    final isConnected = await networkService.checkConnection();
    if (!isConnected) {
      final connected = await networkService.waitForConnection(
        timeout: const Duration(seconds: 10),
      );
      if (!connected) {
        throw Exception(
          'ไม่สามารถเชื่อมต่ออินเทอร์เน็ตได้ กรุณาตรวจสอบการเชื่อมต่อ',
        );
      }
    }

    try {
      // Step 1: Google Sign In (อาจใช้เวลานานบน WiFi ที่ช้า)
      final GoogleSignInAccount? googleUser =
          await withTimeout<GoogleSignInAccount?>(
            () => _googleSignIn.signIn(),
            timeout: const Duration(seconds: 30),
            timeoutMessage:
                'การเข้าสู่ระบบด้วย Google ใช้เวลานานเกินไป กรุณาลองอีกครั้ง',
          );

      if (googleUser == null) {
        // User cancelled
        return null;
      }

      // Step 2: Get authentication
      final GoogleSignInAuthentication googleAuth =
          await withTimeout<GoogleSignInAuthentication>(
            () => googleUser.authentication,
            timeout: const Duration(seconds: 15),
            timeoutMessage: 'การยืนยันตัวตนใช้เวลานานเกินไป กรุณาลองอีกครั้ง',
          );

      // Step 3: Create credential
      final credential = GoogleAuthProvider.credential(
        accessToken: googleAuth.accessToken,
        idToken: googleAuth.idToken,
      );

      // Step 4: Sign in with credential (มี retry mechanism)
      return await retryWithBackoff<UserCredential>(
        operation: () => withTimeout<UserCredential>(
          () => _auth.signInWithCredential(credential),
          timeout: const Duration(seconds: 15),
          timeoutMessage: 'การเข้าสู่ระบบใช้เวลานานเกินไป กรุณาลองอีกครั้ง',
        ),
        maxRetries: 3,
        initialDelay: const Duration(milliseconds: 500),
        shouldRetry: (error) {
          final errorStr = error.toString().toLowerCase();
          return errorStr.contains('network') ||
              errorStr.contains('timeout') ||
              errorStr.contains('unavailable') ||
              errorStr.contains('deadline') ||
              errorStr.contains('connection');
        },
      );
    } catch (e) {
      debugPrint('Google Sign In error: $e');
      // จัดการ error messages ให้เข้าใจง่ายขึ้น
      final errorStr = e.toString().toLowerCase();
      if (errorStr.contains('sign_in_canceled') ||
          errorStr.contains('cancelled')) {
        return null; // User cancelled, ไม่ต้อง throw error
      }
      if (errorStr.contains('network') || errorStr.contains('timeout')) {
        throw Exception(
          'ไม่สามารถเชื่อมต่อได้ กรุณาตรวจสอบการเชื่อมต่ออินเทอร์เน็ต',
        );
      }
      throw Exception(
        'เกิดข้อผิดพลาดในการเข้าสู่ระบบด้วย Google: ${e.toString().replaceAll('Exception: ', '')}',
      );
    }
  }

  // Save user to Firestore with merge to prevent conflicts
  Future<void> saveUserToFirestore(
    User user,
    UserRole role, {
    String? restaurantId,
  }) async {
    try {
      final userModel = UserModel(
        uid: user.uid,
        email: user.email ?? '',
        displayName: user.displayName,
        photoUrl: user.photoURL,
        role: role,
        restaurantId: restaurantId,
        createdAt: DateTime.now(),
      );

      // ใช้ merge: true เพื่อป้องกัน conflict เมื่อมีหลายเครื่อง
      await _firestore
          .collection('users')
          .doc(user.uid)
          .set(userModel.toMap(), SetOptions(merge: true));
    } catch (e) {
      debugPrint('Error saving user to Firestore: $e');
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
      // แต่ถ้าเป็น critical error อาจต้อง throw
      if (e.toString().contains('permission-denied')) {
        throw Exception('เกิดข้อผิดพลาดในการบันทึกข้อมูลผู้ใช้: $e');
      }
    }
  }

  // Get user from Firestore with retry mechanism and timeout
  Future<UserModel?> getUserFromFirestore(String uid) async {
    try {
      return await retryWithBackoff<UserModel?>(
        operation: () => withTimeout<UserModel?>(
          () async {
            // ใช้ cache ก่อน แล้วค่อย fetch จาก server
            final doc = await _firestore
                .collection('users')
                .doc(uid)
                .get(const GetOptions(source: Source.serverAndCache));
            if (doc.exists && doc.data() != null) {
              return UserModel.fromMap(doc.data()!);
            }
            return null;
          },
          timeout: const Duration(seconds: 10),
          timeoutMessage: 'การโหลดข้อมูลผู้ใช้ใช้เวลานานเกินไป',
        ),
        maxRetries: 3,
        initialDelay: const Duration(milliseconds: 500),
        shouldRetry: (error) {
          final errorStr = error.toString().toLowerCase();
          return errorStr.contains('network') ||
              errorStr.contains('timeout') ||
              errorStr.contains('unavailable') ||
              errorStr.contains('deadline');
        },
      );
    } catch (e) {
      debugPrint('Error loading user from Firestore after retries: $e');
      // พยายามใช้ cache เท่านั้น
      try {
        final doc = await _firestore
            .collection('users')
            .doc(uid)
            .get(const GetOptions(source: Source.cache));
        if (doc.exists && doc.data() != null) {
          debugPrint('✅ Loaded user from cache');
          return UserModel.fromMap(doc.data()!);
        }
      } catch (cacheError) {
        debugPrint('Cache read error: $cacheError');
      }
      return null;
    }
  }

  // Sign out
  Future<void> signOut() async {
    try {
      await _googleSignIn.signOut();
      await _auth.signOut();
    } catch (e) {
      throw Exception('เกิดข้อผิดพลาดในการออกจากระบบ: $e');
    }
  }
}
