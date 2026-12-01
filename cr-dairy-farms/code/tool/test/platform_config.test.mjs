// Verifies: GEN-001, GEN-002, SEC-009, PHO-002, PHO-004
import { test } from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import { applyAll, patchAndroidManifest, patchGradle, patchInfoPlist, patchPodfile, patchPbxproj } from '../apply_platform_config.mjs';

const MANIFEST = `<manifest xmlns:android="http://schemas.android.com/apk/res/android">
    <application
        android:label="cr_dairy_farms"
        android:name="\${applicationName}"
        android:icon="@mipmap/ic_launcher">
        <activity android:name=".MainActivity" android:exported="true"/>
    </application>
</manifest>
`;
const PLIST = `<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
\t<key>CFBundleDisplayName</key>
\t<string>Cr Dairy Farms</string>
\t<key>CFBundleName</key>
\t<string>cr_dairy_farms</string>
</dict>
</plist>
`;

// @verifies GEN-001, PHO-002, PHO-004, SEC-009
test('Android manifest: label, permissions, no cleartext, header; idempotent', () => {
  const out = patchAndroidManifest(MANIFEST);
  assert.match(out, /android:label="CR Dairy Farms"/);
  for (const p of ['INTERNET', 'CAMERA', 'ACCESS_FINE_LOCATION', 'ACCESS_COARSE_LOCATION', 'POST_NOTIFICATIONS']) {
    assert.match(out, new RegExp(`android.permission.${p}`));
  }
  assert.match(out, /usesCleartextTraffic="false"/);
  assert.match(out, /networkSecurityConfig="@xml\/network_security_config"/);
  assert.match(out.split('\n').slice(0, 10).join('\n'), /Implements: GEN-001/);
  assert.match(out, /android.hardware.camera" android:required="false"/);
  assert.equal(patchAndroidManifest(out), out);
});

// @verifies PHO-002
test('no gallery or storage-read permission is ever requested', () => {
  const out = patchAndroidManifest(MANIFEST);
  assert.doesNotMatch(out, /READ_EXTERNAL_STORAGE|READ_MEDIA_IMAGES|MANAGE_EXTERNAL_STORAGE/);
});

// @verifies GEN-002
test('Gradle minSdk 24 (Kotlin and Groovy DSL) and iOS deployment target 14', () => {
  assert.match(patchGradle('android { defaultConfig { minSdk = flutter.minSdkVersion } }'), /minSdk = 24/);
  assert.match(patchGradle('defaultConfig { minSdkVersion flutter.minSdkVersion }'), /minSdkVersion 24/);
  assert.match(patchPodfile("# platform :ios, '12.0'\n"), /^platform :ios, '14.0'/);
  assert.equal(patchPbxproj('IPHONEOS_DEPLOYMENT_TARGET = 12.0;\nIPHONEOS_DEPLOYMENT_TARGET = 13.0;'), 'IPHONEOS_DEPLOYMENT_TARGET = 14.0;\nIPHONEOS_DEPLOYMENT_TARGET = 14.0;');
});

// @verifies GEN-001, GEN-002, PHO-002, PHO-004
test('Info.plist: display name, camera and location texts, background modes, header; idempotent', () => {
  const out = patchInfoPlist(PLIST);
  assert.match(out, /<key>CFBundleDisplayName<\/key>\s*<string>CR Dairy Farms<\/string>/);
  assert.match(out, /NSCameraUsageDescription/);
  assert.match(out, /NSLocationWhenInUseUsageDescription/);
  assert.match(out, /remote-notification/);
  assert.match(out.split('\n').slice(0, 10).join('\n'), /Implements: /);
  assert.equal(patchInfoPlist(out), out);
});

// @verifies SEC-009, GEN-002
test('applyAll edits a generated project once and creates the cleartext-blocking network config', () => {
  const dir = fs.mkdtempSync(path.join(os.tmpdir(), 'plat-'));
  const put = (rel, text) => { fs.mkdirSync(path.dirname(path.join(dir, rel)), { recursive: true }); fs.writeFileSync(path.join(dir, rel), text); };
  put('android/app/src/main/AndroidManifest.xml', MANIFEST);
  put('android/app/build.gradle.kts', 'minSdk = flutter.minSdkVersion\n');
  put('ios/Runner/Info.plist', PLIST);
  put('test/widget_test.dart', "testWidgets('Counter increments smoke test', () {});");
  const first = applyAll(dir);
  assert.ok(first.includes('android/app/src/main/res/xml/network_security_config.xml'));
  assert.match(fs.readFileSync(path.join(dir, 'android/app/src/main/res/xml/network_security_config.xml'), 'utf8'), /cleartextTrafficPermitted="false"/);
  assert.ok(!fs.existsSync(path.join(dir, 'test/widget_test.dart')), 'generated counter test removed');
  assert.deepEqual(applyAll(dir), []);
  assert.throws(() => applyAll(fs.mkdtempSync(path.join(os.tmpdir(), 'plat-empty-'))), /flutter create first/);
});
