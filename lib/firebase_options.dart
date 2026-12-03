// File placeholder for FlutterFire configuration.
// Replace this file by running: flutterfire configure
//
// See Firebase setup instructions in README or the setup notes provided.
import 'package:firebase_core/firebase_core.dart' show FirebaseOptions;
import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, kIsWeb, TargetPlatform;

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
    apiKey: 'AIzaSyBnl825JWPe3705LBpd6ak3BRavIjpBgt4',
    appId: '1:963230510836:web:dcd1401a5eac5f504a78a1',
    messagingSenderId: '963230510836',
    projectId: 'loop-and-lace',
    authDomain: 'loop-and-lace.firebaseapp.com',
    storageBucket: 'loop-and-lace.firebasestorage.app',
    measurementId: 'G-3GXX0N7BNE',
  );

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyDgdTprPmqs9LkZK0sQhIkdR4LtdgkYZn4',
    appId: '1:963230510836:android:8c375de1d2eb6b874a78a1',
    messagingSenderId: '963230510836',
    projectId: 'loop-and-lace',
    storageBucket: 'loop-and-lace.firebasestorage.app',
  );
  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyBTchC53eX6Zct3C9WQkA3qGf4wwlXFFuQ',
    appId: '1:963230510836:ios:111599dd5af173024a78a1',
    messagingSenderId: '963230510836',
    projectId: 'loop-and-lace',
    storageBucket: 'loop-and-lace.firebasestorage.app',
    iosBundleId: 'com.loopandlace.loopAndLace',
  );
  static const FirebaseOptions macos = FirebaseOptions(
    apiKey: 'AIzaSyBTchC53eX6Zct3C9WQkA3qGf4wwlXFFuQ',
    appId: '1:963230510836:ios:111599dd5af173024a78a1',
    messagingSenderId: '963230510836',
    projectId: 'loop-and-lace',
    storageBucket: 'loop-and-lace.firebasestorage.app',
    iosBundleId: 'com.loopandlace.loopAndLace',
  );

  static const FirebaseOptions windows = FirebaseOptions(
    apiKey: 'AIzaSyBnl825JWPe3705LBpd6ak3BRavIjpBgt4',
    appId: '1:963230510836:web:2643a3cc0d7bd5a04a78a1',
    messagingSenderId: '963230510836',
    projectId: 'loop-and-lace',
    authDomain: 'loop-and-lace.firebaseapp.com',
    storageBucket: 'loop-and-lace.firebasestorage.app',
    measurementId: 'G-3KFENSSGEC',
  );
}
