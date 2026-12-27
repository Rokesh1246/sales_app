import 'dart:async';

import 'package:flutter/services.dart';
import 'package:geocoding/geocoding.dart';
import 'package:geolocator/geolocator.dart';

/// Result returned when fetching the device's current GPS location.
class LocationFetchResult {
  const LocationFetchResult({
    this.latitude,
    this.longitude,
    this.address,
    this.errorMessage,
  });

  final double? latitude;
  final double? longitude;
  final String? address;
  final String? errorMessage;

  bool get isSuccess => latitude != null && longitude != null;
}

/// Proximity bucket comparing follow-up location against the saved lead location.
enum ProximityLevel {
  /// Within 5 km — lead verified / successful (Green).
  withinRange,

  /// Between 5 km and 50 km — moderate / away (Orange).
  moderate,

  /// Beyond 50 km — far away (Red).
  far,
}

/// Result of comparing two GPS coordinates in kilometers.
class DistanceCheckResult {
  const DistanceCheckResult({
    required this.distanceKm,
    required this.level,
    required this.label,
  });

  final double distanceKm;
  final ProximityLevel level;
  final String label;
}

/// Fetches GPS latitude/longitude and reverse-geocoded address safely.
class LocationService {
  LocationService._();

  /// Optional override used by tests to avoid platform channel calls.
  static Future<LocationFetchResult> Function()? testOverride;

  /// Compares follow-up coordinates against the lead's saved coordinates.
  /// Returns `null` if any coordinate is missing.
  static DistanceCheckResult? compareDistance({
    required double? leadLat,
    required double? leadLng,
    required double? followUpLat,
    required double? followUpLng,
  }) {
    if (leadLat == null ||
        leadLng == null ||
        followUpLat == null ||
        followUpLng == null) {
      return null;
    }
    final meters = Geolocator.distanceBetween(
      leadLat,
      leadLng,
      followUpLat,
      followUpLng,
    );
    final km = meters / 1000.0;
    final formatted = km.toStringAsFixed(1);
    if (km <= 5.0) {
      return DistanceCheckResult(
        distanceKm: km,
        level: ProximityLevel.withinRange,
        label: '$formatted km • Lead Successful',
      );
    }
    if (km > 50.0) {
      return DistanceCheckResult(
        distanceKm: km,
        level: ProximityLevel.far,
        label: '$formatted km • Far (>50 km)',
      );
    }
    return DistanceCheckResult(
      distanceKm: km,
      level: ProximityLevel.moderate,
      label: km > 10.0
          ? '$formatted km • Away (>10 km)'
          : '$formatted km • Away (>5 km)',
    );
  }

  static Future<LocationFetchResult> fetchCurrentLocation() async {
    final override = testOverride;
    if (override != null) {
      return override();
    }

    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled()
          .timeout(const Duration(seconds: 5));
      if (!serviceEnabled) {
        return const LocationFetchResult(
          errorMessage: 'Location service is turned off. Please enable GPS.',
        );
      }

      var permission = await Geolocator.checkPermission()
          .timeout(const Duration(seconds: 5));
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          return const LocationFetchResult(
            errorMessage: 'Location permission denied.',
          );
        }
      }

      if (permission == LocationPermission.deniedForever) {
        return const LocationFetchResult(
          errorMessage:
              'Location permission permanently denied. Enable it in Settings.',
        );
      }

      final position = await Geolocator.getCurrentPosition(
        locationSettings: const LocationSettings(
          accuracy: LocationAccuracy.high,
          timeLimit: Duration(seconds: 12),
        ),
      );

      String? formattedAddress;
      try {
        final placemarks = await Geocoding()
            .placemarkFromCoordinates(position.latitude, position.longitude)
            .timeout(const Duration(seconds: 6));
        if (placemarks.isNotEmpty) {
          formattedAddress = _formatPlacemark(placemarks.first);
        }
      } catch (_) {
        // Keep GPS coordinates even when reverse geocoding is unavailable.
      }

      return LocationFetchResult(
        latitude: position.latitude,
        longitude: position.longitude,
        address: formattedAddress,
      );
    } on MissingPluginException {
      return const LocationFetchResult(
        errorMessage: 'Location service unavailable on this device.',
      );
    } on TimeoutException {
      return const LocationFetchResult(
        errorMessage: 'Timed out fetching current location.',
      );
    } catch (e) {
      return LocationFetchResult(
        errorMessage: 'Unable to fetch location: $e',
      );
    }
  }

  static String? _formatPlacemark(Placemark p) {
    final parts = <String>[
      if (p.street != null && p.street!.trim().isNotEmpty) p.street!.trim(),
      if (p.subLocality != null && p.subLocality!.trim().isNotEmpty)
        p.subLocality!.trim(),
      if (p.locality != null && p.locality!.trim().isNotEmpty)
        p.locality!.trim(),
      if (p.administrativeArea != null &&
          p.administrativeArea!.trim().isNotEmpty)
        p.administrativeArea!.trim(),
      if (p.postalCode != null && p.postalCode!.trim().isNotEmpty)
        p.postalCode!.trim(),
    ];
    if (parts.isEmpty) return null;
    final unique = <String>[];
    for (final part in parts) {
      if (!unique.contains(part)) {
        unique.add(part);
      }
    }
    return unique.join(', ');
  }
}
