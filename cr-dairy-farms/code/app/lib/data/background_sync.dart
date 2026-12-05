// Implements: OFF-002
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/foundation.dart';
import 'package:workmanager/workmanager.dart';

import '../firebase_options.dart';
import '../services.dart';
import 'api.dart';
import 'file_pending_store.dart';
import 'submission_service.dart';
import 'sync_service.dart';

const String _taskName = 'crdairy-sync';

/// Runs in the background (about every 15 minutes while there is a connection) even when the app is closed, and uploads what is
/// waiting. Only Android runs periodic background work reliably; on iPhone the sync runs when the app is opened. (OFF-002)
// @req OFF-002
@pragma('vm:entry-point')
void backgroundSyncDispatcher() {
  Workmanager().executeTask((task, inputData) async {
    try {
      await Firebase.initializeApp(options: DefaultFirebaseOptions.currentPlatform);
      final uid = FirebaseAuth.instance.currentUser?.uid;
      if (uid == null) return true;
      final store = await FilePendingStore.open();
      final submission = SubmissionService(api: Api.instance(), storage: FirebaseStorage.instance, pending: store, isOnline: deviceIsOnline);
      final sync = SyncService(store: store, attempt: submission.attempt, isOnline: deviceIsOnline, currentVendorId: () => uid);
      await sync.syncNow(force: true);
      return true;
    } catch (_) {
      return false; // the system retries later
    }
  });
}

// @req OFF-002
Future<void> registerBackgroundSync() async {
  if (defaultTargetPlatform != TargetPlatform.android) return;
  await Workmanager().initialize(backgroundSyncDispatcher, isInDebugMode: false);
  await Workmanager().registerPeriodicTask(
    _taskName,
    _taskName,
    frequency: const Duration(minutes: 15),
    constraints: Constraints(networkType: NetworkType.connected),
    existingWorkPolicy: ExistingPeriodicWorkPolicy.keep,
  );
}
