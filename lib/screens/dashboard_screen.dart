import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:font_awesome_flutter/font_awesome_flutter.dart';
import 'package:intl/intl.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:geolocator/geolocator.dart';
import '../providers/location_provider.dart';
import '../providers/auth_provider.dart';
import '../core/app_theme.dart';
import 'history_screen.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  final MapController _mapController = MapController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<LocationProvider>().fetchCurrentLocation().catchError((e) {
        debugPrint("Initial location fetch failed: $e");
      });
    });
  }

  bool _isCenteringMap = false;

  Future<void> _centerMap() async {
    if (_isCenteringMap) return;
    
    setState(() {
      _isCenteringMap = true;
    });

    final provider = context.read<LocationProvider>();
    try {
      await provider.fetchCurrentLocation();

      if (provider.currentLocation != null) {
        _mapController.move(
          LatLng(provider.currentLocation!.latitude, provider.currentLocation!.longitude),
          15,
        );
      }
    } catch (e) {
      if (mounted) {
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('Location Access Required'),
            content: Text(e.toString()),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  if (e.toString().contains('services')) {
                    Geolocator.openLocationSettings();
                  } else {
                    Geolocator.openAppSettings();
                  }
                },
                child: const Text('Open Settings'),
              ),
            ],
          ),
        );
      }
    }

    if (mounted) {
      setState(() {
        _isCenteringMap = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final locationProvider = context.watch<LocationProvider>();
    final isTracking = locationProvider.isTracking;

    return Scaffold(
      body: Stack(
        children: [
          // Background Map
          _buildMap(locationProvider),
          
          // Overlay UI
          SafeArea(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildHeader(),
                  const Spacer(),
                  Align(
                    alignment: Alignment.centerRight,
                    child: FloatingActionButton(
                      mini: true,
                      backgroundColor: AppTheme.surfaceColor.withOpacity(0.9),
                      onPressed: _isCenteringMap ? null : _centerMap,
                      child: _isCenteringMap
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : const Icon(Icons.my_location, color: Colors.white),
                    ),
                  ),
                  const SizedBox(height: 10),
                  _buildStatsCard(locationProvider),
                  const SizedBox(height: 20),
                  _buildControls(locationProvider),
                  const SizedBox(height: 10),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMap(LocationProvider provider) {
    LatLng? currentCenter;
    if (provider.currentPoints.isNotEmpty) {
      final lastPoint = provider.currentPoints.last;
      currentCenter = LatLng(lastPoint.latitude, lastPoint.longitude);
    } else if (provider.currentLocation != null) {
      currentCenter = LatLng(
        provider.currentLocation!.latitude,
        provider.currentLocation!.longitude,
      );
    }

    return FlutterMap(
      mapController: _mapController,
      options: MapOptions(
        initialCenter: currentCenter ?? const LatLng(0, 0),
        initialZoom: 15,
      ),
      children: [
        TileLayer(
          urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
          userAgentPackageName: 'com.antigravity.agps',
        ),
        if (provider.currentPoints.isNotEmpty)
          PolylineLayer(
            polylines: [
              Polyline(
                points: provider.currentPoints
                    .map((p) => LatLng(p.latitude, p.longitude))
                    .toList(),
                color: AppTheme.primaryColor,
                strokeWidth: 4,
              ),
            ],
          ),
        if (provider.currentPoints.isNotEmpty || provider.currentLocation != null)
          MarkerLayer(
            markers: [
              Marker(
                point: provider.currentPoints.isNotEmpty
                    ? LatLng(provider.currentPoints.last.latitude, provider.currentPoints.last.longitude)
                    : LatLng(provider.currentLocation!.latitude, provider.currentLocation!.longitude),
                width: 40,
                height: 40,
                child: Container(
                  decoration: BoxDecoration(
                    color: AppTheme.primaryColor,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppTheme.primaryColor.withOpacity(0.5),
                        blurRadius: 10,
                        spreadRadius: 5,
                      ),
                    ],
                  ),
                  child: const Icon(Icons.navigation, color: Colors.white, size: 20),
                ),
              ),
            ],
          ),
      ],
    );
  }

  Widget _buildHeader() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'A-GPS',
              style: Theme.of(context).textTheme.displayLarge?.copyWith(
                    letterSpacing: -1,
                    fontSize: 40,
                  ),
            ),
            Text(
              'Route Tracker',
              style: TextStyle(
                color: Colors.white.withOpacity(0.6),
                fontSize: 16,
              ),
            ),
          ],
        ),
        Row(
          children: [
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(15),
              ),
              child: IconButton(
                icon: const Icon(Icons.history, color: Colors.white),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const HistoryScreen()),
                  );
                },
              ),
            ),
            const SizedBox(width: 10),
            Container(
              decoration: BoxDecoration(
                color: AppTheme.surfaceColor.withValues(alpha: 0.8),
                borderRadius: BorderRadius.circular(15),
              ),
              child: IconButton(
                icon: const Icon(Icons.logout, color: Colors.redAccent),
                onPressed: () {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Logout'),
                      content: const Text('Are you sure you want to logout?'),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            context.read<AuthProvider>().signOut();
                          },
                          style: TextButton.styleFrom(foregroundColor: Colors.redAccent),
                          child: const Text('Logout'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsCard(LocationProvider provider) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: AppTheme.surfaceColor.withOpacity(0.9),
        borderRadius: BorderRadius.circular(30),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceAround,
        children: [
          _statItem(
            'Distance',
            '${(provider.totalDistance / 1000).toStringAsFixed(2)}',
            'km',
          ),
          _statItem(
            'Points',
            '${provider.currentPoints.length}',
            'pts',
          ),
          _statItem(
            'Status',
            provider.isTracking ? 'REC' : 'IDLE',
            '',
            color: provider.isTracking ? Colors.red : Colors.grey,
          ),
        ],
      ),
    );
  }

  Widget _statItem(String label, String value, String unit, {Color? color}) {
    return Column(
      children: [
        Text(
          label,
          style: TextStyle(
            color: Colors.white.withOpacity(0.5),
            fontSize: 12,
          ),
        ),
        const SizedBox(height: 4),
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: value,
                style: GoogleFonts.outfit(
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                  color: color ?? Colors.white,
                ),
              ),
              TextSpan(
                text: ' $unit',
                style: const TextStyle(fontSize: 12, color: Colors.white60),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildControls(LocationProvider provider) {
    return Row(
      children: [
        Expanded(
          child: GestureDetector(
            onTap: () {
              if (provider.isTracking) {
                provider.stopTracking();
              } else {
                provider.startTracking().catchError((e) {
                  showDialog(
                    context: context,
                    builder: (context) => AlertDialog(
                      title: const Text('Location Access Required'),
                      content: Text(e.toString()),
                      actions: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel'),
                        ),
                        TextButton(
                          onPressed: () {
                            Navigator.pop(context);
                            if (e.toString().contains('services')) {
                              Geolocator.openLocationSettings();
                            } else {
                              Geolocator.openAppSettings();
                            }
                          },
                          child: const Text('Open Settings'),
                        ),
                      ],
                    ),
                  );
                });
              }
            },
            child: Container(
              height: 70,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: provider.isTracking
                      ? [Colors.redAccent, Colors.red]
                      : [AppTheme.primaryColor, AppTheme.accentColor],
                ),
                borderRadius: BorderRadius.circular(20),
                boxShadow: [
                  BoxShadow(
                    color: (provider.isTracking ? Colors.red : AppTheme.primaryColor)
                        .withOpacity(0.4),
                    blurRadius: 20,
                    offset: const Offset(0, 10),
                  ),
                ],
              ),
              child: Center(
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      provider.isTracking ? Icons.stop : Icons.play_arrow,
                      color: Colors.white,
                    ),
                    const SizedBox(width: 10),
                    Text(
                      provider.isTracking ? 'STOP TRACKING' : 'START JOURNEY',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 1.2,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
