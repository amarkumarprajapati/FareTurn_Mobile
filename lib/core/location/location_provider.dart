/// Abstract proximity/location provider.
/// Allows swapping or augmenting GPS with Bluetooth/BLE proximity in the future
/// without modifying UI screens.
abstract class LocationProvider {
  Future<bool> isLocationServiceEnabled();
  Future<LocationPermissionStatus> checkAndRequestPermission({
    bool requireBackground = false,
  });
  Future<LocationReading> getCurrentLocation();
  Stream<LocationReading> watchLocation({int distanceFilterMeters = 2});
}

enum LocationPermissionStatus {
  granted,
  grantedWhenInUse,
  denied,
  permanentlyDenied,
  serviceDisabled,
}

class LocationReading {
  const LocationReading({
    required this.latitude,
    required this.longitude,
    required this.accuracyMeters,
    required this.timestamp,
  });

  final double latitude;
  final double longitude;
  final double accuracyMeters;
  final DateTime timestamp;
}
