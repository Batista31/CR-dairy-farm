// Implements: DATA-010, OFF-001, OFF-004, OFF-006
import 'dart:async';

import 'draft_entry.dart';

/// A delivery that could not be saved on the server and needs the vendor's decision (OFF-004).
// @req OFF-004
class AttentionItem {
  const AttentionItem({required this.draft, required this.kind, this.existingId, this.errorKey});

  final DraftEntry draft;

  /// `conflict`: the slot already had an entry. `failed`: the server refused it for another reason.
  final String kind;
  final String? existingId;
  final String? errorKey;

  Map<String, dynamic> toJson() => {'draft': draft.toJson(), 'kind': kind, 'existingId': existingId, 'errorKey': errorKey};

  factory AttentionItem.fromJson(Map<String, dynamic> m) => AttentionItem(
        draft: DraftEntry.fromJson(Map<String, dynamic>.from(m['draft'] as Map)),
        kind: m['kind'] as String? ?? 'failed',
        existingId: m['existingId'] as String?,
        errorKey: m['errorKey'] as String?,
      );
}

/// Where deliveries wait until they can be uploaded. The real store keeps them in files on the phone so they survive a restart
/// (file_pending_store.dart); [InMemoryPendingStore] is for tests.
// @req DATA-010, OFF-001, OFF-004, OFF-006
abstract class PendingStore {
  Future<void> enqueue(DraftEntry draft);
  Future<List<DraftEntry>> all();
  Future<void> remove(String clientRequestId);

  /// Replaces a waiting entry (for example after the slot's revision changed).
  Future<void> update(DraftEntry draft);

  /// The number of waiting entries now, and again whenever it changes (drives the pending badge, OFF-006).
  Stream<int> watchCount();

  /// Takes a delivery out of the upload queue and keeps it for the vendor to resolve (conflict or refusal).
  Future<void> moveToAttention(DraftEntry draft, {required String kind, String? existingId, String? errorKey});
  Future<List<AttentionItem>> attention();
  Future<void> resolveAttention(String clientRequestId);
  Stream<int> watchAttentionCount();

  /// Forgets everything for one vendor (used when logging out, OFF-006).
  Future<void> clearFor(String vendorId);
}

// @req DATA-010
class InMemoryPendingStore implements PendingStore {
  final List<DraftEntry> _items = [];
  final List<AttentionItem> _attention = [];
  final StreamController<int> _counts = StreamController<int>.broadcast();
  final StreamController<int> _attentionCounts = StreamController<int>.broadcast();

  @override
  Future<void> enqueue(DraftEntry draft) async {
    _items.removeWhere((d) => d.clientRequestId == draft.clientRequestId);
    _items.add(draft);
    _counts.add(_items.length);
  }

  @override
  Future<List<DraftEntry>> all() async => List.unmodifiable(_items);

  @override
  Future<void> remove(String clientRequestId) async {
    _items.removeWhere((d) => d.clientRequestId == clientRequestId);
    _counts.add(_items.length);
  }

  @override
  Future<void> update(DraftEntry draft) => enqueue(draft);

  @override
  Stream<int> watchCount() async* {
    yield _items.length;
    yield* _counts.stream;
  }

  @override
  Future<void> moveToAttention(DraftEntry draft, {required String kind, String? existingId, String? errorKey}) async {
    await remove(draft.clientRequestId);
    _attention.removeWhere((a) => a.draft.clientRequestId == draft.clientRequestId);
    _attention.add(AttentionItem(draft: draft, kind: kind, existingId: existingId, errorKey: errorKey));
    _attentionCounts.add(_attention.length);
  }

  @override
  Future<List<AttentionItem>> attention() async => List.unmodifiable(_attention);

  @override
  Future<void> resolveAttention(String clientRequestId) async {
    _attention.removeWhere((a) => a.draft.clientRequestId == clientRequestId);
    _attentionCounts.add(_attention.length);
  }

  @override
  Stream<int> watchAttentionCount() async* {
    yield _attention.length;
    yield* _attentionCounts.stream;
  }

  @override
  Future<void> clearFor(String vendorId) async {
    _items.removeWhere((d) => d.vendorId == vendorId);
    _attention.removeWhere((a) => a.draft.vendorId == vendorId);
    _counts.add(_items.length);
    _attentionCounts.add(_attention.length);
  }
}
