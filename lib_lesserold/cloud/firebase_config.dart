import 'package:firebase_core/firebase_core.dart';

/// Paste the values from your Firebase project here (see FIREBASE_STEPS.txt).
/// One set is for the web app (Chrome) and one for the Android app (phone).
const webOptions = FirebaseOptions(
  apiKey: 'PASTE_WEB_API_KEY',
  appId: 'PASTE_WEB_APP_ID',
  messagingSenderId: 'PASTE_SENDER_ID',
  projectId: 'PASTE_PROJECT_ID',
);

const androidOptions = FirebaseOptions(
  apiKey: 'PASTE_ANDROID_API_KEY',
  appId: 'PASTE_ANDROID_APP_ID',
  messagingSenderId: 'PASTE_SENDER_ID',
  projectId: 'PASTE_PROJECT_ID',
);
