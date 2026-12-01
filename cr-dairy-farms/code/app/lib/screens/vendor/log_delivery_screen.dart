// Implements: UI-011, LOG-001, LOG-003, LOG-004, LOG-005, LOG-007, LOG-010, PHO-001, PHO-002, PHO-003, PHO-004, PHO-005, PHO-008, OFF-001, NFR-005
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/errors.dart';
import '../../core/ids.dart';
import '../../core/ist.dart';
import '../../core/liters.dart';
import '../../core/slot_rules.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/unusual_quantity.dart';
import '../../core/widgets.dart';
import '../../data/draft_entry.dart';
import '../../data/models.dart';
import '../../data/submission_service.dart';
import '../../media/camera_capture.dart';
import '../../media/location_service.dart';
import '../../media/photo_stamper.dart';
import '../../services.dart';
import 'liters_keypad.dart';

// @req LOG-003
enum _Step { slot, photo, liters, review }

/// Builds the camera step; tests replace the real camera with a stand-in (PHO-002).
// @req PHO-002
typedef CameraBuilder = Widget Function(ValueChanged<String> onCaptured);

/// Stamps and compresses a photo; tests replace it so no image decoding is needed (PHO-003, PHO-005).
// @req PHO-003
typedef StampFunction = Future<StampedPhoto> Function({
  required String sourcePath,
  required String outputPath,
  required DateTime capturedAt,
  required String slotLabel,
  required String vendorName,
});

/// UI-011: choose the delivery -> photograph the milk -> enter liters -> check and submit (LOG-003). Today only (LOG-005).
// @req UI-011, LOG-001, LOG-003, LOG-004, LOG-005, LOG-007, LOG-010, PHO-001, PHO-002, PHO-003, PHO-004, PHO-005, PHO-008, OFF-001
class LogDeliveryScreen extends StatefulWidget {
  const LogDeliveryScreen({super.key, this.initialSlot, this.cameraBuilder, this.stamp, this.photoDirectory});

  final Slot? initialSlot;

  /// Test hooks: a stand-in camera, a stand-in stamper and the folder for photos. The app leaves them null.
  final CameraBuilder? cameraBuilder;
  final StampFunction? stamp;
  final String? photoDirectory;

  @override
  State<LogDeliveryScreen> createState() => _LogDeliveryScreenState();
}

// @req UI-011, LOG-001, LOG-003, LOG-004, LOG-005, LOG-007, LOG-010, PHO-001, PHO-002, PHO-003, PHO-004, PHO-005, PHO-008, OFF-001
class _LogDeliveryScreenState extends State<LogDeliveryScreen> {
  _Step _step = _Step.slot;
  final String _requestId = newRequestId();

  // Step 1: slot
  bool _loadingSlots = true;
  List<Slot> _free = [];
  Slot? _slot;
  int _revision = 1;

  // Step 2: photo + location
  LocationAccess? _access;
  Future<Gps?>? _gpsFuture;
  DateTime? _gpsStartedAt;
  String? _rawPath;
  DateTime? _capturedAt;
  Gps? _gps;
  StampedPhoto? _stamped;
  bool _processing = false;

  // Step 3: liters
  String _litersText = '';

  // Step 4: submit
  bool _submitting = false;
  String? _error;

  String get _uid => svc.session.uid!;

  @override
  void initState() {
    super.initState();
    _loadSlots();
  }

  Future<void> _loadSlots() async {
    final today = Ist.today();
    final used = <Slot>{};
    try {
      final entries = await svc.entries.watchVendorMonth(_uid, Ist.monthKey(Ist.now())).first.timeout(const Duration(seconds: 5));
      used.addAll(entries.where((e) => e.date == today && e.counts).map((e) => e.slot));
    } catch (_) {
      // Offline with nothing cached: the server still refuses a taken slot.
    }
    used.addAll((await svc.pending.all()).where((d) => d.vendorId == _uid && d.date == today).map((d) => d.slot));
    if (!mounted) return;
    setState(() {
      _free = SlotRules.freeSlots(used);
      _slot = widget.initialSlot != null && _free.contains(widget.initialSlot) ? widget.initialSlot : (_free.isEmpty ? null : _free.first);
      _loadingSlots = false;
    });
  }

