// Implements: PHO-007, SEC-006
import 'dart:typed_data';

import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';

import 'strings.dart';

/// Loads a delivery photo through an authenticated request (no public download link is ever created, SEC-006) and keeps the most
/// recent ones in memory.
// @req SEC-006, PHO-007
class PhotoCache {
  PhotoCache._();

  static final Map<String, Uint8List> _cache = {};
  static const int _max = 40;

  static Future<Uint8List?> load(String path) async {
    final hit = _cache.remove(path);
    if (hit != null) {
      _cache[path] = hit;
      return hit;
    }
    final data = await FirebaseStorage.instance.ref(path).getData(3 * 1024 * 1024);
    if (data == null) return null;
    _cache[path] = data;
    if (_cache.length > _max) _cache.remove(_cache.keys.first);
    return data;
  }
}

/// A photo thumbnail; tapping it opens the full-screen viewer with pinch-to-zoom (PHO-007).
// @req PHO-007, SEC-006
class StorageImage extends StatelessWidget {
  const StorageImage({super.key, required this.path, this.height = 180, this.openOnTap = true});

  final String? path;
  final double height;
  final bool openOnTap;

  @override
  Widget build(BuildContext context) {
    final p = path;
    if (p == null) return SizedBox(height: height, child: const Center(child: Icon(Icons.image_not_supported_outlined, size: 40)));
    return FutureBuilder<Uint8List?>(
      future: PhotoCache.load(p),
      builder: (context, snap) {
        if (snap.connectionState != ConnectionState.done) return SizedBox(height: height, child: const Center(child: CircularProgressIndicator()));
        final bytes = snap.data;
        if (bytes == null || snap.hasError) return SizedBox(height: height, child: const Center(child: Icon(Icons.broken_image_outlined, size: 40)));
        final image = Image.memory(bytes, height: height, fit: BoxFit.contain);
        if (!openOnTap) return image;
        return GestureDetector(onTap: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => PhotoViewerScreen(bytes: bytes))), child: image);
      },
    );
  }
}

/// Full screen, pinch to zoom (PHO-007).
// @req PHO-007
class PhotoViewerScreen extends StatelessWidget {
  const PhotoViewerScreen({super.key, required this.bytes});

  final Uint8List bytes;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(backgroundColor: Colors.black, foregroundColor: Colors.white, title: Text(context.tr('entry.photo'))),
      body: Center(child: InteractiveViewer(minScale: 1, maxScale: 6, child: Image.memory(bytes, fit: BoxFit.contain))),
    );
  }
}
