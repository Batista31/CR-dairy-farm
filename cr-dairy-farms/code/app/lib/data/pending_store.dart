// Implements: DATA-010, OFF-001, OFF-006
import 'dart:async';

import 'draft_entry.dart';

/// Where deliveries wait until they can be uploaded. The real store keeps them in files on the phone so they survive a restart
/// (file_pending_store.dart); [InMemoryPendingStore] is for tests.
// @req DATA-010, OFF-001
abstract class PendingStore {
  Future<void> enqueue(DraftEntry draft);
  Future<List<DraftEntry>> all();
  Future<void> remove(String clientRequestId);

  /// Replaces a waiting entry (for example after the slot's revision changed).
  Future<void> update(DraftEntry draft);

  /// The number of waiting entries now, and again whenever it changes (drives the pending badge, OFF-006).
  Stream<int> watchCount();
}

// @req DATA-010
class InMemoryPendingStore implements PendingStore {
  final List<DraftEntry> _items = [];
  final StreamController<int> _counts = StreamController<int>.broadcast();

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
}
