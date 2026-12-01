// Implements: EDT-001, EDT-002, EDT-003, EDT-009, PHO-002, UI-040
import 'dart:io';

import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/liters.dart';
import '../../core/slot_rules.dart';
import '../../core/storage_image.dart';
import '../../core/strings.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../vendor/liters_keypad.dart';
import 'capture_photo_screen.dart';

/// Change an entry's liters and/or retake its photo. The date and slot are shown but cannot be changed (EDT-009). A vendor edit
/// is limited to the current month and the admin is alerted; the admin may edit any month but must give a reason (EDT-001..EDT-003).
// @req EDT-001, EDT-002, EDT-003, EDT-009, PHO-002
class EditEntryScreen extends StatefulWidget {
  const EditEntryScreen({super.key, required this.entry});

  final Entry entry;

  @override
  State<EditEntryScreen> createState() => _EditEntryScreenState();
}

// @req EDT-001, EDT-002, EDT-003, EDT-009, PHO-002
class _EditEntryScreenState extends State<EditEntryScreen> {
  late String _litersText = widget.entry.liters == widget.entry.liters.roundToDouble() ? widget.entry.liters.toStringAsFixed(0) : widget.entry.liters.toStringAsFixed(1);
  final TextEditingController _reason = TextEditingController();
  CapturedPhoto? _photo;
  bool _busy = false;
  String? _error;

  bool get _admin => svc.session.isAdmin;

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _retake() async {
    final e = widget.entry;
    final vendorName = _admin ? ((await svc.vendors.get(e.vendorId))?.name ?? '') : (svc.session.vendor?.name ?? '');
    if (!mounted) return;
    final photo = await Navigator.of(context).push<CapturedPhoto>(MaterialPageRoute(builder: (_) => CapturePhotoScreen(slotLabel: context.tr('slot.${e.slot.name}'), vendorName: vendorName)));
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  String _messageFor(Object error) {
    if (error is ApiException) {
      switch (error.message) {
        case 'month-locked':
          return context.tr('edit.error.monthLocked');
        case 'stale-revision':
          return context.tr('edit.error.stale');
        case 'no-change':
          return context.tr('edit.error.noChange');
        case 'voided':
          return context.tr('edit.error.voided');
      }
    }
    return errorText(context, error);
  }

  Future<void> _save() async {
    final parsed = Liters.parse(_litersText);
    if (!parsed.ok) return;
    final e = widget.entry;
    if (_admin && Validators.reason(_reason.text) != null) {
      setState(() => _error = context.tr('validation.reasonMin', {'min': 5}));
      return;
    }
    if (parsed.value == e.liters && _photo == null) {
      setState(() => _error = context.tr('edit.error.noChange'));
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      String? photoPath;
      if (_photo != null) {
        photoPath = SlotRules.photoPath(e.vendorId, e.date, e.slot, e.revision + 1);
        await svc.submission.ensurePhotoUploaded(photoPath, _photo!.file);
      }
      await svc.api.editEntry(
        entryId: e.id,
        expectedRevision: e.revision,
        liters: parsed.value == e.liters ? null : parsed.value,
        photoPath: photoPath,
        gps: _photo?.gps?.toMap(),
        reason: _reason.text.trim(),
      );
      if (!mounted) return;
      showSnack(context, context.tr('edit.saved'));
      Navigator.of(context).pop(true);
    } catch (error) {
      if (mounted) setState(() => _error = _messageFor(error));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final e = widget.entry;
    final parsed = Liters.parse(_litersText);
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('edit.title'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          ListTile(
            tileColor: Colors.white,
            leading: const Icon(Icons.lock_outline),
            title: Text('${context.strings.date(e.date)} · ${context.tr('slot.${e.slot.name}')}'),
            subtitle: Text(context.tr('edit.fixed')),
          ),
          const SizedBox(height: 12),
          Center(child: _photo == null ? StorageImage(path: e.photoPath, height: 180) : _NewPhoto(path: _photo!.file)),
          const SizedBox(height: 8),
          BigButton(label: context.tr(_photo == null ? 'edit.retakePhoto' : 'edit.retakeAgain'), icon: Icons.camera_alt, outlined: true, onPressed: _busy ? null : _retake),
          const SizedBox(height: 16),
          Center(child: Text(_litersText.isEmpty ? '0' : _litersText, style: const TextStyle(fontSize: 56, fontWeight: FontWeight.w800))),
          Center(child: Text(context.tr('log.litersLabel'))),
          if (_litersText.isNotEmpty && !parsed.ok) Center(child: Text(context.tr('liters.error.${parsed.error!.name}'), style: TextStyle(color: Theme.of(context).colorScheme.error))),
          LitersKeypad(onKey: (k) => setState(() => _litersText = LitersInput.press(_litersText, k))),
          const SizedBox(height: 12),
          TextField(
            controller: _reason,
            maxLength: 200,
            maxLines: 2,
            decoration: InputDecoration(labelText: context.tr(_admin ? 'edit.reasonRequired' : 'edit.reasonOptional')),
          ),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          BigButton(label: context.tr('action.save'), busy: _busy, onPressed: parsed.ok ? _save : null),
        ]),
      ),
    );
  }
}

// @req PHO-002
class _NewPhoto extends StatelessWidget {
  const _NewPhoto({required this.path});

  final String path;

  @override
  Widget build(BuildContext context) => SizedBox(height: 180, child: Image.file(File(path), fit: BoxFit.contain));
}
