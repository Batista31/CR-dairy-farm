// Implements: DATA-010, OFF-001, OFF-004, OFF-006
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:path_provider/path_provider.dart';

import 'draft_entry.dart';
import 'pending_store.dart';

/// Keeps waiting deliveries in a JSON file in the app's private folder, next to their stamped photos, so nothing is lost when the
/// app is closed or the phone restarts (DATA-010). Writes are atomic: a crash in the middle never leaves a half-written file.
// @req DATA-010, OFF-001, OFF-004, OFF-006
class FilePendingStore implements PendingStore {
  FilePendingStore(this._dir);

  /// Opens the store in the app's documents folder.
  static Future<FilePendingStore> open() async {
    final base = await getApplicationDocumentsDirectory();
    final dir = Directory('${base.path}/pending');
    await dir.create(recursive: true);
    return FilePendingStore(dir);
  }

  final Directory _dir;
  final StreamController<int> _counts = StreamController<int>.broadcast();
  final StreamController<int> _attentionCounts = StreamController<int>.broadcast();
  Future<void> _lock = Future.value();

  File get _queueFile => File('${_dir.path}/queue.json');
  File get _attentionFile => File('${_dir.path}/attention.json');

  /// Runs [action] after every earlier operation has finished, so concurrent calls never overwrite each other.
  Future<T> _serial<T>(Future<T> Function() action) {
    final next = _lock.then((_) => action());
    _lock = next.then((_) {}, onError: (_) {});
    return next;
  }

  Future<List<Map<String, dynamic>>> _read(File f) async {
    if (!await f.exists()) return [];
    try {
      final raw = jsonDecode(await f.readAsString());
      return (raw as List).map((e) => Map<String, dynamic>.from(e as Map)).toList();
    } catch (_) {
      return []; // an unreadable file is treated as empty rather than blocking the app
    }
  }

  Future<void> _write(File f, List<Map<String, dynamic>> items) async {
    final tmp = File('${f.path}.tmp');
    await tmp.writeAsString(jsonEncode(items), flush: true);
    await tmp.rename(f.path);
  }

  Future<List<DraftEntry>> _drafts() async => (await _read(_queueFile)).map(DraftEntry.fromJson).toList();

  Future<List<AttentionItem>> _attentionItems() async => (await _read(_attentionFile)).map(AttentionItem.fromJson).toList();

  Future<void> _saveDrafts(List<DraftEntry> items) async {
    await _write(_queueFile, items.map((d) => d.toJson()).toList());
    _counts.add(items.length);
  }

  Future<void> _saveAttention(List<AttentionItem> items) async {
    await _write(_attentionFile, items.map((a) => a.toJson()).toList());
    _attentionCounts.add(items.length);
  }

  @override
  Future<void> enqueue(DraftEntry draft) => _serial(() async {
        final items = await _drafts();
        items.removeWhere((d) => d.clientRequestId == draft.clientRequestId);
        items.add(draft);
        await _saveDrafts(items);
      });

  @override
  Future<List<DraftEntry>> all() => _serial(_drafts);

  @override
  Future<void> remove(String clientRequestId) => _serial(() async {
        final items = await _drafts();
        items.removeWhere((d) => d.clientRequestId == clientRequestId);
        await _saveDrafts(items);
      });

  @override
  Future<void> update(DraftEntry draft) => enqueue(draft);

  @override
  Stream<int> watchCount() async* {
    yield (await all()).length;
    yield* _counts.stream;
  }

  @override
  Future<void> moveToAttention(DraftEntry draft, {required String kind, String? existingId, String? errorKey}) => _serial(() async {
        final queue = await _drafts();
        queue.removeWhere((d) => d.clientRequestId == draft.clientRequestId);
        final attention = await _attentionItems();
        attention.removeWhere((a) => a.draft.clientRequestId == draft.clientRequestId);
        attention.add(AttentionItem(draft: draft, kind: kind, existingId: existingId, errorKey: errorKey));
        await _saveAttention(attention); // kept first: the delivery is never in neither list
        await _saveDrafts(queue);
      });

  @override
  Future<List<AttentionItem>> attention() => _serial(_attentionItems);

  @override
  Future<void> resolveAttention(String clientRequestId) => _serial(() async {
        final attention = await _attentionItems();
        attention.removeWhere((a) => a.draft.clientRequestId == clientRequestId);
        await _saveAttention(attention);
      });

  @override
  Stream<int> watchAttentionCount() async* {
    yield (await attention()).length;
    yield* _attentionCounts.stream;
  }

  @override
  Future<void> clearFor(String vendorId) => _serial(() async {
        final queue = await _drafts();
        final attention = await _attentionItems();
        for (final d in [...queue.where((d) => d.vendorId == vendorId), ...attention.where((a) => a.draft.vendorId == vendorId).map((a) => a.draft)]) {
          try {
            final f = File(d.photoFile);
            if (await f.exists()) await f.delete();
          } catch (_) {}
        }
        await _saveDrafts(queue.where((d) => d.vendorId != vendorId).toList());
        await _saveAttention(attention.where((a) => a.draft.vendorId != vendorId).toList());
      });
}
