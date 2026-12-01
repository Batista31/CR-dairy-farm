// Implements: PHO-002, PHO-008, UI-011
import 'package:camera/camera.dart';
import 'package:flutter/material.dart';

import '../core/strings.dart';
import '../core/widgets.dart';
import 'location_service.dart';

/// The in-app camera. Photos can only be taken live: there is no gallery or file picker anywhere in the app (PHO-002).
// @req PHO-002, UI-011
class CameraCaptureView extends StatefulWidget {
  const CameraCaptureView({super.key, required this.onCaptured});

  /// Called with the path of the photo that was just taken.
  final ValueChanged<String> onCaptured;

  @override
  State<CameraCaptureView> createState() => _CameraCaptureViewState();
}

// @req PHO-002, PHO-008, UI-011
class _CameraCaptureViewState extends State<CameraCaptureView> {
  CameraController? _controller;
  bool _denied = false;
  bool _failed = false;
  bool _taking = false;

  @override
  void initState() {
    super.initState();
    _start();
  }

  Future<void> _start() async {
    try {
      final cameras = await availableCameras();
      final back = cameras.firstWhere((c) => c.lensDirection == CameraLensDirection.back, orElse: () => cameras.first);
      final controller = CameraController(back, ResolutionPreset.high, enableAudio: false, imageFormatGroup: ImageFormatGroup.jpeg);
      await controller.initialize();
      await controller.setFlashMode(FlashMode.off);
      if (!mounted) {
        await controller.dispose();
        return;
      }
      setState(() => _controller = controller);
    } on CameraException catch (e) {
      if (mounted) setState(() => e.code.toLowerCase().contains('denied') ? _denied = true : _failed = true);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    }
  }

  @override
  void dispose() {
    _controller?.dispose();
    super.dispose();
  }

  Future<void> _take() async {
    final c = _controller;
    if (c == null || _taking) return;
    setState(() => _taking = true);
    try {
      final file = await c.takePicture();
      widget.onCaptured(file.path);
    } catch (_) {
      if (mounted) setState(() => _failed = true);
    } finally {
      if (mounted) setState(() => _taking = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_denied) {
      return Padding(
        padding: const EdgeInsets.all(24),
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          const Icon(Icons.no_photography, size: 56),
          const SizedBox(height: 12),
          Text(context.tr('log.cameraDenied'), textAlign: TextAlign.center),
          const SizedBox(height: 16),
          BigButton(label: context.tr('log.openSettings'), onPressed: LocationService().openAppSettings),
        ]),
      );
    }
    if (_failed) return ErrorView(message: context.tr('log.cameraFailed'), onRetry: () => setState(() { _failed = false; _start(); }));
    final c = _controller;
    if (c == null || !c.value.isInitialized) return const LoadingView();
    return Column(children: [
      Expanded(child: ClipRect(child: Center(child: CameraPreview(c)))),
      Padding(
        padding: const EdgeInsets.all(16),
        child: SizedBox(
          height: 72,
          width: 72,
          child: FloatingActionButton.large(heroTag: 'shutter', onPressed: _taking ? null : _take, child: _taking ? const CircularProgressIndicator() : const Icon(Icons.camera_alt, size: 36)),
        ),
      ),
    ]);
  }
}
