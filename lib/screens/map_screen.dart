import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'report_details_screen.dart';

class MapScreen extends StatefulWidget {
  final bool pickMode;
  final LatLng? initial;

  const MapScreen({
    super.key,
    this.pickMode = false,
    this.initial,
  });

  @override
  State<MapScreen> createState() => _MapScreenState();
}

class _MapScreenState extends State<MapScreen> {
  final MapController _controller = MapController();

  static const LatLng _defaultCenter = LatLng(41.015137, 28.979530);

  LatLng? _selected; // used for pick mode
  DocumentSnapshot<Map<String, dynamic>>? _selectedReport; // used for view mode

  @override
  void initState() {
    super.initState();
    _selected = widget.initial;
  }

  // Firestore stream (reads users/*/reports/*)
  Stream<QuerySnapshot<Map<String, dynamic>>> _reportsStream() {
    return FirebaseFirestore.instance.collectionGroup('reports').snapshots();
  }

  Future<void> _goToMyLocation() async {
    try {
      final serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location services are disabled.')),
          );
        }
        return;
      }

      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Location permission denied.')),
          );
        }
        return;
      }

      final pos = await Geolocator.getCurrentPosition();
      final me = LatLng(pos.latitude, pos.longitude);

      if (widget.pickMode) {
        setState(() => _selected = me);
      }

      _controller.move(me, 16);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to get location: $e')),
        );
      }
    }
  }

  void _onTapMap(TapPosition tapPosition, LatLng latlng) {
    if (widget.pickMode) {
      setState(() => _selected = latlng);
      return;
    }

    // view mode: tap on map closes the report card
    setState(() => _selectedReport = null);
  }

  void _donePick() {
    if (!widget.pickMode) return;
    if (_selected == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select a location on the map.')),
      );
      return;
    }
    Navigator.pop(context, _selected);
  }

  String _timeAgoFromTimestamp(dynamic ts) {
    if (ts is! Timestamp) return '-';
    final dt = ts.toDate();
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  LatLng? _docToLatLng(Map<String, dynamic> data) {
    // Supports both: lat/lng OR GeoPoint location
    final lat = data['lat'];
    final lng = data['lng'];

    if (lat is num && lng is num) {
      return LatLng(lat.toDouble(), lng.toDouble());
    }

    final loc = data['location'];
    if (loc is GeoPoint) {
      return LatLng(loc.latitude, loc.longitude);
    }

    return null;
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'Health':
        return Icons.health_and_safety;
      case 'Security':
        return Icons.shield;
      case 'Environment':
        return Icons.eco;
      case 'Lost-Found':
      case 'Lost & Found':
        return Icons.backpack;
      case 'Technical':
        return Icons.build;
      default:
        return Icons.report;
    }
  }

  @override
  Widget build(BuildContext context) {
    final center = _selected ?? widget.initial ?? _defaultCenter;

    return Scaffold(
      appBar: AppBar(
        title: Text(widget.pickMode ? 'Pick Location' : 'Reports Map'),
        actions: [
          IconButton(
            onPressed: _goToMyLocation,
            icon: const Icon(Icons.my_location),
          ),
          if (widget.pickMode)
            TextButton(
              onPressed: _donePick,
              child: const Text('DONE'),
            ),
        ],
      ),
      body: Stack(
        children: [
          // MAP
          FlutterMap(
            mapController: _controller,
            options: MapOptions(
              initialCenter: center,
              initialZoom: 13,
              onTap: _onTapMap,
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.smartcampus.smart_campus_app',
              ),

              // PICK MODE MARKER (single)
              if (widget.pickMode && _selected != null)
                MarkerLayer(
                  markers: [
                    Marker(
                      point: _selected!,
                      width: 44,
                      height: 44,
                      child: const Icon(
                        Icons.location_pin,
                        size: 44,
                        color: Colors.red,
                      ),
                    ),
                  ],
                ),

              // VIEW MODE MARKERS (all reports)
              if (!widget.pickMode)
                StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: _reportsStream(),
                  builder: (context, snap) {
                    if (!snap.hasData) {
                      return const SizedBox.shrink();
                    }

                    final docs = snap.data!.docs;

                    final markers = <Marker>[];
                    for (final d in docs) {
                      final data = d.data();
                      final point = _docToLatLng(data);
                      if (point == null) continue;

                      final type = (data['type'] ?? '').toString();
                      final icon = _typeIcon(type);

                      markers.add(
                        Marker(
                          point: point,
                          width: 46,
                          height: 46,
                          child: GestureDetector(
                            onTap: () {
                              setState(() => _selectedReport = d);
                            },
                            child: Container(
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999),
                                boxShadow: const [
                                  BoxShadow(
                                    blurRadius: 10,
                                    offset: Offset(0, 4),
                                    color: Colors.black12,
                                  )
                                ],
                              ),
                              padding: const EdgeInsets.all(8),
                              child: Icon(icon),
                            ),
                          ),
                        ),
                      );
                    }

                    return MarkerLayer(markers: markers);
                  },
                ),
            ],
          ),

          // Bottom info card for selected report
          if (!widget.pickMode && _selectedReport != null)
            Positioned(
              left: 14,
              right: 14,
              bottom: 14,
              child: _ReportPinCard(
                doc: _selectedReport!,
                timeAgo: _timeAgoFromTimestamp(
                  _selectedReport!.data()?['createdAt'],
                ),
                onClose: () => setState(() => _selectedReport = null),
                onViewDetails: () {
                  final ref = _selectedReport!.reference;
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDetailsScreen(reportRef: ref),
                    ),
                  );
                },
              ),
            ),

          // Pick mode: selected location text
          if (widget.pickMode)
            Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                color: Colors.white,
                child: Text(
                  _selected == null
                      ? 'Selected: none'
                      : 'Selected: ${_selected!.latitude.toStringAsFixed(5)}, ${_selected!.longitude.toStringAsFixed(5)}',
                  style: const TextStyle(fontSize: 16),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _ReportPinCard extends StatelessWidget {
  final DocumentSnapshot<Map<String, dynamic>> doc;
  final String timeAgo;
  final VoidCallback onClose;
  final VoidCallback onViewDetails;

  const _ReportPinCard({
    required this.doc,
    required this.timeAgo,
    required this.onClose,
    required this.onViewDetails,
  });

  @override
  Widget build(BuildContext context) {
    final data = doc.data() ?? {};
    final title = (data['title'] ?? '-').toString();
    final type = (data['type'] ?? '-').toString();

    return Material(
      elevation: 10,
      borderRadius: BorderRadius.circular(16),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          color: Colors.white,
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    type,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 14,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                      fontSize: 16,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(timeAgo),
                  const SizedBox(height: 10),
                  ElevatedButton(
                    onPressed: onViewDetails,
                    child: const Text('View Details'),
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: onClose,
              icon: const Icon(Icons.close),
            ),
          ],
        ),
      ),
    );
  }
}