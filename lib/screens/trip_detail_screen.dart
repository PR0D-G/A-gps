import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:http/http.dart' as http;
import '../models/trip.dart';
import '../models/location_point.dart';
import '../core/database_helper.dart';
import '../core/app_theme.dart';

class TripDetailScreen extends StatefulWidget {
  final Trip trip;

  const TripDetailScreen({super.key, required this.trip});

  @override
  State<TripDetailScreen> createState() => _TripDetailScreenState();
}

class _TripDetailScreenState extends State<TripDetailScreen> {
  late Future<Map<String, dynamic>> _tripDataFuture;

  @override
  void initState() {
    super.initState();
    _tripDataFuture = _loadTripData();
  }

  Future<Map<String, dynamic>> _loadTripData() async {
    final points = await DatabaseHelper.instance.getPointsForTrip(widget.trip.id!);
    final latLngPoints = points.map((p) => LatLng(p.latitude, p.longitude)).toList();
    final routePoints = await _getRoutePolyline(latLngPoints);
    return {
      'points': points,
      'latLngPoints': latLngPoints,
      'routePoints': routePoints,
    };
  }

  Future<List<LatLng>> _getRoutePolyline(List<LatLng> points) async {
    if (points.isEmpty) return [];
    if (points.length < 2) return points;

    // Simplify to max 100 points for OSRM
    List<LatLng> simplified = [];
    if (points.length <= 100) {
      simplified = points;
    } else {
      int step = (points.length / 100).ceil();
      for (int i = 0; i < points.length; i += step) {
        simplified.add(points[i]);
      }
      if (simplified.last != points.last) {
        simplified.add(points.last);
      }
    }

    String coords = simplified.map((p) => '${p.longitude},${p.latitude}').join(';');
    final url = Uri.parse('http://router.project-osrm.org/route/v1/driving/$coords?overview=full&geometries=geojson');

    try {
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['routes'] != null && data['routes'].isNotEmpty) {
          final coordinates = data['routes'][0]['geometry']['coordinates'] as List;
          return coordinates.map((c) => LatLng(c[1], c[0])).toList();
        }
      }
    } catch (e) {
      debugPrint('Error fetching route: $e');
    }
    
    // Fallback to straight lines
    return points;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(widget.trip.title),
      ),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _tripDataFuture,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          
          if (!snapshot.hasData || (snapshot.data!['points'] as List).isEmpty) {
            return const Center(child: Text('No route data available'));
          }

          final points = snapshot.data!['points'] as List<LocationPoint>;
          final latLngPoints = snapshot.data!['latLngPoints'] as List<LatLng>;
          final routePoints = snapshot.data!['routePoints'] as List<LatLng>;
          
          // Calculate bounds
          double minLat = latLngPoints[0].latitude;
          double maxLat = latLngPoints[0].latitude;
          double minLng = latLngPoints[0].longitude;
          double maxLng = latLngPoints[0].longitude;

          for (var p in latLngPoints) {
            if (p.latitude < minLat) minLat = p.latitude;
            if (p.latitude > maxLat) maxLat = p.latitude;
            if (p.longitude < minLng) minLng = p.longitude;
            if (p.longitude > maxLng) maxLng = p.longitude;
          }

          return Stack(
            children: [
              FlutterMap(
                options: MapOptions(
                  initialCenter: LatLng(
                    (minLat + maxLat) / 2,
                    (minLng + maxLng) / 2,
                  ),
                  initialZoom: 14,
                ),
                children: [
                  TileLayer(
                    urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                    userAgentPackageName: 'com.antigravity.agps',
                  ),
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: routePoints,
                        color: AppTheme.primaryColor,
                        strokeWidth: 5,
                      ),
                    ],
                  ),
                  MarkerLayer(
                    markers: [
                      // Start Marker
                      Marker(
                        point: latLngPoints.first,
                        width: 30,
                        height: 30,
                        child: const Icon(Icons.location_on, color: Colors.green, size: 30),
                      ),
                      // End Marker
                      Marker(
                        point: latLngPoints.last,
                        width: 30,
                        height: 30,
                        child: const Icon(Icons.flag, color: Colors.red, size: 30),
                      ),
                    ],
                  ),
                ],
              ),
              Positioned(
                bottom: 30,
                left: 20,
                right: 20,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: AppTheme.surfaceColor.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: Colors.white10),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceAround,
                    children: [
                      _detailStat('Distance', '${(widget.trip.totalDistance / 1000).toStringAsFixed(2)} km'),
                      _detailStat('Points', '${points.length}'),
                      _detailStat('Avg Speed', '${_calculateAvgSpeed(points)} km/h'),
                    ],
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _detailStat(String label, String value) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(label, style: const TextStyle(color: Colors.white54, fontSize: 12)),
        const SizedBox(height: 4),
        Text(value, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
      ],
    );
  }

  String _calculateAvgSpeed(List<LocationPoint> points) {
    if (points.isEmpty) return '0';
    double totalSpeed = 0;
    for (var p in points) {
      totalSpeed += p.speed;
    }
    return (totalSpeed / points.length * 3.6).toStringAsFixed(1); // Convert m/s to km/h
  }
}