  // ---- step transitions -------------------------------------------------------------------------------------------

  Future<void> _toPhoto() async {
    // A slot freed by a void is used again with the next revision number, so the photo path stays unique (LOG-009).
    try {
      final id = Ist.entryId(_uid, Ist.today(), _slot!);
      final existing = await svc.entries.watch(id).first.timeout(const Duration(seconds: 3));
      _revision = existing == null ? 1 : existing.revision + 1;
    } catch (_) {
      _revision = 1;
    }
    setState(() => _step = _Step.photo);
    await _prepareLocation();
  }

  Future<void> _prepareLocation() async {
    final access = await svc.location.ensureAccess();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == LocationAccess.granted) _startGps();
  }

  void _startGps() {
    _gpsStartedAt = DateTime.now();
    _gpsFuture = svc.location.currentFix();
  }

  Future<void> _onCaptured(String path) async {
    final capturedAt = DateTime.now().toUtc();
    setState(() {
      _rawPath = path;
      _capturedAt = capturedAt;
      _processing = true;
    });
    // Use the fix started when the camera opened; if the phone waited a minute or more, ask for a fresh one.
    final stale = _gpsStartedAt == null || DateTime.now().difference(_gpsStartedAt!) > const Duration(seconds: 60);
    if (stale) _startGps();
    final gps = await _gpsFuture;
    try {
      final dir = Directory('${widget.photoDirectory ?? (await getApplicationDocumentsDirectory()).path}/pending_photos');
      await dir.create(recursive: true);
      final stamped = await (widget.stamp ?? PhotoStamper.stamp)(
        sourcePath: path,
        outputPath: '${dir.path}/$_requestId.jpg',
        capturedAt: capturedAt,
        slotLabel: mounted ? context.tr('slot.${_slot!.name}') : _slot!.name,
        vendorName: svc.session.vendor?.name ?? '',
      );
      if (!mounted) return;
      setState(() {
        _gps = gps;
        _stamped = stamped;
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _rawPath = null;
        _processing = false;
      });
      showSnack(context, errorText(context, e));
    }
  }

  Future<void> _retake() async {
    for (final p in [_rawPath, _stamped?.path]) {
      if (p != null) {
        try {
          await File(p).delete();
        } catch (_) {}
      }
    }
    setState(() {
      _rawPath = null;
      _stamped = null;
      _gps = null;
      _capturedAt = null;
    });
    if (_access == LocationAccess.granted) _startGps();
  }

  void _key(String key) => setState(() => _litersText = LitersInput.press(_litersText, key));

  /// More than twice the vendor's usual size asks for a second look (LOG-010).
  Future<bool> _confirmUnusual(double liters) async {
    final today = Ist.today();
    final months = Ist.previousMonths(Ist.monthKey(Ist.now()), 2);
    final recent = <Entry>[];
    for (final m in months) {
      try {
        recent.addAll(await svc.entries.watchVendorMonth(_uid, m).first.timeout(const Duration(seconds: 4)));
      } catch (_) {}
    }
    final avg = UnusualQuantity.warningAverage(liters, recent, today: today);
    if (avg == null || !mounted) return true;
    return showConfirmDialog(
      context,
      title: context.tr('log.unusual.title'),
      message: context.tr('log.unusual.body', {'liters': Liters.format(liters), 'average': Liters.format(avg)}),
      confirmLabel: context.tr('log.unusual.confirm'),
    );
  }

  Future<void> _toReview() async {
    final parsed = Liters.parse(_litersText);
    if (!parsed.ok) return;
    if (!await _confirmUnusual(parsed.value)) return;
    if (mounted) setState(() => _step = _Step.review);
  }

  Future<void> _submit() async {
    final parsed = Liters.parse(_litersText);
    if (!parsed.ok || _stamped == null || _capturedAt == null || _slot == null) return;
    setState(() {
      _submitting = true;
      _error = null;
    });
    final draft = DraftEntry(
      clientRequestId: _requestId,
      vendorId: _uid,
      slot: _slot!,
      liters: parsed.value,
      photoFile: _stamped!.path,
      capturedAt: _capturedAt!,
      gps: _gps,
      revision: _revision,
    );
    final outcome = await svc.submission.submit(draft);
    if (!mounted) return;
    setState(() => _submitting = false);
    switch (outcome.status) {
      case SubmitStatus.saved:
        showSnack(context, context.tr('log.done', {'slot': context.tr('slot.${draft.slot.name}'), 'liters': Liters.format(draft.liters)}));
        Navigator.of(context).pop(true);
      case SubmitStatus.queued:
        showSnack(context, context.tr('log.savedOffline'));
        Navigator.of(context).pop(true);
      case SubmitStatus.conflict:
        await showDialog<void>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: Text(ctx.tr('log.conflict.title')),
            content: Text(ctx.tr('log.conflict.body')),
            actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: Text(ctx.tr('action.ok')))],
          ),
        );
        if (mounted) Navigator.of(context).pop(false);
      case SubmitStatus.rejected:
        setState(() => _error = context.tr(outcome.errorKey ?? 'state.error'));
    }
  }

  // ---- build ------------------------------------------------------------------------------------------------------

  @override
  Widget build(BuildContext context) {
    final titles = {
      _Step.slot: 'log.step.slot',
      _Step.photo: 'log.step.photo',
      _Step.liters: 'log.step.liters',
      _Step.review: 'log.step.review',
    };
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('log.title'))),
      body: SafeArea(
        child: Column(children: [
          LinearProgressIndicator(value: (_step.index + 1) / _Step.values.length, minHeight: 6),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Align(alignment: Alignment.centerLeft, child: Text(context.tr(titles[_step]!), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w700))),
          ),
          Expanded(
            child: switch (_step) {
              _Step.slot => _slotStep(context),
              _Step.photo => _photoStep(context),
              _Step.liters => _litersStep(context),
              _Step.review => _reviewStep(context),
            },
          ),
        ]),
      ),
    );
  }

  Widget _slotStep(BuildContext context) {
    if (_loadingSlots) return const LoadingView();
    if (_free.isEmpty) return EmptyView(message: context.tr('log.noFreeSlot'));
    return Column(children: [
      Expanded(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          for (final s in _free)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Material(
                color: _slot == s ? Theme.of(context).colorScheme.primaryContainer : Colors.white,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: BorderSide(color: _slot == s ? Theme.of(context).colorScheme.primary : Colors.black26, width: 2)),
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => setState(() => _slot = s),
                  child: Padding(
                    padding: const EdgeInsets.all(18),
                    child: Row(children: [
                      Expanded(child: Text(context.tr('slot.${s.name}'), style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w600))),
                      if (_slot == s) const Icon(Icons.check_circle),
                    ]),
                  ),
                ),
              ),
            ),
        ]),
      ),
      Padding(padding: const EdgeInsets.all(16), child: BigButton(label: context.tr('action.next'), onPressed: _slot == null ? null : _toPhoto)),
    ]);
  }

  Widget _photoStep(BuildContext context) {
    final access = _access;
    if (access == null) return const LoadingView();
    if (access != LocationAccess.granted) return _locationBlocked(context, access);
    if (_rawPath == null) {
      return Column(children: [
        Padding(padding: const EdgeInsets.symmetric(horizontal: 16), child: Text(context.tr('log.photoHint'))),
        Expanded(child: widget.cameraBuilder?.call(_onCaptured) ?? CameraCaptureView(onCaptured: _onCaptured)),
      ]);
    }
    return Column(children: [
      Expanded(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: _stamped == null ? const Center(child: CircularProgressIndicator()) : ClipRRect(borderRadius: BorderRadius.circular(8), child: Image.file(File(_stamped!.path), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 48))),
        ),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Row(children: [
          Icon(_gps == null ? Icons.location_off : Icons.location_on, color: _gps == null ? AppTheme.warning : Colors.green),
          const SizedBox(width: 8),
          Expanded(child: Text(_processing ? context.tr('log.locationGetting') : (_gps == null ? context.tr('log.locationUnavailable') : context.tr('log.review.locationOk', {'meters': _gps!.accuracy.round()})))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: OutlinedButton.icon(onPressed: _processing ? null : _retake, icon: const Icon(Icons.refresh), label: Text(context.tr('action.retake')))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: _processing || _stamped == null ? null : () => setState(() => _step = _Step.liters), child: Text(context.tr('action.next')))),
        ]),
      ),
    ]);
  }

  Widget _locationBlocked(BuildContext context, LocationAccess access) {
    final off = access == LocationAccess.serviceOff;
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        const Icon(Icons.location_off, size: 56),
        const SizedBox(height: 12),
        Text(context.tr(off ? 'log.locationOff' : 'log.locationNeeded'), textAlign: TextAlign.center),
        const SizedBox(height: 16),
        BigButton(label: context.tr('log.openSettings'), onPressed: off ? svc.location.openLocationSettings : svc.location.openAppSettings),
        const SizedBox(height: 8),
        TextButton(onPressed: () {
          setState(() => _access = null);
          _prepareLocation();
        }, child: Text(context.tr('action.retry'))),
      ]),
    );
  }

  Widget _litersStep(BuildContext context) {
    final parsed = Liters.parse(_litersText);
    final showError = _litersText.isNotEmpty && !parsed.ok;
    return Column(children: [
      Expanded(
        child: Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_litersText.isEmpty ? '0' : _litersText, style: const TextStyle(fontSize: 64, fontWeight: FontWeight.w800)),
            Text(context.tr('log.litersLabel'), style: Theme.of(context).textTheme.titleMedium),
            if (showError) Padding(padding: const EdgeInsets.only(top: 8), child: Text(context.tr('liters.error.${parsed.error!.name}'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          ]),
        ),
      ),
      Padding(padding: const EdgeInsets.symmetric(horizontal: 12), child: LitersKeypad(onKey: _key)),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: () => setState(() => _step = _Step.photo), child: Text(context.tr('action.back')))),
          const SizedBox(width: 12),
          Expanded(child: FilledButton(onPressed: parsed.ok ? _toReview : null, child: Text(context.tr('action.next')))),
        ]),
      ),
    ]);
  }

  Widget _reviewStep(BuildContext context) {
    final parsed = Liters.parse(_litersText);
    Widget row(String key, String value) => ListTile(dense: true, title: Text(context.tr(key), style: Theme.of(context).textTheme.bodySmall), subtitle: Text(value, style: Theme.of(context).textTheme.titleMedium));
    return Column(children: [
      Expanded(
        child: ListView(children: [
          if (_stamped != null) SizedBox(height: 220, child: Padding(padding: const EdgeInsets.all(12), child: Image.file(File(_stamped!.path), fit: BoxFit.contain, errorBuilder: (_, __, ___) => const Icon(Icons.image, size: 48)))),
          row('log.review.slot', context.tr('slot.${_slot!.name}')),
          row('log.review.liters', parsed.ok ? Liters.format(parsed.value) : '—'),
          row('log.review.date', context.strings.date(Ist.dateKey(_capturedAt ?? Ist.now()))),
          row('log.review.location', _gps == null ? context.tr('log.review.locationMissing') : context.tr('log.review.locationOk', {'meters': _gps!.accuracy.round()})),
          if (_error != null) Padding(padding: const EdgeInsets.all(16), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.all(16),
        child: Row(children: [
          Expanded(child: OutlinedButton(onPressed: _submitting ? null : () => setState(() => _step = _Step.liters), child: Text(context.tr('action.back')))),
          const SizedBox(width: 12),
          Expanded(flex: 2, child: BigButton(label: context.tr('log.submit'), busy: _submitting, onPressed: _submit)),
        ]),
      ),
    ]);
  }
}
