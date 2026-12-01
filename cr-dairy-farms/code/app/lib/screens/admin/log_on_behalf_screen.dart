// Implements: UI-030, VMG-005, VMG-006, PHO-002
import 'package:flutter/material.dart';

import '../../core/errors.dart';
import '../../core/ist.dart';
import '../../core/liters.dart';
import '../../core/slot_rules.dart';
import '../../core/strings.dart';
import '../../core/validators.dart';
import '../../core/widgets.dart';
import '../../data/api.dart';
import '../../data/models.dart';
import '../../services.dart';
import '../common/capture_photo_screen.dart';

/// UI-030: the admin logs a delivery for a vendor who could not: any date up to today, any free slot, liters, a note of at least
/// 5 characters, and an optional photo taken with the camera. The entry is marked "Entered by admin" (VMG-005, VMG-006).
// @req UI-030, VMG-005, VMG-006, PHO-002
class LogOnBehalfScreen extends StatefulWidget {
  const LogOnBehalfScreen({super.key, this.vendor, this.initialDate, this.initialSlot});

  /// Pre-selected vendor (from the vendor's page); otherwise the admin picks one.
  final Vendor? vendor;

  /// Pre-filled when opened from the missed-deliveries list.
  final String? initialDate;
  final Slot? initialSlot;

  @override
  State<LogOnBehalfScreen> createState() => _LogOnBehalfScreenState();
}

