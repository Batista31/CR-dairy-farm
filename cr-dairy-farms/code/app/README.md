<!-- Implements: GEN-002 -->
# code/app

Flutter mobile app for Android and iOS (GEN-002).

## One-time setup on a computer with the Flutter SDK

```powershell
cd cr-dairy-farms/code/app
flutter create . --platforms=android,ios --org com.crdairy --project-name cr_dairy_farms
node ../tool/apply_platform_config.mjs .      # app name, permissions, no cleartext traffic, minimum OS versions
dart pub global activate flutterfire_cli
flutterfire configure                          # writes lib/firebase_options.dart for your Firebase project
flutter pub get
flutter test
flutter run
```

`apply_platform_config.mjs` is safe to run again after any `flutter create`/upgrade. It sets the launcher name "CR Dairy Farms", Android minSdk 24, iOS 14, camera/location/notification permissions, and blocks cleartext HTTP.

Every Dart file starts with `// Implements: <IDs>`, and every class, function and widget carries `// @req <ID>` (TRC-002, TRC-003). Tests carry `// @verifies <ID>`.

Launcher icon: `python ../tool/make_icon.py` redraws `assets/icon/*.png`, then `dart run flutter_launcher_icons` writes them into android/ and ios/.
