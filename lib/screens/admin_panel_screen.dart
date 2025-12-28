import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';

import 'report_details_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/report_ui.dart';
import '../ui/app_colors.dart';

class AdminPanelScreen extends StatefulWidget {
  const AdminPanelScreen({super.key});

  @override
  State<AdminPanelScreen> createState() => _AdminPanelScreenState();
}

class _AdminPanelScreenState extends State<AdminPanelScreen> {
  final _db = FirebaseFirestore.instance;

  Stream<QuerySnapshot<Map<String, dynamic>>> _reportsStream() {
    return _db.collection('reports').orderBy('createdAt', descending: true).snapshots();
  }

  Future<void> _publishEmergencyAlert() async {
    final titleCtrl = TextEditingController();
    final bodyCtrl = TextEditingController();

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Publish Emergency Alert'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: titleCtrl,
              decoration: const InputDecoration(labelText: 'Title'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: bodyCtrl,
              maxLines: 5,
              decoration: const InputDecoration(labelText: 'Body'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Publish'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final title = titleCtrl.text.trim();
    final body = bodyCtrl.text.trim();

    if (title.isEmpty || body.isEmpty) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Title and body are required.')),
      );
      return;
    }

    try {
      await _db.collection('emergency_alerts').add({
        'title': title,
        'body': body,
        'createdAt': FieldValue.serverTimestamp(),
      });

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Emergency alert published ✅')),
      );
    } on FirebaseException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Firestore error: ${e.code}')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Error: $e')),
      );
    }
  }

  String _s(dynamic v, {String fallback = ''}) {
    final t = (v ?? '').toString().trim();
    return t.isEmpty ? fallback : t;
  }

  String _loc(dynamic lat, dynamic lng) {
    if (lat is num && lng is num) {
      return '${lat.toStringAsFixed(5)}, ${lng.toStringAsFixed(5)}';
    }
    return '-';
  }

  Future<void> _notifyStatusChange({
    required String reportId,
    required String reportTitle,
    required String reportType,
    required String newStatus,
    required String? createdByUid,
  }) async {
    final followersSnap = await _db
        .collectionGroup('followingReports')
        .where('reportId', isEqualTo: reportId)
        .get();

    final uids = <String>{};

    for (final d in followersSnap.docs) {
      final uid = d.reference.parent.parent?.id;
      if (uid != null && uid.trim().isNotEmpty) {
        uids.add(uid.trim());
      }
    }

    if (createdByUid != null && createdByUid.trim().isNotEmpty) {
      uids.add(createdByUid.trim());
    }

    if (uids.isEmpty) return;

    final batch = _db.batch();

    for (final uid in uids) {
      final notifRef = _db.collection('users').doc(uid).collection('notifications').doc();

      batch.set(notifRef, {
        'kind': 'status',
        'reportId': reportId,
        'reportTitle': reportTitle,
        'reportType': reportType,
        'title': 'Status updated',
        'body': 'Report "$reportTitle" is now: ${ReportUi.statusLabel(newStatus)}',
        'createdAt': FieldValue.serverTimestamp(),
        'read': false,
      });
    }

    await batch.commit();
  }

  Future<void> _updateStatus(
    DocumentReference<Map<String, dynamic>> reportRef,
    Map<String, dynamic> reportData,
    String newStatus,
  ) async {
    await reportRef.update({'status': newStatus});

    final reportId = reportRef.id;
    final reportTitle = _s(reportData['title'], fallback: '-');
    final reportType = _s(reportData['type'], fallback: '-');

    final createdByUid = _s(reportData['createdByUid']);
    final createdByUidAlt = _s(reportData['createdBy']);
    final ownerUid = createdByUid.isNotEmpty ? createdByUid : createdByUidAlt;

    try {
      await _notifyStatusChange(
        reportId: reportId,
        reportTitle: reportTitle,
        reportType: reportType,
        newStatus: newStatus,
        createdByUid: ownerUid.isEmpty ? null : ownerUid,
      );

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Status updated ✅ and notifications sent ✅')),
      );
    } on FirebaseException catch (e) {
      String msg = 'Status updated ✅ but notifications failed: ${e.code}';

      if (e.code == 'failed-precondition') {
        msg =
            'Status updated ✅ but notify failed: failed-precondition\n'
            'Create a Single Field index for collectionGroup: followingReports on field: reportId (and wait until READY).';
      } else if (e.code == 'permission-denied') {
        msg =
            'Status updated ✅ but notify failed: permission-denied\n'
            'Check Firestore Rules for collectionGroup followingReports + admin claim.';
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Status updated ✅ but notify failed: $e')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    const statuses = [
      ReportUi.statusOpenTr,
      ReportUi.statusReviewTr,
      ReportUi.statusResolvedTr,
    ];

    return NeonScaffold(
      appBar: AppBar(
        title: const Text('Admin Panel'),
        actions: [
          IconButton(
            tooltip: 'Emergency Alert',
            icon: const Icon(Icons.warning_amber_rounded),
            onPressed: _publishEmergencyAlert,
          ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        stream: _reportsStream(),
        builder: (context, snap) {
          if (snap.hasError) {
            return Center(child: Text('Error: ${snap.error}'));
          }
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return const Center(child: Text('No reports.'));
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            itemCount: docs.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, i) {
              final doc = docs[i];
              final data = doc.data();

              final title = _s(data['title'], fallback: '-');
              final desc = _s(data['description'], fallback: '-');
              final type = _s(data['type'], fallback: '-');
              final statusRaw = _s(data['status'], fallback: ReportUi.statusOpenTr);
              final status = statuses.contains(statusRaw) ? statusRaw : ReportUi.statusOpenTr;

              final name = _s(data['createdByName'], fallback: '-');
              final email = _s(data['createdByEmail'], fallback: '-');
              final dept = _s(data['createdByDepartment'], fallback: '-');

              final loc = _loc(data['lat'], data['lng']);

              final typeC = ReportUi.typeColor(type);
              final statusC = ReportUi.statusColor(status);

              return InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ReportDetailsScreen(reportRef: doc.reference),
                    ),
                  );
                },
                child: NeonCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: typeC.withOpacity(0.16),
                            ),
                            child: Icon(ReportUi.typeIcon(type), color: typeC),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              title,
                              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 16),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 10),
                          GlowPill(text: ReportUi.statusLabel(status), color: statusC),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(
                        '$type • ${ReportUi.statusLabel(status)}',
                        style: const TextStyle(color: AppColors.muted),
                      ),
                      const SizedBox(height: 6),
                      Text(desc, style: const TextStyle(color: AppColors.text)),
                      const SizedBox(height: 10),
                      Text(
                        'User: $name ($email) • Dept: $dept\nLocation: $loc',
                        style: const TextStyle(color: AppColors.muted, height: 1.35),
                      ),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                        value: status,
                        decoration: const InputDecoration(labelText: 'Update status'),
                        items: statuses
                            .map((s) => DropdownMenuItem(value: s, child: Text(ReportUi.statusLabel(s))))
                            .toList(),
                        onChanged: (v) async {
                          if (v == null) return;
                          try {
                            await _updateStatus(doc.reference, data, v);
                          } on FirebaseException catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed: ${e.code}')),
                            );
                          } catch (e) {
                            if (!context.mounted) return;
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(content: Text('Failed: $e')),
                            );
                          }
                        },
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}
