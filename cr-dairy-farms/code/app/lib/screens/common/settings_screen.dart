// Implements: UI-015, SET-004, AUTH-006, I18N-002, NTF-001, OFF-006
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/material.dart';
import 'package:package_info_plus/package_info_plus.dart';

import '../../core/strings.dart';
import '../../core/widgets.dart';
import '../../services.dart';

/// UI-015 / SET-004: language switch (applies at once), notification permission, app version and logout.
/// The admin's settings screen adds its own sections through [extra] (SET-001, SET-002).
// @req UI-015, SET-004, AUTH-006
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, this.extra = const []});

  final List<Widget> extra;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

// @req UI-015, SET-004, AUTH-006, NTF-001
class _SettingsScreenState extends State<SettingsScreen> {
  bool? _notificationsAllowed;
  String _version = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final settings = await FirebaseMessaging.instance.getNotificationSettings();
      final info = await PackageInfo.fromPlatform();
      if (!mounted) return;
      setState(() {
        _notificationsAllowed = settings.authorizationStatus == AuthorizationStatus.authorized || settings.authorizationStatus == AuthorizationStatus.provisional;
        _version = '${info.version}+${info.buildNumber}';
      });
    } catch (_) {}
  }

  Future<void> _askNotifications() async {
    try {
      final settings = await FirebaseMessaging.instance.requestPermission();
      if (mounted) setState(() => _notificationsAllowed = settings.authorizationStatus == AuthorizationStatus.authorized);
    } catch (_) {}
  }

  Future<void> _logout() async {
    final pending = await svc.pendingEntryCount();
    if (!mounted) return;
    final ok = await showConfirmDialog(
      context,
      title: context.tr('settings.logoutConfirm'),
      message: pending > 0 ? context.tr('settings.logoutPending', {'count': pending}) : null,
      confirmLabel: context.tr('settings.logout'),
    );
    if (ok) {
      await svc.discardPending();
      await svc.session.signOut();
    }
  }

  @override
  Widget build(BuildContext context) {
    final code = Localizations.localeOf(context).languageCode;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('settings.title'))),
      body: ListView(children: [
        SectionTitle(context.tr('settings.language')),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: SegmentedButton<String>(
            segments: [ButtonSegment(value: 'en', label: Text(context.tr('lang.english'))), ButtonSegment(value: 'te', label: Text(context.tr('lang.telugu')))],
            selected: {code},
            onSelectionChanged: (s) => localeController.choose(s.first),
          ),
        ),
        SectionTitle(context.tr('settings.notifications')),
        ListTile(
          leading: Icon(_notificationsAllowed == true ? Icons.notifications_active : Icons.notifications_off),
          title: Text(_notificationsAllowed == true ? context.tr('settings.notificationsOn') : context.tr('settings.notificationsOff')),
          onTap: _notificationsAllowed == true ? null : _askNotifications,
        ),
        ...widget.extra,
        SectionTitle(context.tr('settings.account')),
        ListTile(leading: const Icon(Icons.phone), title: Text(svc.session.phone)),
        ListTile(leading: const Icon(Icons.info_outline), title: Text(context.tr('settings.version')), subtitle: Text(_version)),
        const SizedBox(height: 8),
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: BigButton(label: context.tr('settings.logout'), icon: Icons.logout, outlined: true, onPressed: _logout)),
        const SizedBox(height: 24),
      ]),
    );
  }
}
