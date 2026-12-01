// Implements: LOG-006, LOG-008, PHO-006, OFF-001, OFF-004, NFR-002
import 'dart:async';
import 'dart:io';

import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_storage/firebase_storage.dart';

import 'api.dart';
import 'draft_entry.dart';
import 'pending_store.dart';

// @req LOG-006
enum SubmitStatus { saved, queued, conflict, rejected }

// @req LOG-006
class SubmitOutcome {
  const SubmitOutcome(this.status, {this.entryId, this.flags = const [], this.duplicate = false, this.errorKey, this.updated});

  final SubmitStatus status;
  final String? entryId;
  final List<String> flags;
  final bool duplicate;

  /// Translation key for a refusal.
  final String? errorKey;

  /// The draft with a corrected revision when the slot had changed meanwhile.
  final DraftEntry? updated;
}

/// Uploads a delivery: first the photo to its exact path, then the entry. With no connection the delivery is kept on the phone
/// (OFF-001). Every step can be repeated safely, so a dropped connection halfway never produces a duplicate (LOG-008).
// @req LOG-006, LOG-008, PHO-006, OFF-001, OFF-004, NFR-002
class SubmissionService {
  SubmissionService({required Api api, required FirebaseStorage storage, required PendingStore pending, required Future<bool> Function() isOnline, this.uploadTimeout = const Duration(seconds: 45)})
      : _api = api,
        _storage = storage,
        _pending = pending,
        _isOnline = isOnline;

  final Api _api;
  final FirebaseStorage _storage;
  final PendingStore _pending;
  final Future<bool> Function() _isOnline;
  final Duration uploadTimeout;

  PendingStore get pending => _pending;

  /// What the vendor presses "Submit" for.
  Future<SubmitOutcome> submit(DraftEntry draft) async {
    if (!await _isOnline()) return _queue(draft);
    final outcome = await attempt(draft);
    return outcome ?? await _queue(draft);
  }

  Future<SubmitOutcome> _queue(DraftEntry draft) async {
    await _pending.enqueue(draft.copyWith(offline: true));
    return const SubmitOutcome(SubmitStatus.queued);
  }

  static bool _isNetworkError(FirebaseException e) => const {'network-request-failed', 'retry-limit-exceeded', 'unavailable', 'canceled'}.contains(e.code);

  /// One upload attempt. Returns null when the connection was the problem, so the caller can try again later.
  Future<SubmitOutcome?> attempt(DraftEntry draft) async {
    var d = draft;
    try {
      for (var tries = 0; tries < 2; tries++) {
        await ensurePhotoUploaded(d.photoPath, d.photoFile);
        try {
          final r = await _api.createEntry(
            slot: d.slot.name,
            liters: d.liters,
            photoPath: d.photoPath,
            capturedAtMs: d.capturedAt.millisecondsSinceEpoch,
            gps: d.gps?.toMap(),
            clientRequestId: d.clientRequestId,
            offline: d.offline,
          );
          await _forgetPhoto(d);
          return SubmitOutcome(SubmitStatus.saved, entryId: r.entryId, flags: r.flags, duplicate: r.duplicate, updated: d);
        } on ApiException catch (e) {
          final expected = e.details is Map ? (e.details as Map)['expectedRevision'] : null;
          if (e.code == 'failed-precondition' && e.message == 'stale-revision' && expected is num) {
            d = d.copyWith(revision: expected.toInt()); // the slot was freed by a void meanwhile: upload to the next revision
            continue;
          }
          rethrow;
        }
      }
      return SubmitOutcome(SubmitStatus.rejected, errorKey: 'log.error.stale', updated: d);
    } on ApiException catch (e) {
      if (e.isNetwork) return null;
      if (e.code == 'already-exists') {
        final existing = e.details is Map ? (e.details as Map)['existingId'] as String? : null;
        return SubmitOutcome(SubmitStatus.conflict, entryId: existing, updated: d);
      }
      return SubmitOutcome(SubmitStatus.rejected, errorKey: _errorKey(e.message), updated: d);
    } on TimeoutException {
      return null;
    } on FirebaseException catch (e) {
      if (_isNetworkError(e)) return null;
      return SubmitOutcome(SubmitStatus.rejected, errorKey: 'state.error', updated: d);
    } on SocketException {
      return null;
    }
  }

  /// Uploads the photo unless it is already there (a previous attempt may have got that far); stored photos are never overwritten (PHO-006).
  Future<void> ensurePhotoUploaded(String photoPath, String file) async {
    final ref = _storage.ref(photoPath);
    try {
      await ref.getMetadata().timeout(uploadTimeout);
      return;
    } on FirebaseException catch (e) {
      if (e.code != 'object-not-found') rethrow;
    }
    final task = ref.putFile(File(file), SettableMetadata(contentType: 'image/jpeg'));
    await task.timeout(uploadTimeout, onTimeout: () {
      task.cancel();
      throw TimeoutException('photo upload');
    });
  }

  Future<void> _forgetPhoto(DraftEntry d) async {
    try {
      final f = File(d.photoFile);
      if (await f.exists()) await f.delete();
    } catch (_) {}
  }

  static String _errorKey(String message) => switch (message) {
        'slot-order' => 'log.error.slotOrder',
        'photo-required' => 'log.error.photo',
        'invalid-liters' => 'liters.error.range',
        'vendor-not-active' => 'log.error.notActive',
        _ => 'state.error',
      };
}
