import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

import 'firebase_config.dart';

/// True only when Firebase started correctly. The rest of Fritter works
/// without it, so a missing or wrong config never crashes the app.
bool firebaseReady = false;

Future<void> initFirebase() async {
  try {
    final options = kIsWeb ? webOptions : androidOptions;
    if (options.apiKey.startsWith('PASTE')) return; // not configured yet
    await Firebase.initializeApp(options: options);
    firebaseReady = true;
  } catch (e) {
    debugPrint('Firebase did not start: $e');
  }
}
