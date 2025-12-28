import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'map_picker_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/app_colors.dart';
import '../ui/report_ui.dart';

class CreateReportScreen extends StatefulWidget {
  const CreateReportScreen({super.key});

  @override
  State<CreateReportScreen> createState() => _CreateReportScreenState();
}

class _CreateReportScreenState extends State<CreateReportScreen> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();

  bool _loading = false;
  String _type = 'Health';

  double? _lat;
  double? _lng;

  final List<String> _types = const [
    'Health',
    'Security',
    'Environment',
    'Lost & Found',
    'Technical',
  ];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickLocation() async {
    final res = await Navigator.push<LatLngArgs?>(
      context,
      MaterialPageRoute(
        builder: (_) => MapPickerScreen(
          initial: LatLngArgs(lat: _lat, lng: _lng),
        ),
      ),
    );

    if (!mounted) return;
    if (res == null) return;

    setState(() {
      _lat = res.lat;
      _lng = res.lng;
    });
  }

  void _clearLocation() {
    setState(() {
      _lat = null;
      _lng = null;
    });
    AppSnack.info(context, 'Location cleared.');
  }

  Future<void> _submit() async {
    if (_loading) return;

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      AppSnack.error(context, 'You must be logged in.');
      return;
    }

    final title = _titleCtrl.text.trim();
    final desc = _descCtrl.text.trim();

    if (title.isEmpty || desc.isEmpty) {
      AppSnack.error(context, 'Title and description are required.');
      return;
    }
    if (title.length < 3) {
      AppSnack.error(context, 'Title must be at least 3 characters.');
      return;
    }
    if (desc.length < 8) {
      AppSnack.error(context, 'Description must be at least 8 characters.');
      return;
    }

    setState(() => _loading = true);

    try {
      final userSnap =
          await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userSnap.data() ?? {};
      final department = (userData['department'] ?? '').toString();

      await FirebaseFirestore.instance.collection('reports').add({
        'title': title,
        'description': desc,
        'type': _type,

        // Keep Turkish stored status for compatibility
        'status': ReportUi.statusOpenTr,

        'createdAt': FieldValue.serverTimestamp(),
        'createdByUid': user.uid,
        'createdByDepartment': department,
        'lat': _lat,
        'lng': _lng,
        'imageUrl': '',
      });

      if (!mounted) return;
      AppSnack.success(context, 'Report submitted ✅');
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lat = _lat;
    final lng = _lng;

    return NeonScaffold(
      appBar: AppBar(title: const Text('Create Report')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
        children: [
          NeonCard(
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  value: _type,
                  decoration: const InputDecoration(labelText: 'Type'),
                  items: _types
                      .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                      .toList(),
                  onChanged: (v) => setState(() => _type = v ?? 'Health'),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: _titleCtrl,
                  textInputAction: TextInputAction.next,
                  maxLength: 60,
                  decoration: const InputDecoration(
                    labelText: 'Title',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 12),

                TextField(
                  controller: _descCtrl,
                  minLines: 3,
                  maxLines: 6,
                  maxLength: 400,
                  decoration: const InputDecoration(
                    labelText: 'Description',
                    counterText: '',
                  ),
                ),
                const SizedBox(height: 16),

                Row(
                  children: [
                    Expanded(
                      child: Text(
                        (lat != null && lng != null)
                            ? 'Location: ${lat.toStringAsFixed(6)}, ${lng.toStringAsFixed(6)}'
                            : 'No location selected',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                    ),
                    const SizedBox(width: 10),
                    OutlinedButton(
                      onPressed: _pickLocation,
                      child: const Text('Pick'),
                    ),
                    const SizedBox(width: 8),
                    IconButton(
                      tooltip: 'Clear location',
                      onPressed: (lat == null && lng == null) ? null : _clearLocation,
                      icon: const Icon(Icons.close_rounded),
                    ),
                  ],
                ),
                const SizedBox(height: 18),

                PrimaryButton(
                  label: 'Submit',
                  loading: _loading,
                  onPressed: _submit,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
