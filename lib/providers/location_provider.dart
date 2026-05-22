import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:latlong2/latlong.dart';
import '../models/trip.dart';
import '../models/location_point.dart';
import '../core/database_helper.dart';

class LocationProvider with ChangeNotifier {
  bool _isTracking = false;
  Trip? _currentTrip;
  List<LocationPoint> _currentPoints = [];
  StreamSubscription<Position>? _positionSubscription;
  double _totalDistance = 0;
  Position? _lastPosition;

  Position? _currentLocation;

  bool get isTracking => _isTracking;
  Trip? get currentTrip => _currentTrip;
  List<LocationPoint> get currentPoints => _currentPoints;
  double get totalDistance => _totalDistance;
  Position? get currentLocation => _lastPosition ?? _currentLocation;

  LocationProvider() {
    Connectivity().onConnectivityChanged.listen((List<ConnectivityResult> results) {
      if (results.isNotEmpty && results.first != ConnectivityResult.none) {
        uploadPendingTrips();
      }
    });
  }

  Future<void> fetchCurrentLocation() async {
    bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    LocationPermission permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    _currentLocation = await Geolocator.getCurrentPosition(
      locationSettings: const LocationSettings(accuracy: LocationAccuracy.high)
    );
    notifyListeners();
  }

  Future<void> startTracking() async {
    bool serviceEnabled;
    LocationPermission permission;

    serviceEnabled = await Geolocator.isLocationServiceEnabled();
    if (!serviceEnabled) {
      return Future.error('Location services are disabled.');
    }

    permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied) {
        return Future.error('Location permissions are denied');
      }
    }

    if (permission == LocationPermission.deniedForever) {
      return Future.error('Location permissions are permanently denied.');
    }

    // Request notification permission for foreground service (Android 13+)
    if (defaultTargetPlatform == TargetPlatform.android) {
      await Permission.notification.request();
    }

    // Start a new trip
    final newTrip = Trip(
      title: 'Trip ${DateTime.now().toString().substring(0, 16)}',
      startTime: DateTime.now(),
    );
    final id = await DatabaseHelper.instance.insertTrip(newTrip);
    _currentTrip = newTrip.copyWith(id: id);
    _currentPoints = [];
    _totalDistance = 0;
    _lastPosition = null;
    _isTracking = true;
    notifyListeners();

    LocationSettings locationSettings;
    
    if (defaultTargetPlatform == TargetPlatform.android) {
      locationSettings = AndroidSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
        forceLocationManager: true,
        intervalDuration: const Duration(seconds: 10),
        foregroundNotificationConfig: const ForegroundNotificationConfig(
          notificationText: "AGPS is tracking your location in the background",
          notificationTitle: "Trip in Progress",
          enableWakeLock: true,
        ),
      );
    } else if (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.macOS) {
      locationSettings = AppleSettings(
        accuracy: LocationAccuracy.high,
        activityType: ActivityType.fitness,
        distanceFilter: 10,
        pauseLocationUpdatesAutomatically: true,
        showBackgroundLocationIndicator: true,
      );
    } else {
      locationSettings = const LocationSettings(
        accuracy: LocationAccuracy.high,
        distanceFilter: 10,
      );
    }

    _positionSubscription = Geolocator.getPositionStream(
      locationSettings: locationSettings,
    ).listen((Position position) {
      _addPoint(position);
    });
  }

  Future<void> stopTracking() async {
    if (!_isTracking) return;

    await _positionSubscription?.cancel();
    _positionSubscription = null;

    if (_currentTrip != null) {
      final updatedTrip = _currentTrip!.copyWith(
        endTime: DateTime.now(),
        totalDistance: _totalDistance,
      );
      await DatabaseHelper.instance.updateTrip(updatedTrip);
    }

    _isTracking = false;
    _currentTrip = null;
    _lastPosition = null;
    notifyListeners();

    // Trigger an upload right after stopping
    final connectivityResults = await Connectivity().checkConnectivity();
    if (connectivityResults.isNotEmpty && connectivityResults.first != ConnectivityResult.none) {
      uploadPendingTrips();
    }
  }

  Future<void> uploadPendingTrips() async {
    final pendingTrips = await DatabaseHelper.instance.getUnsyncedTrips();
    for (var trip in pendingTrips) {
      try {
        final points = await DatabaseHelper.instance.getPointsForTrip(trip.id!);
        
        // Convert to JSON-friendly map
        final tripData = trip.toMap();
        tripData['points'] = points.map((p) => p.toMap()).toList();

        await FirebaseFirestore.instance
            .collection('trips')
            .doc(trip.id.toString())
            .set(tripData);

        await DatabaseHelper.instance.markTripAsSynced(trip.id!);
      } catch (e) {
        debugPrint("Failed to upload trip ${trip.id}: $e");
      }
    }
  }

  void _addPoint(Position position) async {
    if (_currentTrip == null) return;

    if (_lastPosition != null) {
      _totalDistance += Geolocator.distanceBetween(
        _lastPosition!.latitude,
        _lastPosition!.longitude,
        position.latitude,
        position.longitude,
      );
    }
    _lastPosition = position;

    final point = LocationPoint(
      tripId: _currentTrip!.id!,
      latitude: position.latitude,
      longitude: position.longitude,
      altitude: position.altitude,
      speed: position.speed,
      timestamp: DateTime.now(),
    );

    await DatabaseHelper.instance.insertPoint(point);
    _currentPoints.add(point);
    notifyListeners();
  }

  @override
  void dispose() {
    _positionSubscription?.cancel();
    super.dispose();
  }
}
