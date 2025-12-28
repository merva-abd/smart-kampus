import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../ui/neon_widgets.dart';
import '../ui/report_ui.dart';
import '../ui/app_colors.dart';

class ReportDetailsScreen extends StatefulWidget {
  final DocumentReference<Map<String, dynamic>> reportRef;

  const ReportDetailsScreen({super.key, required this.reportRef});

  @override
  State<ReportDetailsScreen> createState() => _ReportDetailsScreenState();
}

class _ReportDetailsScreenState extends State<ReportDetailsScreen> {
  bool _descExpanded = false;

  Future<bool> _isAdmin() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final token = await user.getIdTokenResult(true);
    final claims = token.claims ?? {};
    final ok = claims['admin'] == true;

    debugPrint('ADMIN_CHECK uid=${user.uid} email=${user.email} claims=$claims');
    return ok;
  }

  String _formatDate(DateTime dt) {
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  Future<void> _copyToClipboard(String text, {String okMsg = 'Copied.'}) async {
    await Clipboard.setData(ClipboardData(text: text));
    if (!mounted) return;
    AppSnack.success(context, okMsg);
  }

  Future<void> _notifyStatusChange({
    required String reportId,
    required String reportTitle,
    required String reportType,
    required String newStatus,
    required String? createdByUid,
  }) async {
    final followersSnap = await FirebaseFirestore.instance
        .collectionGroup('followingReports')
        .where('reportId', isEqualTo: reportId)
        .get();

    final uids = <String>{};

    for (final d in followersSnap.docs) {
      final uid = d.reference.parent.parent?.id;
      if (uid != null && uid.isNotEmpty) uids.add(uid);
    }

    if (createdByUid != null && createdByUid.trim().isNotEmpty) {
      uids.add(createdByUid.trim());
    }

    if (uids.isEmpty) return;

    final batch = FirebaseFirestore.instance.batch();
    for (final uid in uids) {
      final notifRef = FirebaseFirestore.instance
          .collection('users')
          .doc(uid)
          .collection('notifications')
          .doc();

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

  Future<void> _updateStatus(String newStatus) async {
    final admin = await _isAdmin();
    if (!admin) {
      if (!mounted) return;
      AppSnack.error(context, 'Not allowed. Admin only.');
      return;
    }

    try {
      final snap = await widget.reportRef.get();
      final data = snap.data() ?? {};

      await widget.reportRef.update({
        'status': newStatus,
        'updatedAt': FieldValue.serverTimestamp(),
        'updatedByUid': FirebaseAuth.instance.currentUser?.uid ?? '',
      });

      final reportTitle = (data['title'] ?? '').toString();
      final reportType = (data['type'] ?? '').toString();
      final createdByUid = (data['createdByUid'] ?? '').toString();

      await _notifyStatusChange(
        reportId: widget.reportRef.id,
        reportTitle: reportTitle.isEmpty ? '-' : reportTitle,
        reportType: reportType.isEmpty ? '-' : reportType,
        newStatus: newStatus,
        createdByUid: createdByUid.isEmpty ? null : createdByUid,
      );

      if (!mounted) return;
      AppSnack.success(context, 'Status updated.');
    } on FirebaseException catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Firestore error: ${e.code}');
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Error: $e');
    }
  }

  Future<void> _editDescription(String current) async {
    final admin = await _isAdmin();
    if (!admin) {
      if (!mounted) return;
      AppSnack.error(context, 'Not allowed. Admin only.');
      return;
    }

    final ctrl = TextEditingController(text: current);

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit description'),
        content: TextField(
          controller: ctrl,
          maxLines: 6,
          decoration: const InputDecoration(hintText: 'Enter new description'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );

    if (ok != true) return;

    try {
      await widget.reportRef.update({'description': ctrl.text.trim()});
      if (!mounted) return;
      AppSnack.success(context, 'Description updated.');
    } on FirebaseException catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Firestore error: ${e.code}');
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Error: $e');
    }
  }

  Future<void> _deleteReport() async {
    final admin = await _isAdmin();
    if (!admin) {
      if (!mounted) return;
      AppSnack.error(context, 'Not allowed. Admin only.');
      return;
    }

    final confirm = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete report?'),
        content: const Text('This action cannot be undone.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await widget.reportRef.delete();
      if (!mounted) return;
      AppSnack.success(context, 'Report deleted.');
      Navigator.pop(context);
    } on FirebaseException catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Firestore error: ${e.code}');
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Error: $e');
    }
  }

  DocumentReference<Map<String, dynamic>>? _followDocRef() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;

    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('followingReports')
        .doc(widget.reportRef.id);
  }

  Widget _followButton() {
    final ref = _followDocRef();
    if (ref == null) return const SizedBox.shrink();

    return StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
      stream: ref.snapshots(),
      builder: (context, snap) {
        final isFollowed = snap.data?.exists ?? false;

        return SizedBox(
          width: double.infinity,
          height: 52,
          child: OutlinedButton.icon(
            icon: Icon(isFollowed ? Icons.bookmark_remove_rounded : Icons.bookmark_add_rounded),
            label: Text(isFollowed ? 'Unfollow' : 'Follow'),
            onPressed: () async {
              try {
                if (isFollowed) {
                  await ref.delete();
                  if (!mounted) return;
                  AppSnack.info(context, 'Unfollowed.');
                } else {
                  await ref.set({
                    'reportId': widget.reportRef.id,
                    'followedAt': FieldValue.serverTimestamp(),
                  });
                  if (!mounted) return;
                  AppSnack.success(context, 'Followed.');
                }
              } catch (e) {
                if (!mounted) return;
                AppSnack.error(context, 'Failed: $e');
              }
            },
          ),
        );
      },
    );
  }

  Widget _reportImage(String? imageUrl) {
    final url = (imageUrl ?? '').trim();
    if (url.isEmpty) return const SizedBox.shrink();

    return ClipRRect(
      borderRadius: BorderRadius.circular(18),
      child: AspectRatio(
        aspectRatio: 16 / 9,
        child: Image.network(
          url,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => Container(
            alignment: Alignment.center,
            color: AppColors.surface2.withOpacity(0.6),
            child: const Text('Image not available'),
          ),
          loadingBuilder: (context, child, loadingProgress) {
            if (loadingProgress == null) return child;
            return const Center(child: CircularProgressIndicator());
          },
        ),
      ),
    );
  }

  String _safeText(dynamic v, {String fallback = '-'}) {
    final t = (v ?? '').toString().trim();
    return t.isEmpty ? fallback : t;
  }

  @override
  Widget build(BuildContext context) {
    const statuses = [
      ReportUi.statusOpenTr,
      ReportUi.statusReviewTr,
      ReportUi.statusResolvedTr,
    ];

    return NeonScaffold(
      appBar: AppBar(title: const Text('Report Details')),
      body: StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        stream: widget.reportRef.snapshots(),
        builder: (context, snap) {
          if (snap.hasError) {
            return AppEmptyState(
              icon: Icons.warning_amber_rounded,
              title: 'Something went wrong',
              subtitle: '${snap.error}',
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final doc = snap.data!;
          final data = doc.data();
          if (data == null) {
            return const AppEmptyState(
              icon: Icons.search_off_rounded,
              title: 'Report not found',
              subtitle: 'It may have been deleted.',
            );
          }

          final title = _safeText(data['title'], fallback: 'Untitled report');
          final type = _safeText(data['type']);
          final status = _safeText(data['status']);
          final description = _safeText(data['description']);
          final imageUrl = _safeText(data['imageUrl'], fallback: '');

          final createdByUid = _safeText(data['createdByUid'], fallback: '');

          final ts = data['createdAt'];
          DateTime? createdAt;
          if (ts is Timestamp) createdAt = ts.toDate();

          final lat = data['lat'];
          final lng = data['lng'];
          final hasLoc = (lat is num) && (lng is num);

          final typeColor = ReportUi.typeColor(type);
          final statusColor = ReportUi.statusColor(status);

          final detailsText = [
            'Title: $title',
            'Type: $type',
            'Status: ${ReportUi.statusLabel(status)}',
            if (createdAt != null) 'Created: ${_formatDate(createdAt)}',
            if (hasLoc) 'Location: ${lat.toDouble()}, ${lng.toDouble()}',
            if (createdByUid.isNotEmpty) 'Owner UID: $createdByUid',
            '---',
            'Description:',
            description,
          ].join('\n');

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            children: [
              NeonCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w900),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 10,
                      runSpacing: 10,
                      children: [
                        GlowPill(text: type, color: typeColor, solid: true),
                        GlowPill(text: ReportUi.statusLabel(status), color: statusColor, solid: true),
                        if (createdAt != null)
                          GlowPill(text: _formatDate(createdAt), color: AppColors.neonPurple),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => _copyToClipboard(detailsText, okMsg: 'Report copied ✅'),
                            icon: const Icon(Icons.copy_rounded),
                            label: const Text('Copy details'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        if (hasLoc)
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: () => _copyToClipboard(
                                '${(lat as num).toDouble()}, ${(lng as num).toDouble()}',
                                okMsg: 'Location copied ✅',
                              ),
                              icon: const Icon(Icons.location_on_outlined),
                              label: const Text('Copy location'),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              NeonCard(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SectionTitle('Description'),
                    const SizedBox(height: 10),
                    AnimatedCrossFade(
                      firstChild: Text(
                        description,
                        maxLines: 4,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.text, height: 1.35),
                      ),
                      secondChild: Text(
                        description,
                        style: const TextStyle(color: AppColors.text, height: 1.35),
                      ),
                      crossFadeState: _descExpanded
                          ? CrossFadeState.showSecond
                          : CrossFadeState.showFirst,
                      duration: const Duration(milliseconds: 220),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton.icon(
                        onPressed: () => setState(() => _descExpanded = !_descExpanded),
                        icon: Icon(_descExpanded ? Icons.expand_less_rounded : Icons.expand_more_rounded),
                        label: Text(_descExpanded ? 'Show less' : 'Read more'),
                      ),
                    ),
                    if (imageUrl.isNotEmpty) ...[
                      const SizedBox(height: 10),
                      _reportImage(imageUrl),
                    ],
                    const SizedBox(height: 14),
                    _followButton(),
                  ],
                ),
              ),

              const SizedBox(height: 12),

              FutureBuilder<bool>(
                future: _isAdmin(),
                builder: (context, adminSnap) {
                  final isAdmin = adminSnap.data == true;
                  if (!isAdmin) return const SizedBox.shrink();

                  return NeonCard(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const SectionTitle('Admin Controls'),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          value: statuses.contains(status) ? status : statuses.first,
                          decoration: const InputDecoration(labelText: 'Update status'),
                          items: statuses
                              .map((s) => DropdownMenuItem(
                                    value: s,
                                    child: Text(ReportUi.statusLabel(s)),
                                  ))
                              .toList(),
                          onChanged: (v) {
                            if (v == null) return;
                            _updateStatus(v);
                          },
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          onPressed: () => _editDescription(description),
                          icon: const Icon(Icons.edit_rounded),
                          label: const Text('Edit description'),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: _deleteReport,
                          icon: const Icon(Icons.delete_rounded),
                          label: const Text('Delete report'),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ],
          );
        },
      ),
    );
  }
}
