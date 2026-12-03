import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import '../firebase_options.dart';

/// Handles safe Firebase initialization across FlutterFire generated options
/// and manual native configuration files (google-services.json / GoogleService-Info.plist).
class FirebaseInitializer {
  FirebaseInitializer._();

  static bool get isInitialized => Firebase.apps.isNotEmpty;

  static Future<bool> initialize() async {
    if (Firebase.apps.isNotEmpty) {
      return true;
    }

    try {
      final options = DefaultFirebaseOptions.currentPlatform;
      final hasConfiguredOptions = !options.apiKey.startsWith('YOUR_');

      if (hasConfiguredOptions) {
        await Firebase.initializeApp(options: options);
      } else {
        // Fallback to native configuration files (e.g. google-services.json)
        // when firebase_options.dart still contains placeholders.
        await Firebase.initializeApp();
      }
      return Firebase.apps.isNotEmpty;
    } catch (e) {
      debugPrint('Firebase initialization skipped or failed: $e');
      return false;
    }
  }
}
