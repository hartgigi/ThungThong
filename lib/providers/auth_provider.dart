import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/cache_service.dart';
import '../models/user_model.dart';

class AuthProvider with ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  UserModel? _user;
  bool _isLoading = false;
  StreamSubscription<User?>? _authStateSubscription;
  StreamSubscription<DocumentSnapshot>? _userDataSubscription;
  bool _isDisposed = false;

  UserModel? get user => _user;
  bool get isLoading => _isLoading;
  bool get isAuthenticated => _user != null;

  AuthProvider() {
    _init();
    // โหลด user จาก session ที่มีอยู่ทันที (ถ้ามี)
    _loadCurrentUser();
  }

  // โหลด user จาก Firebase Auth currentUser ทันทีเมื่อ app เริ่มต้น
  Future<void> _loadCurrentUser() async {
    try {
      final currentUser = _authService.currentUser;
      if (currentUser != null && !_isDisposed) {
        // โหลดจาก cache ก่อน (offline-first)
        final cachedUser = await CacheService().getCachedUser();
        if (cachedUser != null && cachedUser.uid == currentUser.uid) {
          _user = cachedUser;
          if (!_isDisposed) {
            notifyListeners();
          }
          debugPrint('✅ [Auth] Loaded user from cache');
        }
        
        // พยายามโหลด user จาก Firestore (update cache)
        try {
          _user = await _authService.getUserFromFirestore(currentUser.uid);
          if (_user != null) {
            // Cache user data
            await CacheService().cacheUser(_user!);
          }
          if (!_isDisposed) {
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Error loading current user from Firestore: $e');
          // ถ้าโหลดไม่ได้และไม่มี cache ให้ retry อีกครั้ง
          if (_user == null) {
            await Future.delayed(const Duration(milliseconds: 1000));
            if (!_isDisposed && _authService.currentUser != null) {
              try {
                _user = await _authService.getUserFromFirestore(currentUser.uid);
                if (_user != null) {
                  await CacheService().cacheUser(_user!);
                }
                if (!_isDisposed) {
                  notifyListeners();
                }
              } catch (e2) {
                debugPrint('Error loading current user after retry: $e2');
                // ถ้ายังโหลดไม่ได้ ให้ใช้ cache (ถ้ามี)
                if (_user == null && cachedUser != null) {
                  _user = cachedUser;
                  if (!_isDisposed) {
                    notifyListeners();
                  }
                }
              }
            }
          }
        }
      }
    } catch (e) {
      debugPrint('Error in _loadCurrentUser: $e');
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
    }
  }

  void _init() {
    // Cancel existing subscription if any
    _authStateSubscription?.cancel();
    _userDataSubscription?.cancel();

    // Listen to auth state changes with proper error handling
    _authStateSubscription = _authService.authStateChanges.listen(
      (User? firebaseUser) async {
        if (_isDisposed) return;

        try {
          if (firebaseUser != null) {
            // ใช้ try-catch เพื่อป้องกัน error เมื่อมีหลายเครื่อง
            try {
              _user = await _authService.getUserFromFirestore(firebaseUser.uid);
              
              // Cache user data
              if (_user != null) {
                await CacheService().cacheUser(_user!);
              }

              // เริ่ม real-time sync สำหรับ user data
              _startUserDataSync(firebaseUser.uid);
            } catch (e) {
              debugPrint('Error loading user from Firestore: $e');
              
              // โหลดจาก cache ก่อน
              final cachedUser = await CacheService().getCachedUser();
              if (cachedUser != null && cachedUser.uid == firebaseUser.uid) {
                _user = cachedUser;
                if (!_isDisposed) {
                  notifyListeners();
                }
                debugPrint('✅ [Auth] Using cached user data');
              }
              
              // Retry อีกครั้ง
              await Future.delayed(const Duration(milliseconds: 500));
              if (!_isDisposed && _authService.currentUser != null) {
                try {
                  _user = await _authService.getUserFromFirestore(
                    firebaseUser.uid,
                  );
                  if (_user != null) {
                    await CacheService().cacheUser(_user!);
                    _startUserDataSync(firebaseUser.uid);
                  }
                } catch (e2) {
                  debugPrint('Error loading user after retry: $e2');
                  // ถ้าโหลดไม่ได้ ให้ใช้ cache (ถ้ามี)
                  if (_user == null && cachedUser != null) {
                    _user = cachedUser;
                  }
                }
              } else {
                if (_user == null && cachedUser != null) {
                  _user = cachedUser;
                }
              }
            }
          } else {
            // หยุด sync เมื่อ logout
            _userDataSubscription?.cancel();
            _userDataSubscription = null;
            _user = null;
          }

          if (!_isDisposed) {
            notifyListeners();
          }
        } catch (e) {
          debugPrint('Error in auth state listener: $e');
          // ไม่ throw error เพื่อไม่ให้แอปเด้ง
        }
      },
      onError: (error) {
        debugPrint('Auth state stream error: $error');
        // ไม่ throw error เพื่อไม่ให้แอปเด้ง
        // พยายามโหลด currentUser อีกครั้ง
        if (!_isDisposed) {
          _loadCurrentUser();
        }
      },
      cancelOnError: false, // ไม่ cancel stream เมื่อมี error
    );
  }

  // Real-time sync สำหรับ user data (sync ข้อมูลระหว่างหลายเครื่อง)
  void _startUserDataSync(String userId) {
    // Cancel existing subscription if any
    _userDataSubscription?.cancel();

    // Listen to user document changes in real-time
    _userDataSubscription = _firestore
        .collection('users')
        .doc(userId)
        .snapshots()
        .listen(
          (DocumentSnapshot doc) async {
            if (_isDisposed) return;

            try {
              if (doc.exists && doc.data() != null) {
                // อัปเดต user data จาก Firestore (sync จากเครื่องอื่น)
                final updatedUser = UserModel.fromMap(
                  doc.data() as Map<String, dynamic>,
                );

                // ตรวจสอบว่าข้อมูลเปลี่ยนหรือไม่
                if (_user?.uid != updatedUser.uid ||
                    _user?.email != updatedUser.email ||
                    _user?.displayName != updatedUser.displayName ||
                    _user?.role != updatedUser.role ||
                    _user?.restaurantId != updatedUser.restaurantId) {
                  _user = updatedUser;
                  // Update cache
                  await CacheService().cacheUser(updatedUser);
                  debugPrint('🔄 User data synced from another device');

                  if (!_isDisposed) {
                    notifyListeners();
                  }
                }
              } else {
                // ถ้า document ถูกลบ ให้ clear user
                _user = null;
                if (!_isDisposed) {
                  notifyListeners();
                }
              }
            } catch (e) {
              debugPrint('Error syncing user data: $e');
              // ไม่ throw error เพื่อไม่ให้แอปเด้ง
            }
          },
          onError: (error) {
            debugPrint('User data sync error: $error');
            // ไม่ throw error เพื่อไม่ให้แอปเด้ง
          },
          cancelOnError: false,
        );
  }

  Future<void> signInWithEmail(String email, String password) async {
    if (_isDisposed) return;

    _isLoading = true;
    notifyListeners();

    try {
      final credential = await _authService.signInWithEmail(email, password);
      if (credential?.user != null) {
        // โหลด user (มี timeout และ retry อยู่แล้วใน auth_service)
        _user = await _authService.getUserFromFirestore(credential!.user!.uid);
        
        // Cache user data
        if (_user != null) {
          await CacheService().cacheUser(_user!);
        }

        // ถ้ายังโหลดไม่ได้ ให้ refresh user อีกครั้ง
        if (_user == null && !_isDisposed) {
          await refreshUser();
        }
      }
    } catch (e) {
      debugPrint('Error in signInWithEmail: $e');
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> registerWithEmail(
    String email,
    String password,
    String displayName,
  ) async {
    _isLoading = true;
    notifyListeners();

    try {
      final credential = await _authService.registerWithEmail(
        email,
        password,
        displayName,
      );
      if (credential?.user != null) {
        // User will be saved after role selection
      }
    } catch (e) {
      rethrow;
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> signInWithGoogle() async {
    if (_isDisposed) return;

    _isLoading = true;
    notifyListeners();

    try {
      final credential = await _authService.signInWithGoogle();
      if (credential?.user != null) {
        // Retry หลายครั้งเพื่อให้แน่ใจว่าโหลด user สำเร็จ
        int retries = 3;
        while (retries > 0 && !_isDisposed) {
          try {
            _user = await _authService.getUserFromFirestore(
              credential!.user!.uid,
            );
            if (_user != null) {
              // Cache user data
              await CacheService().cacheUser(_user!);
              break; // ถ้าโหลดสำเร็จแล้วให้ออกจาก loop
            }
          } catch (e) {
            debugPrint(
              'Error loading user after Google sign in (retry ${4 - retries}): $e',
            );
            retries--;
            if (retries > 0) {
              await Future.delayed(const Duration(milliseconds: 500));
            }
          }
        }

        // ถ้ายังโหลดไม่ได้ ให้ refresh user อีกครั้ง
        if (_user == null && !_isDisposed) {
          await refreshUser();
        }
      }
    } catch (e) {
      debugPrint('Error in signInWithGoogle: $e');
      rethrow;
    } finally {
      if (!_isDisposed) {
        _isLoading = false;
        notifyListeners();
      }
    }
  }

  Future<void> saveUserRole(UserRole role, {String? restaurantId}) async {
    if (_isDisposed) return;

    try {
      final currentUser = _authService.currentUser;
      if (currentUser != null) {
        await _authService.saveUserToFirestore(
          currentUser,
          role,
          restaurantId: restaurantId,
        );
        _user = await _authService.getUserFromFirestore(currentUser.uid);
        if (!_isDisposed) {
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error saving user role: $e');
      rethrow; // Re-throw เพราะเป็น critical operation
    }
  }

  Future<void> signOut() async {
    await _authService.signOut();
    _user = null;
    notifyListeners();
  }

  Future<void> refreshUser() async {
    if (_isDisposed) return;

    try {
      final currentUser = _authService.currentUser;
      if (currentUser != null) {
        _user = await _authService.getUserFromFirestore(currentUser.uid);
        if (_user != null) {
          await CacheService().cacheUser(_user!);
        }
        if (!_isDisposed) {
          notifyListeners();
        }
      }
    } catch (e) {
      debugPrint('Error refreshing user: $e');
      // ถ้าโหลดไม่ได้ ให้ใช้ cache
      final cachedUser = await CacheService().getCachedUser();
      if (cachedUser != null && _authService.currentUser?.uid == cachedUser.uid) {
        _user = cachedUser;
        if (!_isDisposed) {
          notifyListeners();
        }
      }
      // ไม่ throw error เพื่อไม่ให้แอปเด้ง
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _authStateSubscription?.cancel();
    _authStateSubscription = null;
    _userDataSubscription?.cancel();
    _userDataSubscription = null;
    super.dispose();
  }
}
