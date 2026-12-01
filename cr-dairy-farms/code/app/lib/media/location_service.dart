// Implements: PHO-004
import 'dart:async';

import 'package:geolocator/geolocator.dart';

import '../data/models.dart';

// @req PHO-004
enum LocationAccess { granted, denied, deniedForever, serviceOff }

/// Records where a delivery was received. Without permission the vendor cannot log; without a fix after 20 s they still can,
/// and the entry is flagged for the admin (PHO-004).
// @req PHO-004
class LocationService {
  static const Duration fixTimeout = Duration(seconds: 20);

  Future<LocationAccess> ensureAccess() async {
    if (!await Geolocator.isLocationServiceEnabled()) return LocationAccess.serviceOff;
    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
    switch (permission) {
      case LocationPermission.denied:
        return LocationAccess.denied;
      case LocationPermission.deniedForever:
        return LocationAccess.deniedForever;
      default:
        return LocationAccess.granted;
    }
  }

  /// The current position, or null if none was found within 20 seconds.
  Future<Gps?> currentFix({Duration limit = fixTimeout}) async {
    try {
      final p = await Geolocator.getCurrentPosition(locationSettings: LocationSettings(accuracy: LocationAccuracy.high, timeLimit: limit));
      return Gps(lat: p.latitude, lng: p.longitude, accuracy: p.accuracy);
    } on TimeoutException {
      return null;
    } catch (_) {
      return null;
    }
  }

  Future<void> openAppSettings() => Geolocator.openAppSettings();

  Future<void> openLocationSettings() => Geolocator.openLocationSettings();
}
