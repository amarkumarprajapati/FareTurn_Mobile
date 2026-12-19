import 'dart:async';
import 'package:geolocator/geolocator.dart';
import 'location_provider.dart';

/// GPS implementation of [LocationProvider] using `geolocator`.
class GpsLocationProvider implements LocationProvider {
  @override
  Future<bool> isLocationServiceEnabled() {
    return Geolocator.isLocationServiceEnabled();
  }

  @override
  Future<LocationPermissionStatus> checkAndRequestPermission({
    bool requireBackground = false,
  }) async {
    final serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return LocationPermissionStatus.serviceDisabled;
    }

    var permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
    }

    if (permission == LocationPermission.denied) {
      return LocationPermissionStatus.denied;
    }
    if (permission == LocationPermission.deniedForever) {
      return LocationPermissionStatus.permanentlyDenied;
    }
    if (permission == LocationPermission.whileInUse) {
      return LocationPermissionStatus.grantedWhenInUse;
    }
    return LocationPermissionStatus.granted;
  }

  @override
  Future<LocationReading> getCurrentLocation() async {
    try {
      final pos = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 8),
        ),
      );
      return LocationReading(
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracyMeters: pos.accuracy,
        timestamp: pos.timestamp,
      );
    } catch (_) {
      final last = await Geolocator.getLastKnownPosition();
      if (last != null) {
        return LocationReading(
          latitude: last.latitude,
          longitude: last.longitude,
          accuracyMeters: last.accuracy,
          timestamp: last.timestamp,
        );
      }
      rethrow;
    }
  }

  @override
  Stream<LocationReading> watchLocation({int distanceFilterMeters = 2}) {
    return Geolocator.getPositionStream(
      locationSettings: LocationSettings(
        accuracy: LocationAccuracy.bestForNavigation,
        distanceFilter: distanceFilterMeters,
      ),
    ).map(
      (pos) => LocationReading(
        latitude: pos.latitude,
        longitude: pos.longitude,
        accuracyMeters: pos.accuracy,
        timestamp: pos.timestamp,
      ),
    );
  }
}
