// File generated using FlutterFire CLI.
// For more information, see: https://firebase.flutter.dev/docs/cli

import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

/// Default [FirebaseOptions] for use with your Firebase apps.
///
/// Example:
/// ```dart
/// import 'firebase_options.dart';
/// // ...
/// await Firebase.initializeApp(
///   options: DefaultFirebaseOptions.currentPlatform,
/// );
/// ```
class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (kIsWeb) {
      return web;
    }
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        return android;
      case TargetPlatform.iOS:
        return ios;
      case TargetPlatform.macOS:
        return macos;
      case TargetPlatform.windows:
        return windows;
      case TargetPlatform.linux:
        throw UnsupportedError(
          'DefaultFirebaseOptions have not been configured for linux - '
          'you can reconfigure this by running the FlutterFire CLI again.',
        );
      default:
        throw UnsupportedError(
          'DefaultFirebaseOptions are not supported for this platform.',
        );
    }
  }

  static const FirebaseOptions web = FirebaseOptions(
    apiKey: 'AIzaSyCDwp-5201W5kwNFWBwjwe4Sy9zUbDZU8o',
    appId: '1:899953020880:web:dc659e400bcffe2bb773d5',
    messagingSenderId: '899953020880',
    projectId: 'newapp-72003',
    authDomain: 'newapp-72003.firebaseapp.com',
    storageBucket: 'newapp-72003.firebasestorage.app',
    measurementId: 'G-NQTMHD1GHL',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyCwhBXswdTby2osvGwns4FQVwueG-irGoY',
    appId: '1:899953020880:android:c87b97b734b4b974b773d5',
    messagingSenderId: '899953020880',
    projectId: 'newapp-72003',
    storageBucket: 'newapp-72003.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyDhGyVKsuDeqBxptZtA_kvLrDamTbUay9s',
    appId: '1:899953020880:ios:f2b89c54df2f78adb773d5',
    messagingSenderId: '899953020880',
    projectId: 'newapp-72003',
    storageBucket: 'newapp-72003.firebasestorage.app',
    androidClientId: '899953020880-a5hjv89j7a55r80tc96n2r4o4r2rj4s0.apps.googleusercontent.com',
    iosClientId: '899953020880-h4jkqjr37pgnf6r1irr49sucjkh2uf6u.apps.googleusercontent.com',
    iosBundleId: 'com.example.myApp',
  );

  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyDhGyVKsuDeqBxptZtA_kvLrDamTbUay9s',
    appId: '1:899953020880:ios:f2b89c54df2f78adb773d5',
    messagingSenderId: '899953020880',
    projectId: 'newapp-72003',
    storageBucket: 'newapp-72003.firebasestorage.app',
    androidClientId: '899953020880-a5hjv89j7a55r80tc96n2r4o4r2rj4s0.apps.googleusercontent.com',
    iosClientId: '899953020880-h4jkqjr37pgnf6r1irr49sucjkh2uf6u.apps.googleusercontent.com',
    iosBundleId: 'com.example.myApp',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyCDwp-5201W5kwNFWBwjwe4Sy9zUbDZU8o',
    appId: '1:899953020880:web:144299a8d47b7714b773d5',
    messagingSenderId: '899953020880',
    projectId: 'newapp-72003',
    authDomain: 'newapp-72003.firebaseapp.com',
    storageBucket: 'newapp-72003.firebasestorage.app',
    measurementId: 'G-JS46J3Q9J7',
  );

}