import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'report_details_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/report_ui.dart';
import '../ui/app_colors.dart';

class FollowedReportsScreen extends StatefulWidget {
  const FollowedReportsScreen({super.key});

  @override
  State<FollowedReportsScreen> createState() => _FollowedReportsScreenState();
}

class _FollowedReportsScreenState extends State<FollowedReportsScreen> {
  final _db = FirebaseFirestore.instance;
  int _refreshTick = 0;

  Future<void> _refresh() async {
    setState(() => _refreshTick++);
    await Future.delayed(const Duration(milliseconds: 350));
  }

  Future<List<DocumentSnapshot<Map<String, dynamic>>>> _fetchReports(List<String> ids) async {
    if (ids.isEmpty) return [];

    final batches = <List<String>>[];
    for (var i = 0; i < ids.length; i += 10) {
      batches.add(ids.sublist(i, (i + 10 > ids.length) ? ids.length : i + 10));
    }

    final results = <DocumentSnapshot<Map<String, dynamic>>>[];
    for (final b in batches) {
      final snap =
          await _db.collection('reports').where(FieldPath.documentId, whereIn: b).get();
      results.addAll(snap.docs);
    }

    results.sort((a, b) => ids.indexOf(a.id).compareTo(ids.indexOf(b.id)));
    return results;
  }

  Future<void> _unfollow(String reportId) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      await _db.collection('users').doc(user.uid).collection('followingReports').doc(reportId).delete();
      if (!mounted) return;
      AppSnack.success(context, 'Unfollowed.');
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const NeonScaffold(body: AppEmptyState(
        icon: Icons.lock_outline_rounded,
        title: 'Not logged in',
        subtitle: 'Please login to see followed reports.',
      ));
    }

    final followingStream =
        _db.collection('users').doc(user.uid).collection('followingReports').snapshots();

    return NeonScaffold(
      appBar: AppBar(title: const Text('Followed Reports')),
      body: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
        key: ValueKey(_refreshTick),
        stream: followingStream,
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

          final ids = snap.data!.docs
              .map((d) => (d.data()['reportId'] ?? '').toString())
              .where((id) => id.isNotEmpty)
              .toList();

          if (ids.isEmpty) {
            return const AppEmptyState(
              icon: Icons.bookmark_border_rounded,
              title: 'No followed reports',
              subtitle: 'Open any report and tap Follow to see it here.',
            );
          }

          return FutureBuilder<List<DocumentSnapshot<Map<String, dynamic>>>>(
            future: _fetchReports(ids),
            builder: (context, rSnap) {
              if (rSnap.hasError) {
                return AppEmptyState(
                  icon: Icons.warning_amber_rounded,
                  title: 'Failed to load reports',
                  subtitle: '${rSnap.error}',
                  action: OutlinedButton(onPressed: _refresh, child: const Text('Try again')),
                );
              }
              if (!rSnap.hasData) return const Center(child: CircularProgressIndicator());

              final reports = rSnap.data!;
              if (reports.isEmpty) {
                return const AppEmptyState(
                  icon: Icons.remove_circle_outline_rounded,
                  title: 'Nothing here',
                  subtitle: 'Some followed reports might have been deleted.',
                );
              }

              return RefreshIndicator(
                onRefresh: _refresh,
                child: ListView.separated(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                  itemCount: reports.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (context, i) {
                    final doc = reports[i];
                    final d = doc.data() ?? {};

                    final title = (d['title'] ?? '-').toString();
                    final type = (d['type'] ?? '-').toString();
                    final status = (d['status'] ?? '-').toString();

                    final typeC = ReportUi.typeColor(type);
                    final statusC = ReportUi.statusColor(status);

                    return Dismissible(
                      key: ValueKey('followed_${doc.id}'),
                      direction: DismissDirection.endToStart,
                      background: Container(
                        alignment: Alignment.centerRight,
                        padding: const EdgeInsets.only(right: 18),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          color: Colors.redAccent.withOpacity(0.18),
                        ),
                        child: const Icon(Icons.bookmark_remove_rounded),
                      ),
                      confirmDismiss: (_) async {
                        final ok = await showDialog<bool>(
                          context: context,
                          builder: (_) => AlertDialog(
                            title: const Text('Unfollow report?'),
                            content: const Text('This report will be removed from your followed list.'),
                            actions: [
                              TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                              ElevatedButton(onPressed: () => Navigator.pop(context, true), child: const Text('Unfollow')),
                            ],
                          ),
                        );
                        return ok == true;
                      },
                      onDismissed: (_) => _unfollow(doc.id),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(22),
                        onTap: () {
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => ReportDetailsScreen(reportRef: _db.collection('reports').doc(doc.id)),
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
                                  color: typeC.withOpacity(0.16),
                                ),
                                child: Icon(ReportUi.typeIcon(type), color: typeC),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      title,
                                      style: const TextStyle(fontWeight: FontWeight.w900),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      '$type • ${ReportUi.statusLabel(status)}',
                                      style: const TextStyle(color: AppColors.muted),
                                    ),
                                  ],
                                ),
                              ),
                              GlowPill(text: ReportUi.statusLabel(status), color: statusC),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              );
            },
          );
        },
      ),
    );
  }
}
