class LocationPoint {
  final int? id;
  final int tripId;
  final double latitude;
  final double longitude;
  final double altitude;
  final double speed;
  final DateTime timestamp;

  LocationPoint({
    this.id,
    required this.tripId,
    required this.latitude,
    required this.longitude,
    this.altitude = 0,
    this.speed = 0,
    required this.timestamp,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'trip_id': tripId,
      'latitude': latitude,
      'longitude': longitude,
      'altitude': altitude,
      'speed': speed,
      'timestamp': timestamp.toIso8601String(),
    };
  }

  factory LocationPoint.fromMap(Map<String, dynamic> map) {
    return LocationPoint(
      id: map['id'],
      tripId: map['trip_id'],
      latitude: map['latitude'],
      longitude: map['longitude'],
      altitude: map['altitude'] ?? 0,
      speed: map['speed'] ?? 0,
      timestamp: DateTime.parse(map['timestamp']),
    );
  }
}
