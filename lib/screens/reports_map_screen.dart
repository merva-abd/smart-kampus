import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:latlong2/latlong.dart';

import 'report_details_screen.dart';

class ReportsMapScreen extends StatefulWidget {
  const ReportsMapScreen({super.key});

  @override
  State<ReportsMapScreen> createState() => _ReportsMapScreenState();
}

class _ReportsMapScreenState extends State<ReportsMapScreen> {
  final MapController _controller = MapController();
  static const LatLng _defaultCenter = LatLng(41.015137, 28.979530);

  Stream<QuerySnapshot<Map<String, dynamic>>> _reportsStream() {
    return FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Color _typeColor(String type) {
    switch (type) {
      case 'Health':
        return Colors.red;
      case 'Security':
        return Colors.blue;
      case 'Environment':
        return Colors.green;
      case 'Lost & Found':
        return Colors.orange;
      case 'Technical':
        return Colors.grey;
      default:
        return Colors.purple;
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case 'Health':
        return Icons.health_and_safety;
      case 'Security':
        return Icons.shield;
      case 'Environment':
        return Icons.eco;
      case 'Lost & Found':
        return Icons.backpack;
      case 'Technical':
        return Icons.build;
      default:
        return Icons.report;
    }
  }

  Future<void> _goToMyLocation() async {
    try {
      var perm = await Geolocator.checkPermission();
      if (perm == LocationPermission.denied) {
        perm = await Geolocator.requestPermission();
      }
      if (perm == LocationPermission.denied || perm == LocationPermission.deniedForever) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Location permission denied.')),
        );
        return;
      }

      final pos = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      _controller.move(LatLng(pos.latitude, pos.longitude), 16);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to get location: $e')),
      );
    }
  }

  void _openReportCard({
    required String title,
    required String type,
    required String timeLabel,
    required DocumentReference<Map<String, dynamic>> ref,
  }) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (_) {
        return Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    backgroundColor: _typeColor(type),
                    child: Icon(_typeIcon(type), color: Colors.white),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      title.isEmpty ? '-' : title,
                      style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 10,
                runSpacing: 8,
                children: [
                  _ChipText(type.isEmpty ? '-' : type),
                  _ChipText(timeLabel),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ReportDetailsScreen(reportRef: ref),
                      ),
                    );
                  },
                  child: const Text('View Details'),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Reports Map')),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToMyLocation,
        child: const Icon(Icons.my_location),
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reportsStream(),
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final docs = snap.data!.docs;

          final markers = <Marker>[];
          LatLng? firstPoint;

          for (final doc in docs) {
            final data = doc.data();
            final lat = data['lat'];
            final lng = data['lng'];
            if (lat is! num || lng is! num) continue;

            final point = LatLng(lat.toDouble(), lng.toDouble());
            firstPoint ??= point;

            final title = (data['title'] ?? '').toString();
            final type = (data['type'] ?? '').toString();

            DateTime? created;
            final createdAt = data['createdAt'];
            if (createdAt is Timestamp) created = createdAt.toDate();
            final timeLabel = created == null ? '-' : _timeAgo(created);

            markers.add(
              Marker(
                point: point,
                width: 52,
                height: 52,
                child: GestureDetector(
                  onTap: () {
                    _openReportCard(
                      title: title,
                      type: type,
                      timeLabel: timeLabel,
                      ref: doc.reference,
                    );
                  },
                  child: Container(
                    decoration: BoxDecoration(
                      color: _typeColor(type),
                      shape: BoxShape.circle,
                      boxShadow: const [
                        BoxShadow(blurRadius: 8, spreadRadius: 1, offset: Offset(0, 3)),
                      ],
                    ),
                    child: Icon(_typeIcon(type), color: Colors.white, size: 28),
                  ),
                ),
              ),
            );
          }

          final center = firstPoint ?? _defaultCenter;

          return FlutterMap(
            mapController: _controller,
            options: MapOptions(initialCenter: center, initialZoom: 13),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.smartcampus.smart_campus_app',
              ),
              MarkerLayer(markers: markers),
            ],
          );
        },
      ),
    );
  }
}

class _ChipText extends StatelessWidget {
  final String text;
  const _ChipText(this.text);

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black12.withOpacity(0.06),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(text),
    );
  }
}
