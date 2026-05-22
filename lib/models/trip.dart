class Trip {
  final int? id;
  final String title;
  final DateTime startTime;
  final DateTime? endTime;
  final double totalDistance; // in meters
  final bool isSynced;

  Trip({
    this.id,
    required this.title,
    required this.startTime,
    this.endTime,
    this.totalDistance = 0,
    this.isSynced = false,
  });

  Map<String, dynamic> toMap() {
    return {
      'id': id,
      'title': title,
      'start_time': startTime.toIso8601String(),
      'end_time': endTime?.toIso8601String(),
      'total_distance': totalDistance,
      'is_synced': isSynced ? 1 : 0,
    };
  }

  factory Trip.fromMap(Map<String, dynamic> map) {
    return Trip(
      id: map['id'],
      title: map['title'],
      startTime: DateTime.parse(map['start_time']),
      endTime: map['end_time'] != null ? DateTime.parse(map['end_time']) : null,
      totalDistance: map['total_distance'] ?? 0,
      isSynced: map['is_synced'] == 1,
    );
  }

  Trip copyWith({
    int? id,
    String? title,
    DateTime? startTime,
    DateTime? endTime,
    double? totalDistance,
    bool? isSynced,
  }) {
    return Trip(
      id: id ?? this.id,
      title: title ?? this.title,
      startTime: startTime ?? this.startTime,
      endTime: endTime ?? this.endTime,
      totalDistance: totalDistance ?? this.totalDistance,
      isSynced: isSynced ?? this.isSynced,
    );
  }
}
