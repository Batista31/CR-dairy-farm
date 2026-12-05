// Implements: PHO-002, PHO-003, PHO-004, PHO-005, PHO-008, EDT-001, VMG-005
import '../../core/ist.dart';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:path_provider/path_provider.dart';

import '../../core/errors.dart';
import '../../core/ids.dart';
import '../../core/strings.dart';
import '../../core/theme.dart';
import '../../core/widgets.dart';
import '../../data/models.dart';
import '../../media/camera_capture.dart';
import '../../media/location_service.dart';
import '../../media/photo_stamper.dart';
import '../../services.dart';

/// A photo taken with the in-app camera, stamped and compressed, with the phone's GPS position when there was one.
// @req PHO-002, PHO-003, PHO-004, PHO-005
class CapturedPhoto {
  const CapturedPhoto({required this.file, required this.capturedAt, required this.gps});

  final String file;
  final DateTime capturedAt;
  final Gps? gps;
}

/// Camera -> preview with Retake -> "Use this photo". Used to retake the photo of an entry (EDT-001) and to attach a photo when the
/// admin logs for a vendor (VMG-005). There is no gallery: only a live camera (PHO-002). Pops with a [CapturedPhoto].
// @req PHO-002, PHO-003, PHO-004, PHO-005, PHO-008, EDT-001, VMG-005
class CapturePhotoScreen extends StatefulWidget {
  const CapturePhotoScreen({super.key, required this.slotLabel, required this.vendorName});

  final String slotLabel;
  final String vendorName;

  @override
  State<CapturePhotoScreen> createState() => _CapturePhotoScreenState();
}

// @req PHO-002, PHO-003, PHO-004, PHO-005, PHO-008
class _CapturePhotoScreenState extends State<CapturePhotoScreen> {
  final String _id = newRequestId();
  LocationAccess? _access;
  Future<Gps?>? _gpsFuture;
  StampedPhoto? _stamped;
  DateTime? _capturedAt;
  Gps? _gps;
  bool _processing = false;
  bool _hasRaw = false;

  @override
  void initState() {
    super.initState();
    _prepare();
  }

  Future<void> _prepare() async {
    final access = await svc.location.ensureAccess();
    if (!mounted) return;
    setState(() => _access = access);
    if (access == LocationAccess.granted) _gpsFuture = svc.location.currentFix();
  }

  Future<void> _onCaptured(String path) async {
    final capturedAt = Ist.now();
    setState(() {
      _hasRaw = true;
      _processing = true;
      _capturedAt = capturedAt;
    });
    final gps = await _gpsFuture;
    try {
      final dir = Directory('${(await getApplicationDocumentsDirectory()).path}/pending_photos');
      await dir.create(recursive: true);
      final stamped = await PhotoStamper.stamp(sourcePath: path, outputPath: '${dir.path}/$_id.jpg', capturedAt: capturedAt, slotLabel: widget.slotLabel, vendorName: widget.vendorName);
      if (!mounted) return;
      setState(() {
        _gps = gps;
        _stamped = stamped;
        _processing = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _hasRaw = false;
        _processing = false;
      });
      showSnack(context, errorText(context, e));
    }
  }

  void _retake() {
    setState(() {
      _hasRaw = false;
      _stamped = null;
      _gps = null;
    });
    if (_access == LocationAccess.granted) _gpsFuture = svc.location.currentFix();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(context.tr('log.step.photo'))),
      body: SafeArea(child: _body(context)),
    );
  }

  Widget _body(BuildContext context) {
    final access = _access;
    if (access == null) return const LoadingView();
    if (access != LocationAccess.granted) {
      final off = access == LocationAccess.serviceOff;
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.location_off, size: 56),
          const SizedBox(height: 12),
          Text(context.tr(off ? 'log.locationOff' : 'log.locationNeeded'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          BigButton(label: context.tr('log.openSettings'), onPressed: off ? svc.location.openLocationSettings : svc.location.openAppSettings),
          TextButton(onPressed: () { setState(() => _access = null); _prepare(); }, child: Text(context.tr('action.retry'))),
        ]),
      );
    }
    if (!_hasRaw) return CameraCaptureView(onCaptured: _onCaptured);
    return Column(children: [
      Expanded(child: Padding(padding: const EdgeInsets.all(12), child: _stamped == null ? const Center(child: CircularProgressIndicator()) : Image.file(File(_stamped!.path), fit: BoxFit.contain))),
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
          Expanded(
            child: FilledButton(
              onPressed: _processing || _stamped == null ? null : () => Navigator.of(context).pop(CapturedPhoto(file: _stamped!.path, capturedAt: _capturedAt!, gps: _gps)),
              child: Text(context.tr('capture.use')),
            ),
          ),
        ]),
      ),
    ]);
  }
}
