import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

class LatLngArgs {
  final double? lat;
  final double? lng;
  const LatLngArgs({this.lat, this.lng});
}

class MapPickerScreen extends StatefulWidget {
  final LatLngArgs? initial;

  const MapPickerScreen({super.key, this.initial});

  @override
  State<MapPickerScreen> createState() => _MapPickerScreenState();
}

class _MapPickerScreenState extends State<MapPickerScreen> {
  final MapController _mapController = MapController();

  static const LatLng _fallbackCenter = LatLng(41.015137, 28.979530);

  LatLng _center = _fallbackCenter;
  LatLng? _selected;

  @override
  void initState() {
    super.initState();
    final initLat = widget.initial?.lat;
    final initLng = widget.initial?.lng;

    if (initLat != null && initLng != null) {
      _center = LatLng(initLat, initLng);
      _selected = _center;
    }
  }

  void _select(LatLng p) {
    setState(() => _selected = p);
  }

  void _confirm() {
    final p = _selected;
    if (p == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please tap on the map to select a location.')),
      );
      return;
    }
    Navigator.pop(context, LatLngArgs(lat: p.latitude, lng: p.longitude));
  }

  Future<void> _goToMyLocation() async {
    try {
      final enabled = await Geolocator.isLocationServiceEnabled();
      if (!enabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location services are disabled.')),
          );
        }
        return;
      }

      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied ||
          perm == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied.')),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      final p = LatLng(pos.latitude, pos.longitude);
      setState(() {
        _center = p;
        _selected = p;
      });

      _mapController.move(p, 17);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final selected = _selected;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pick Location'),
        actions: [
          IconButton(
            onPressed: _confirm,
            icon: const Icon(Icons.check),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToMyLocation,
        child: const Icon(Icons.my_location),
      ),
      body: FlutterMap(
        mapController: _mapController,
        options: MapOptions(
          initialCenter: _center,
          initialZoom: 16,
          onTap: (tapPosition, point) => _select(point),
        ),
        children: [
          TileLayer(
            urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
            userAgentPackageName: 'com.smartcampus.smart_campus_app',
          ),
          if (selected != null)
            MarkerLayer(
              markers: [
                Marker(
                  point: selected,
                  width: 44,
                  height: 44,
                  child: const Icon(Icons.location_pin, size: 44),
                ),
              ],
            ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: ElevatedButton(
            onPressed: _confirm,
            child: Text(
              selected == null
                  ? 'Select a point'
                  : 'Use ${selected.latitude.toStringAsFixed(6)}, ${selected.longitude.toStringAsFixed(6)}',
            ),
          ),
        ),
      ),
    );
  }
}