// @req UI-030, VMG-005, VMG-006, PHO-002
class _LogOnBehalfScreenState extends State<LogOnBehalfScreen> {
  Vendor? _vendor;
  String _date = Ist.today();
  Slot? _slot;
  List<Slot> _free = const [];
  CapturedPhoto? _photo;
  final TextEditingController _liters = TextEditingController();
  final TextEditingController _note = TextEditingController();
  bool _busy = false;
  bool _attempted = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _vendor = widget.vendor;
    _date = widget.initialDate ?? _date;
    _slot = widget.initialSlot;
    _loadFree();
  }

  @override
  void dispose() {
    _liters.dispose();
    _note.dispose();
    super.dispose();
  }

  /// Slots of that vendor and day that are still free; a slot that is already used cannot be chosen (VMG-005).
  Future<void> _loadFree() async {
    final v = _vendor;
    if (v == null) return;
    var used = <Slot>{};
    try {
      final entries = await svc.entries.watchVendorMonth(v.uid, _date.substring(0, 7)).first.timeout(const Duration(seconds: 5));
      used = entries.where((e) => e.date == _date && e.counts).map((e) => e.slot).toSet();
    } catch (_) {}
    if (!mounted) return;
    setState(() {
      _free = SlotRules.freeSlots(used);
      if (_slot != null && !_free.contains(_slot)) _slot = null;
      _slot ??= _free.isEmpty ? null : (widget.initialSlot != null && _free.contains(widget.initialSlot) ? widget.initialSlot : null);
    });
  }

  Future<void> _pickDate() async {
    final p = _date.split('-').map(int.parse).toList();
    final today = Ist.today().split('-').map(int.parse).toList();
    final picked = await showDatePicker(context: context, initialDate: DateTime(p[0], p[1], p[2]), firstDate: DateTime(2020), lastDate: DateTime(today[0], today[1], today[2]));
    if (picked == null) return;
    setState(() => _date = '${picked.year.toString().padLeft(4, '0')}-${picked.month.toString().padLeft(2, '0')}-${picked.day.toString().padLeft(2, '0')}');
    await _loadFree();
  }

  Future<void> _addPhoto() async {
    final v = _vendor;
    final slot = _slot;
    if (v == null || slot == null) return;
    final photo = await Navigator.of(context).push<CapturedPhoto>(MaterialPageRoute(builder: (_) => CapturePhotoScreen(slotLabel: context.tr('slot.${slot.name}'), vendorName: v.name)));
    if (photo != null && mounted) setState(() => _photo = photo);
  }

  Future<void> _submit() async {
    setState(() {
      _attempted = true;
      _error = null;
    });
    final v = _vendor;
    final slot = _slot;
    final liters = Liters.parse(_liters.text);
    if (v == null || slot == null || !liters.ok || Validators.reason(_note.text) != null) return;
    setState(() => _busy = true);
    try {
      String? photoPath;
      if (_photo != null) {
        // A slot freed by a void is used again at the next revision, so the photo path follows it.
        final existing = await svc.entries.watch(Ist.entryId(v.uid, _date, slot)).first.timeout(const Duration(seconds: 4), onTimeout: () => null);
        photoPath = SlotRules.photoPath(v.uid, _date, slot, existing == null ? 1 : existing.revision + 1);
        await svc.submission.ensurePhotoUploaded(photoPath, _photo!.file);
      }
      await svc.api.adminCreateEntry(vendorId: v.uid, date: _date, slot: slot.name, liters: liters.value, note: _note.text.trim(), photoPath: photoPath, gps: _photo?.gps?.toMap());
      if (!mounted) return;
      showSnack(context, context.tr('behalf.saved'));
      Navigator.of(context).pop(true);
    } catch (e) {
      if (mounted) setState(() => _error = e is ApiException && e.message == 'slot-taken' ? context.tr('behalf.slotTaken') : errorText(context, e));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final liters = Liters.parse(_liters.text);
    final noteError = _attempted ? Validators.reason(_note.text) : null;
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('behalf.title'))),
      body: SafeArea(
        child: ListView(padding: const EdgeInsets.all(16), children: [
          if (widget.vendor != null)
            ListTile(tileColor: Colors.white, leading: const Icon(Icons.store), title: Text(widget.vendor!.name), subtitle: Text(widget.vendor!.shopName))
          else
            FutureBuilder<List<Vendor>>(
              future: svc.vendors.watchAll().first,
              builder: (context, snap) {
                final vendors = (snap.data ?? const <Vendor>[]).where((v) => v.status == 'active' || v.status == 'deactivated').toList()..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
                return DropdownButtonFormField<Vendor>(
                  value: _vendor,
                  isExpanded: true,
                  decoration: InputDecoration(labelText: context.tr('behalf.vendor')),
                  items: [for (final v in vendors) DropdownMenuItem(value: v, child: Text('${v.name} · ${v.shopName}', overflow: TextOverflow.ellipsis))],
                  onChanged: (v) {
                    setState(() => _vendor = v);
                    _loadFree();
                  },
                );
              },
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(icon: const Icon(Icons.calendar_today), label: Text(context.strings.date(_date)), onPressed: _pickDate),
          const SizedBox(height: 12),
          Text(context.tr('behalf.slot'), style: Theme.of(context).textTheme.titleSmall),
          if (_vendor == null) Text(context.tr('behalf.chooseVendor')) else if (_free.isEmpty) Text(context.tr('log.noFreeSlot')) else Wrap(spacing: 8, children: [for (final s in _free) ChoiceChip(label: Text(context.tr('slot.${s.name}')), selected: _slot == s, onSelected: (_) => setState(() => _slot = s))]),
          const SizedBox(height: 12),
          TextField(
            controller: _liters,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            decoration: InputDecoration(labelText: context.tr('log.litersLabel'), errorText: _attempted && !liters.ok ? context.tr('liters.error.${liters.error!.name}') : null),
            onChanged: (_) => setState(() {}),
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _note,
            maxLines: 2,
            maxLength: 200,
            decoration: InputDecoration(labelText: context.tr('behalf.note'), helperText: context.tr('validation.reasonMin', {'min': 5}), errorText: noteError == null ? null : context.tr('validation.reasonMin', {'min': 5})),
          ),
          BigButton(label: context.tr(_photo == null ? 'behalf.addPhoto' : 'behalf.photoAdded'), icon: _photo == null ? Icons.camera_alt : Icons.check_circle, outlined: true, onPressed: _slot == null ? null : _addPhoto),
          const SizedBox(height: 16),
          if (_error != null) Padding(padding: const EdgeInsets.only(bottom: 8), child: Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.error))),
          BigButton(label: context.tr('action.save'), busy: _busy, onPressed: _vendor != null && _slot != null ? _submit : null),
        ]),
      ),
    );
  }
}
