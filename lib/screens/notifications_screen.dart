import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'report_details_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/app_colors.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  final _db = FirebaseFirestore.instance;
  User? get _user => FirebaseAuth.instance.currentUser;

  bool _unreadOnly = false;
  int _refreshTick = 0;

  Stream<QuerySnapshot<Map<String, dynamic>>> _stream() {
    final uid = _user?.uid;
    if (uid == null) {
      return const Stream<QuerySnapshot<Map<String, dynamic>>>.empty();
    }

    var q = _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .orderBy('createdAt', descending: true);

    if (_unreadOnly) {
      q = q.where('read', isEqualTo: false);
    }

    return q.snapshots();
  }

  Future<void> _refresh() async {
    setState(() => _refreshTick++);
    await Future.delayed(const Duration(milliseconds: 350));
  }

  Future<void> _markAllAsRead() async {
    final uid = _user?.uid;
    if (uid == null) return;

    final snap = await _db
        .collection('users')
        .doc(uid)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .get();

    if (snap.docs.isEmpty) {
      if (!mounted) return;
      AppSnack.info(context, 'No unread notifications.');
      return;
    }

    final batch = _db.batch();
    for (final d in snap.docs) {
      batch.update(d.reference, {'read': true});
    }
    await batch.commit();

    if (!mounted) return;
    AppSnack.success(context, 'Marked all as read.');
  }

  Future<void> _deleteNotif(DocumentReference ref) async {
    try {
      await ref.delete();
    } catch (_) {}
  }

  Color _kindColor(String kind) {
    switch (kind) {
      case 'emergency':
        return AppColors.neonPink;
      case 'announcement':
        return AppColors.neonPurple;
      case 'status':
        return AppColors.neonBlue;
      default:
        return AppColors.muted;
    }
  }

  IconData _kindIcon(String kind) {
    switch (kind) {
      case 'emergency':
        return Icons.warning_amber_rounded;
      case 'announcement':
        return Icons.campaign_rounded;
      case 'status':
        return Icons.sync_alt_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  String _s(dynamic v, {String fallback = ''}) {
    final t = (v ?? '').toString().trim();
    return t.isEmpty ? fallback : t;
  }

  String _format(dynamic v) {
    if (v is! Timestamp) return '';
    final dt = v.toDate();
    final y = dt.year.toString().padLeft(4, '0');
    final m = dt.month.toString().padLeft(2, '0');
    final d = dt.day.toString().padLeft(2, '0');
    final hh = dt.hour.toString().padLeft(2, '0');
    final mm = dt.minute.toString().padLeft(2, '0');
    return '$y-$m-$d $hh:$mm';
  }

  @override
  Widget build(BuildContext context) {
    final uid = _user?.uid;

    return NeonScaffold(
      appBar: AppBar(
        title: const Text('Notifications'),
        actions: [
          IconButton(
            tooltip: _unreadOnly ? 'Show all' : 'Show unread only',
            icon: Icon(_unreadOnly ? Icons.filter_alt_rounded : Icons.filter_alt_outlined),
            onPressed: () => setState(() => _unreadOnly = !_unreadOnly),
          ),
          if (uid != null)
            IconButton(
              tooltip: 'Mark all as read',
              icon: const Icon(Icons.done_all_rounded),
              onPressed: _markAllAsRead,
            ),
        ],
      ),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        key: ValueKey('${_unreadOnly}_$_refreshTick'),
        stream: _stream(),
        builder: (context, snap) {
          if (snap.hasError) {
            return AppEmptyState(
              icon: Icons.warning_amber_rounded,
              title: 'Something went wrong',
              subtitle: '${snap.error}',
              action: OutlinedButton(onPressed: _refresh, child: const Text('Try again')),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final docs = snap.data!.docs;
          if (docs.isEmpty) {
            return AppEmptyState(
              icon: Icons.notifications_none_rounded,
              title: _unreadOnly ? 'No unread notifications' : 'No notifications',
              subtitle: 'You will see updates here when something changes.',
              action: OutlinedButton(onPressed: _refresh, child: const Text('Refresh')),
            );
          }

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView.separated(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
              itemCount: docs.length,
              separatorBuilder: (_, __) => const SizedBox(height: 12),
              itemBuilder: (context, i) {
                final doc = docs[i];
                final data = doc.data();

                final kind = _s(data['kind'], fallback: 'status');
                final title = _s(data['title'], fallback: 'Notification');
                final body = _s(data['body']);
                final time = _format(data['createdAt']);
                final read = data['read'] == true;

                final color = _kindColor(kind);
                final icon = _kindIcon(kind);

                return Dismissible(
                  key: ValueKey('notif_${doc.id}'),
                  direction: DismissDirection.endToStart,
                  background: Container(
                    alignment: Alignment.centerRight,
                    padding: const EdgeInsets.only(right: 18),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(22),
                      color: Colors.redAccent.withOpacity(0.18),
                    ),
                    child: const Icon(Icons.delete_rounded),
                  ),
                  confirmDismiss: (_) async {
                    final ok = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Delete notification?'),
                        content: const Text('This cannot be undone.'),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Delete')),
                        ],
                      ),
                    );
                    return ok == true;
                  },
                  onDismissed: (_) => _deleteNotif(doc.reference),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(22),
                    onTap: () async {
                      if (!read) {
                        try {
                          await doc.reference.update({'read': true});
                        } catch (_) {}
                      }

                      final reportId = _s(data['reportId']);
                      if (reportId.isEmpty) return;

                      final ref = _db.collection('reports').doc(reportId);
                      if (!mounted) return;

                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => ReportDetailsScreen(reportRef: ref),
                        ),
                      );
                    },
                    child: NeonCard(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: color.withOpacity(0.16),
                              boxShadow: [
                                BoxShadow(blurRadius: 18, color: color.withOpacity(0.16)),
                              ],
                            ),
                            child: Icon(icon, color: color),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  title,
                                  style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                ),
                                if (body.isNotEmpty) ...[
                                  const SizedBox(height: 6),
                                  Text(body, style: const TextStyle(color: AppColors.text)),
                                ],
                                if (time.isNotEmpty) ...[
                                  const SizedBox(height: 10),
                                  Text(time, style: const TextStyle(color: AppColors.muted, fontSize: 12)),
                                ],
                              ],
                            ),
                          ),
                          if (!read)
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: AppColors.neonPink.withOpacity(0.9),
                                shape: BoxShape.circle,
                                boxShadow: [
                                  BoxShadow(blurRadius: 16, color: AppColors.neonPink.withOpacity(0.35)),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}
