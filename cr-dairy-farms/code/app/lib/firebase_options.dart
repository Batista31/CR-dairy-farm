// Firebase settings of the cr-dairy-farms project (public client identifiers, not secrets: access is limited by the security rules).
// Listed in tool/trace-allowlist.txt as a generated file (TRC-008).
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';

class DefaultFirebaseOptions {
  static FirebaseOptions get currentPlatform {
    if (defaultTargetPlatform == TargetPlatform.iOS) return ios;
    return android;
  }

  static const FirebaseOptions android = FirebaseOptions(
    apiKey: 'AIzaSyB_8ee5HnyVclVW7fg1W4PuNX8RS14K6pQ',
    appId: '1:5296786545:android:8e27bc747125c66e9ddfd0',
    messagingSenderId: '5296786545',
    projectId: 'cr-dairy-farms',
    storageBucket: 'cr-dairy-farms.firebasestorage.app',
  );

  static const FirebaseOptions ios = FirebaseOptions(
    apiKey: 'AIzaSyAQ-JUJoXs5T7g_h4utvht6h9X-GXT9r54',
    appId: '1:5296786545:ios:b20acbb752eb59429ddfd0',
    messagingSenderId: '5296786545',
    projectId: 'cr-dairy-farms',
    storageBucket: 'cr-dairy-farms.firebasestorage.app',
    iosBundleId: 'com.crdairy.crDairyFarms',
  );
}
