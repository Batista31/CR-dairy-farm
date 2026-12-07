// Implements: GEN-001, GEN-002, SEC-009, PHO-002, PHO-004, NTF-001
// CLI: node code/tool/apply_platform_config.mjs code/app
// Run once after `flutter create . --platforms=android,ios --org com.crdairy --project-name cr_dairy_farms`.
// Applies the platform settings the spec requires to the generated Android/iOS files. Safe to run repeatedly.
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

export const APP_LABEL = 'CR Dairy Farms';

// @req SEC-009
export const NETWORK_SECURITY_CONFIG = `<?xml version="1.0" encoding="utf-8"?>
<!-- Implements: SEC-009 -->
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>
</network-security-config>
`;

const PERMISSIONS = [
  'android.permission.INTERNET',
  'android.permission.CAMERA',
  'android.permission.ACCESS_FINE_LOCATION',
  'android.permission.ACCESS_COARSE_LOCATION',
  'android.permission.POST_NOTIFICATIONS',
];

// @req GEN-001, PHO-002, PHO-004, SEC-009, NTF-001
export function patchAndroidManifest(xml) {
  let out = xml.replace(/\r\n/g, '\n');
  if (!/Implements:/.test(out.split('\n').slice(0, 10).join('\n'))) {
    const decl = out.match(/^<\?xml[^\n]*\?>\n/);
    const header = '<!-- Implements: GEN-001, PHO-002, PHO-004, SEC-009, NTF-001 -->\n';
    out = decl ? decl[0] + header + out.slice(decl[0].length) : header + out;
  }
  out = out.replace(/android:label="[^"]*"/, `android:label="${APP_LABEL}"`);
  const appTag = out.match(/<application\b[^>]*>/);
  if (appTag) {
    let tag = appTag[0];
    if (!/usesCleartextTraffic=/.test(tag)) tag = tag.replace('<application', '<application\n        android:usesCleartextTraffic="false"');
    if (!/networkSecurityConfig=/.test(tag)) tag = tag.replace('<application', '<application\n        android:networkSecurityConfig="@xml/network_security_config"');
    out = out.replace(appTag[0], tag);
  }
  const missing = PERMISSIONS.filter((p) => !out.includes(`"${p}"`)).map((p) => `    <uses-permission android:name="${p}" />\n`);
  const feature = out.includes('android.hardware.camera') ? '' : '    <uses-feature android:name="android.hardware.camera" android:required="false" />\n';
  if (missing.length || feature) out = out.replace(/(\s*)<application\b/, `\n${missing.join('')}${feature}$&`);
  return out;
}

// @req GEN-002
export function patchGradle(text) {
  let out = text;
  if (!/Implements:/.test(out.split('\n').slice(0, 10).join('\n'))) out = `// Implements: GEN-002\n${out}`;
  out = out.replace(/minSdk\s*=\s*flutter\.minSdkVersion/, 'minSdk = 24').replace(/minSdkVersion\s+flutter\.minSdkVersion/, 'minSdkVersion 24');
  // Code shrinking removes Firebase's component registrars (release start-up then fails with "FirebaseCrashlytics component is not present").
  if (!/isMinifyEnabled/.test(out)) {
    out = out.replace(/(release\s*\{)/, '$1\n            isMinifyEnabled = false\n            isShrinkResources = false');
  }
  return out;
}

// @req GEN-001, GEN-002, PHO-002, PHO-004, NTF-001
export function patchInfoPlist(xml) {
  let out = xml.replace(/\r\n/g, '\n');
  if (!/Implements:/.test(out.split('\n').slice(0, 10).join('\n'))) {
    out = out.replace(/^(<\?xml[^\n]*\?>\n)/, `$1<!-- Implements: GEN-001, GEN-002, PHO-002, PHO-004, NTF-001 -->\n`);
  }
  const setString = (key, value) => {
    const re = new RegExp(`(<key>${key}</key>\\s*<string>)[^<]*(</string>)`);
    if (re.test(out)) out = out.replace(re, `$1${value}$2`);
    else out = out.replace(/<dict>/, `<dict>\n\t<key>${key}</key>\n\t<string>${value}</string>`);
  };
  setString('CFBundleDisplayName', APP_LABEL);
  setString('CFBundleName', APP_LABEL);
  setString('NSCameraUsageDescription', 'CR Dairy Farms uses the camera to photograph the milk you receive.');
  setString('NSLocationWhenInUseUsageDescription', 'CR Dairy Farms records your location when you log a milk delivery.');
  if (!/UIBackgroundModes/.test(out)) {
    out = out.replace(/<dict>/, '<dict>\n\t<key>UIBackgroundModes</key>\n\t<array>\n\t\t<string>fetch</string>\n\t\t<string>remote-notification</string>\n\t</array>');
  }
  return out;
}

// The release lint check crashes on JDK 17 in a camera plugin; it is not needed to build the APK (GEN-002).
// @req GEN-002
export function patchRootGradle(text) {
  if (text.includes('lintVital')) return text;
  return `${text.replace(/\s*$/, '')}

subprojects {
    tasks.configureEach {
        if (name.startsWith("lintVital")) enabled = false
    }
}
`;
}

// @req GEN-002
export function patchPodfile(text) {
  return text.replace(/^#?\s*platform :ios, '[\d.]+'/m, "platform :ios, '14.0'");
}

// @req GEN-002
export function patchPbxproj(text) {
  return text.replace(/IPHONEOS_DEPLOYMENT_TARGET = [\d.]+;/g, 'IPHONEOS_DEPLOYMENT_TARGET = 14.0;');
}

// @req GEN-001, GEN-002, SEC-009
export function applyAll(appDir) {
  const edits = [];
  const edit = (rel, fn, optional = false) => {
    const p = path.join(appDir, rel);
    if (!fs.existsSync(p)) {
      if (!optional) throw new Error(`${rel} not found: run flutter create first`);
      return;
    }
    const before = fs.readFileSync(p, 'utf8');
    const after = fn(before);
    if (after !== before) { fs.writeFileSync(p, after); edits.push(rel); }
  };
  edit('android/app/src/main/AndroidManifest.xml', patchAndroidManifest);
  edit('android/app/build.gradle.kts', patchGradle, true);
  edit('android/app/build.gradle', patchGradle, true);
  edit('android/build.gradle.kts', patchRootGradle, true);
  edit('ios/Runner/Info.plist', patchInfoPlist);
  edit('ios/Podfile', patchPodfile, true);
  edit('ios/Runner.xcodeproj/project.pbxproj', patchPbxproj, true);
  // `flutter create` adds a sample counter test that does not belong to this app and carries no requirement tag.
  const sample = path.join(appDir, 'test/widget_test.dart');
  if (fs.existsSync(sample) && /counter/i.test(fs.readFileSync(sample, 'utf8'))) {
    fs.rmSync(sample);
    edits.push('test/widget_test.dart (removed)');
  }
  const nsc = path.join(appDir, 'android/app/src/main/res/xml/network_security_config.xml');
  fs.mkdirSync(path.dirname(nsc), { recursive: true });
  if (!fs.existsSync(nsc) || fs.readFileSync(nsc, 'utf8') !== NETWORK_SECURITY_CONFIG) {
    fs.writeFileSync(nsc, NETWORK_SECURITY_CONFIG);
    edits.push('android/app/src/main/res/xml/network_security_config.xml');
  }
  return edits;
}

if (process.argv[1] && path.resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const dir = path.resolve(process.argv[2] || 'code/app');
  const changed = applyAll(dir);
  console.log(changed.length ? `updated:\n  ${changed.join('\n  ')}` : 'already up to date');
}
