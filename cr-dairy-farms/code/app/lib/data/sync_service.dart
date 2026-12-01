// Implements: OFF-002, OFF-003, OFF-004
import 'dart:async';
import 'dart:math' as math;

import 'package:connectivity_plus/connectivity_plus.dart';

import 'draft_entry.dart';
import 'pending_store.dart';
import 'submission_service.dart';

/// How long to wait before the next try after [failures] failed ones: 1, 2, 5, 15, 30 minutes, then every 30 minutes (OFF-002).
// @req OFF-002
Duration retryDelay(int failures) {
  const schedule = [Duration(minutes: 1), Duration(minutes: 2), Duration(minutes: 5), Duration(minutes: 15), Duration(minutes: 30)];
  if (failures <= 0) return Duration.zero;
  return schedule[math.min(failures, schedule.length) - 1];
}

// @req OFF-002
class SyncReport {
  const SyncReport({this.uploaded = 0, this.conflicts = 0, this.failed = 0, this.waiting = 0});

  final int uploaded;
  final int conflicts;
  final int failed;

  /// Still waiting (no connection or not due yet).
  final int waiting;
}

/// Uploads waiting deliveries by themselves: when the app opens, when the connection returns, on a timer, and (on Android) from a
/// background task. Each delivery keeps its original capture time, so it lands on the day it was photographed (OFF-003). A failed
/// try waits 1, 2, 5, 15, 30 minutes; the same delivery is never created twice because uploads are idempotent (OFF-002).
// @req OFF-002, OFF-003, OFF-004
class SyncService {
  SyncService({
    required PendingStore store,
    required Future<SubmitOutcome?> Function(DraftEntry draft) attempt,
    required Future<bool> Function() isOnline,
    required String? Function() currentVendorId,
    DateTime Function()? clock,
  })  : _store = store,
        _attempt = attempt,
        _isOnline = isOnline,
        _vendorId = currentVendorId,
        _now = clock ?? DateTime.now;

  final PendingStore _store;
  final Future<SubmitOutcome?> Function(DraftEntry draft) _attempt;
  final Future<bool> Function() _isOnline;
  final String? Function() _vendorId;
  final DateTime Function() _now;

  final Map<String, int> _failures = {};
  final Map<String, DateTime> _nextTry = {};
  bool _running = false;
  Timer? _timer;
  StreamSubscription<List<ConnectivityResult>>? _connectivity;

  /// Starts the automatic triggers. Call [syncNow] also when the app is resumed.
  void start() {
    _connectivity = Connectivity().onConnectivityChanged.listen((results) {
      if (results.isNotEmpty && !results.every((r) => r == ConnectivityResult.none)) syncNow(force: true);
    });
    _timer = Timer.periodic(const Duration(seconds: 30), (_) => syncNow());
    syncNow(force: true);
  }

  void stop() {
    _connectivity?.cancel();
    _timer?.cancel();
  }

  /// One pass over the waiting deliveries of the signed-in vendor, oldest capture first. [force] ignores the retry waiting time.
  Future<SyncReport> syncNow({bool force = false}) async {
    final vendorId = _vendorId();
    if (_running || vendorId == null) return const SyncReport();
    _running = true;
    var uploaded = 0, conflicts = 0, failed = 0, waiting = 0;
    try {
      final drafts = (await _store.all()).where((d) => d.vendorId == vendorId).toList()..sort((a, b) => a.capturedAt.compareTo(b.capturedAt));
      if (drafts.isEmpty) return const SyncReport();
      if (!await _isOnline()) return SyncReport(waiting: drafts.length);
      for (final draft in drafts) {
        final due = _nextTry[draft.clientRequestId];
        if (!force && due != null && _now().isBefore(due)) {
          waiting++;
          continue;
        }
        final outcome = await _attempt(draft.copyWith(offline: true));
        if (outcome == null) {
          final n = (_failures[draft.clientRequestId] ?? 0) + 1;
          _failures[draft.clientRequestId] = n;
          _nextTry[draft.clientRequestId] = _now().add(retryDelay(n));
          waiting++;
          continue;
        }
        switch (outcome.status) {
          case SubmitStatus.saved:
            await _store.remove(draft.clientRequestId);
            uploaded++;
          case SubmitStatus.conflict:
            await _store.moveToAttention(outcome.updated ?? draft, kind: 'conflict', existingId: outcome.entryId);
            conflicts++;
          case SubmitStatus.rejected:
            await _store.moveToAttention(outcome.updated ?? draft, kind: 'failed', errorKey: outcome.errorKey);
            failed++;
          case SubmitStatus.queued:
            waiting++;
        }
        if (outcome.status != SubmitStatus.queued) {
          _failures.remove(draft.clientRequestId);
          _nextTry.remove(draft.clientRequestId);
        }
      }
    } finally {
      _running = false;
    }
    return SyncReport(uploaded: uploaded, conflicts: conflicts, failed: failed, waiting: waiting);
  }
}
