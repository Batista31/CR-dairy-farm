// Implements: PHO-003, PHO-005
import 'dart:io';
import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
import 'package:flutter/painting.dart';
import 'package:image/image.dart' as img;

import '../core/ist.dart';

/// The text burned into the bottom of every delivery photo (PHO-003).
// @req PHO-003
class StampText {
  StampText._();

  static String _p(int n) => n.toString().padLeft(2, '0');

  /// "02-12-2026  14:35 IST"
  static String dateTimeLine(DateTime capturedAt) {
    final w = Ist.wall(capturedAt);
    return '${_p(w.day)}-${_p(w.month)}-${w.year}  ${_p(w.hour)}:${_p(w.minute)} IST';
  }

  static List<String> lines({required DateTime capturedAt, required String slotLabel, required String vendorName}) => [dateTimeLine(capturedAt), '$slotLabel  ·  $vendorName'];
}

// @req PHO-005
class StampedPhoto {
  const StampedPhoto({required this.path, required this.width, required this.height, required this.bytes});

  final String path;
  final int width;
  final int height;
  final int bytes;
}

// @req PHO-005
class _EncodeArgs {
  const _EncodeArgs(this.width, this.height, this.rgba);

  final int width;
  final int height;
  final Uint8List rgba;
}

/// JPEG, quality 80 (lower only if the file is still over 500 KB). Runs in a background isolate.
// @req PHO-005
Uint8List _encodeJpeg(_EncodeArgs a) {
  final image = img.Image.fromBytes(width: a.width, height: a.height, bytes: a.rgba.buffer, numChannels: 4);
  Uint8List out = Uint8List(0);
  for (final quality in const [80, 70, 60, 50]) {
    out = Uint8List.fromList(img.encodeJpg(image, quality: quality));
    if (out.length <= PhotoStamper.targetBytes) break;
  }
  return out;
}

/// Shrinks a camera photo to 1600 px on its longest edge, burns the date/time/slot/vendor stamp into the pixels, and saves a JPEG.
// @req PHO-003, PHO-005, NFR-004
class PhotoStamper {
  PhotoStamper._();

  static const int maxEdge = 1600;
  static const int targetBytes = 500 * 1024;

  static Future<StampedPhoto> stamp({
    required String sourcePath,
    required String outputPath,
    required DateTime capturedAt,
    required String slotLabel,
    required String vendorName,
  }) async {
    final source = await File(sourcePath).readAsBytes();
    final buffer = await ui.ImmutableBuffer.fromUint8List(source);
    final descriptor = await ui.ImageDescriptor.encoded(buffer);
    final longest = math.max(descriptor.width, descriptor.height);
    int? targetWidth;
    int? targetHeight;
    if (longest > maxEdge) {
      if (descriptor.width >= descriptor.height) {
        targetWidth = maxEdge;
      } else {
        targetHeight = maxEdge;
      }
    }
    final codec = await descriptor.instantiateCodec(targetWidth: targetWidth, targetHeight: targetHeight);
    final image = (await codec.getNextFrame()).image;
    final w = image.width;
    final h = image.height;

    final recorder = ui.PictureRecorder();
    final canvas = ui.Canvas(recorder);
    canvas.drawImage(image, ui.Offset.zero, ui.Paint());

    // A dark band keeps the white text readable on light and dark photos.
    final fontSize = w / 26;
    final padding = fontSize * 0.6;
    final painter = TextPainter(
      text: TextSpan(
        text: StampText.lines(capturedAt: capturedAt, slotLabel: slotLabel, vendorName: vendorName).join('\n'),
        style: TextStyle(color: const ui.Color(0xFFFFFFFF), fontSize: fontSize, fontWeight: FontWeight.w600, height: 1.25),
      ),
      textDirection: TextDirection.ltr,
      maxLines: 2,
      ellipsis: '…',
    )..layout(maxWidth: w - padding * 2);
    final bandHeight = painter.height + padding * 2;
    canvas.drawRect(ui.Rect.fromLTWH(0, h - bandHeight, w.toDouble(), bandHeight), ui.Paint()..color = const ui.Color(0xB3000000));
    painter.paint(canvas, ui.Offset(padding, h - bandHeight + padding));

    final stamped = await recorder.endRecording().toImage(w, h);
    final data = await stamped.toByteData(format: ui.ImageByteFormat.rawRgba);
    final rgba = data!.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes);
    final jpeg = await compute(_encodeJpeg, _EncodeArgs(w, h, rgba));
    await File(outputPath).writeAsBytes(jpeg, flush: true);
    return StampedPhoto(path: outputPath, width: w, height: h, bytes: jpeg.length);
  }
}
