import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'admin_panel_screen.dart';
import 'create_report_screen.dart';
import 'followed_reports_screen.dart';
import 'profile_settings_screen.dart';
import 'report_details_screen.dart';
import 'reports_map_screen.dart';
import 'login_screen.dart';
import 'notifications_screen.dart';

import '../ui/neon_widgets.dart';
import '../ui/report_ui.dart';
import '../ui/app_colors.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

enum _SortMode { newest, oldest }

class _HomeScreenState extends State<HomeScreen> {
  final _searchCtrl = TextEditingController();
  final _searchFocus = FocusNode();
  final _scrollCtrl = ScrollController();

  String _typeFilter = 'All';
  String _statusFilter = 'All';
  String _search = '';

  bool _openOnly = false;
  bool _followedOnly = false;
  bool _myDeptOnly = false;

  bool _showScrollTop = false;
  _SortMode _sortMode = _SortMode.newest;

  int _refreshTick = 0;

  final List<String> _types = const [
    'All',
    'Health',
    'Security',
    'Environment',
    'Lost & Found',
    'Technical',
  ];

  final List<String> _statusesStored = const [
    'All',
    ReportUi.statusOpenTr,
    ReportUi.statusReviewTr,
    ReportUi.statusResolvedTr,
  ];

  @override
  void initState() {
    super.initState();
    _scrollCtrl.addListener(() {
      final should = _scrollCtrl.offset > 700;
      if (should != _showScrollTop) {
        setState(() => _showScrollTop = should);
      }
    });
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    _searchFocus.dispose();
    _scrollCtrl.dispose();
    super.dispose();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _reportsStream() {
    // always newest from server, oldest handled client-side.
    return FirebaseFirestore.instance
        .collection('reports')
        .orderBy('createdAt', descending: true)
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>>? _followingStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return null;
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('followingReports')
        .snapshots();
  }

  Stream<QuerySnapshot<Map<String, dynamic>>> _unreadNotificationsStream() {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      return const Stream<QuerySnapshot<Map<String, dynamic>>>.empty();
    }
    return FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('notifications')
        .where('read', isEqualTo: false)
        .snapshots();
  }

  Future<Map<String, dynamic>> _userProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};
    final snap =
        await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    return snap.data() ?? {};
  }

  Future<bool> _isAdminClaim() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;

    final token = await user.getIdTokenResult();
    final claims = token.claims ?? {};
    return claims['admin'] == true;
  }

  Future<_HomeInitData> _initData() async {
    final results = await Future.wait([_userProfile(), _isAdminClaim()]);
    return _HomeInitData(
      userData: results[0] as Map<String, dynamic>,
      isAdmin: results[1] as bool,
    );
  }

  Future<void> _logout() async {
    await FirebaseAuth.instance.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (route) => false,
    );
  }

  Future<void> _refresh() async {
    setState(() => _refreshTick++);
    await Future.delayed(const Duration(milliseconds: 400));
  }

  void _clearFilters() {
    setState(() {
      _typeFilter = 'All';
      _statusFilter = 'All';
      _openOnly = false;
      _followedOnly = false;
      _myDeptOnly = false;
      _search = '';
      _searchCtrl.clear();
    });
    FocusScope.of(context).unfocus();
    AppSnack.success(context, 'Filters cleared.');
  }

  String _timeAgo(DateTime dt) {
    final diff = DateTime.now().difference(dt);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }

  Widget _bellWithBadge() {
    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
      stream: _unreadNotificationsStream(),
      builder: (context, snap) {
        final count = snap.data?.docs.length ?? 0;

        return IconButton(
          tooltip: 'Notifications',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const NotificationsScreen()),
            );
          },
          icon: Stack(
            clipBehavior: Clip.none,
            children: [
              const Icon(Icons.notifications_none_rounded),
              if (count > 0)
                Positioned(
                  right: -6,
                  top: -6,
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: AppColors.neonPink.withOpacity(0.9),
                      borderRadius: BorderRadius.circular(999),
                      boxShadow: [
                        BoxShadow(
                          blurRadius: 16,
                          color: AppColors.neonPink.withOpacity(0.35),
                        ),
                      ],
                    ),
                    child: Text(
                      count > 99 ? '99+' : '$count',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  void _openSortMenu() async {
    final res = await showModalBottomSheet<_SortMode>(
      context: context,
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.schedule_rounded),
              title: const Text('Newest first'),
              trailing: _sortMode == _SortMode.newest ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, _SortMode.newest),
            ),
            ListTile(
              leading: const Icon(Icons.history_rounded),
              title: const Text('Oldest first'),
              trailing: _sortMode == _SortMode.oldest ? const Icon(Icons.check_rounded) : null,
              onTap: () => Navigator.pop(context, _SortMode.oldest),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );

    if (res == null) return;
    setState(() => _sortMode = res);
  }

  Widget _buildFab() {
    // Two FABs: create + scroll-to-top (when needed)
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (_showScrollTop) ...[
          FloatingActionButton.small(
            heroTag: 'scrollTopFab',
            onPressed: () {
              _scrollCtrl.animateTo(
                0,
                duration: const Duration(milliseconds: 350),
                curve: Curves.easeOut,
              );
            },
            child: const Icon(Icons.keyboard_arrow_up_rounded),
          ),
          const SizedBox(height: 10),
        ],
        FloatingActionButton(
          heroTag: 'createFab',
          onPressed: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const CreateReportScreen()),
            );
          },
          child: const Icon(Icons.add_rounded),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final followingStream = _followingStream();

    return FutureBuilder<_HomeInitData>(
      future: _initData(),
      builder: (context, userSnap) {
        final userData = userSnap.data?.userData ?? {};
        final isAdmin = userSnap.data?.isAdmin ?? false;
        final myDepartment = (userData['department'] ?? '').toString();

        return NeonScaffold(
          appBar: AppBar(
            title: const Text('Reports Feed'),
            actions: [
              IconButton(
                tooltip: 'Sort',
                icon: const Icon(Icons.sort_rounded),
                onPressed: _openSortMenu,
              ),
              IconButton(
                tooltip: 'Search',
                icon: const Icon(Icons.search_rounded),
                onPressed: () => FocusScope.of(context).requestFocus(_searchFocus),
              ),
              _bellWithBadge(),
              IconButton(
                tooltip: 'Profile',
                icon: const Icon(Icons.person_rounded),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ProfileSettingsScreen(onLogout: _logout),
                    ),
                  );
                },
              ),
              if (isAdmin)
                IconButton(
                  tooltip: 'Admin Panel',
                  icon: const Icon(Icons.admin_panel_settings_rounded),
                  onPressed: () {
                    Navigator.push(
                      context,
                      MaterialPageRoute(builder: (_) => const AdminPanelScreen()),
                    );
                  },
                ),
              IconButton(
                tooltip: 'Map',
                icon: const Icon(Icons.map_outlined),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const ReportsMapScreen()),
                  );
                },
              ),
              IconButton(
                tooltip: 'Followed',
                icon: const Icon(Icons.bookmark_border_rounded),
                onPressed: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FollowedReportsScreen()),
                  );
                },
              ),
            ],
          ),
          floatingActionButton: _buildFab(),
          body: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(14, 10, 14, 12),
                child: NeonCard(
                  padding: const EdgeInsets.all(14),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(
                            child: Text(
                              'Filters',
                              style: TextStyle(fontWeight: FontWeight.w900),
                            ),
                          ),
                          TextButton.icon(
                            onPressed: _clearFilters,
                            icon: const Icon(Icons.restart_alt_rounded, size: 18),
                            label: const Text('Clear'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      TextField(
                        controller: _searchCtrl,
                        focusNode: _searchFocus,
                        decoration: const InputDecoration(
                          prefixIcon: Icon(Icons.search_rounded),
                          labelText: 'Search (title / description)',
                        ),
                        onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _typeFilter,
                              decoration: const InputDecoration(labelText: 'Type'),
                              items: _types
                                  .map((t) => DropdownMenuItem(value: t, child: Text(t)))
                                  .toList(),
                              onChanged: (v) => setState(() => _typeFilter = v ?? 'All'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: _statusFilter,
                              decoration: const InputDecoration(labelText: 'Status'),
                              items: _statusesStored.map((s) {
                                final label = (s == 'All') ? 'All' : ReportUi.statusLabel(s);
                                return DropdownMenuItem(value: s, child: Text(label));
                              }).toList(),
                              onChanged: (v) => setState(() => _statusFilter = v ?? 'All'),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 10,
                        runSpacing: 10,
                        children: [
                          FilterChip(
                            label: const Text('Open only'),
                            selected: _openOnly,
                            onSelected: (v) => setState(() => _openOnly = v),
                          ),
                          FilterChip(
                            label: const Text('Followed only'),
                            selected: _followedOnly,
                            onSelected: (v) => setState(() => _followedOnly = v),
                          ),
                          if (isAdmin && myDepartment.isNotEmpty)
                            FilterChip(
                              label: const Text('My department only'),
                              selected: _myDeptOnly,
                              onSelected: (v) => setState(() => _myDeptOnly = v),
                            ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 6),

              Expanded(
                child: StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                  stream: followingStream,
                  builder: (context, followSnap) {
                    final followedIds = <String>{};
                    if (followSnap.data != null) {
                      for (final d in followSnap.data!.docs) {
                        final id = (d.data()['reportId'] ?? '').toString();
                        if (id.isNotEmpty) followedIds.add(id);
                      }
                    }

                    return StreamBuilder<QuerySnapshot<Map<String, dynamic>>>(
                      key: ValueKey(_refreshTick),
                      stream: _reportsStream(),
                      builder: (context, snap) {
                        if (snap.hasError) {
                          return AppEmptyState(
                            icon: Icons.warning_amber_rounded,
                            title: 'Something went wrong',
                            subtitle: '${snap.error}',
                            action: OutlinedButton(
                              onPressed: _refresh,
                              child: const Text('Try again'),
                            ),
                          );
                        }
                        if (!snap.hasData) {
                          return const Center(child: CircularProgressIndicator());
                        }

                        final docs = snap.data!.docs;

                        var filtered = docs.where((d) {
                          final data = d.data();

                          final title = (data['title'] ?? '').toString().toLowerCase();
                          final desc = (data['description'] ?? '').toString().toLowerCase();
                          final type = (data['type'] ?? '').toString();
                          final status = (data['status'] ?? '').toString();
                          final dept = (data['createdByDepartment'] ?? '').toString();

                          if (_typeFilter != 'All' && type != _typeFilter) return false;
                          if (_statusFilter != 'All' && status != _statusFilter) return false;
                          if (_openOnly && status != ReportUi.statusOpenTr) return false;
                          if (_followedOnly && !followedIds.contains(d.id)) return false;

                          if (isAdmin && _myDeptOnly) {
                            if (myDepartment.isEmpty) return false;
                            if (dept != myDepartment) return false;
                          }

                          if (_search.isNotEmpty) {
                            if (!title.contains(_search) && !desc.contains(_search)) return false;
                          }

                          return true;
                        }).toList();

                        // client-side sorting
                        filtered.sort((a, b) {
                          final ta = a.data()['createdAt'];
                          final tb = b.data()['createdAt'];
                          DateTime da = DateTime.fromMillisecondsSinceEpoch(0);
                          DateTime db = DateTime.fromMillisecondsSinceEpoch(0);
                          if (ta is Timestamp) da = ta.toDate();
                          if (tb is Timestamp) db = tb.toDate();

                          final cmp = da.compareTo(db);
                          return _sortMode == _SortMode.newest ? -cmp : cmp;
                        });

                        if (filtered.isEmpty) {
                          return AppEmptyState(
                            icon: Icons.search_off_rounded,
                            title: 'No reports found',
                            subtitle: 'Try changing filters or clearing the search.',
                            action: OutlinedButton(
                              onPressed: _clearFilters,
                              child: const Text('Clear filters'),
                            ),
                          );
                        }

                        return RefreshIndicator(
                          onRefresh: _refresh,
                          child: ListView.separated(
                            controller: _scrollCtrl,
                            padding: const EdgeInsets.fromLTRB(14, 6, 14, 16),
                            itemCount: filtered.length + 1,
                            separatorBuilder: (_, __) => const SizedBox(height: 12),
                            itemBuilder: (context, i) {
                              if (i == 0) {
                                return Padding(
                                  padding: const EdgeInsets.only(bottom: 2),
                                  child: Text(
                                    '${filtered.length} report(s)',
                                    style: const TextStyle(
                                      color: AppColors.muted,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                );
                              }

                              final doc = filtered[i - 1];
                              final data = doc.data();

                              final type = (data['type'] ?? '').toString();
                              final status = (data['status'] ?? '').toString();
                              final title = (data['title'] ?? '').toString();
                              final desc = (data['description'] ?? '').toString();

                              final ts = data['createdAt'];
                              DateTime? createdAt;
                              if (ts is Timestamp) createdAt = ts.toDate();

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
                                  child: Row(
                                    children: [
                                      Container(
                                        width: 44,
                                        height: 44,
                                        decoration: BoxDecoration(
                                          shape: BoxShape.circle,
                                          color: typeC.withOpacity(0.16),
                                          boxShadow: [
                                            BoxShadow(
                                              blurRadius: 20,
                                              color: typeC.withOpacity(0.18),
                                            ),
                                          ],
                                        ),
                                        child: Icon(ReportUi.typeIcon(type), color: typeC),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              title.isEmpty ? 'Untitled report' : title,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(
                                                fontWeight: FontWeight.w900,
                                                fontSize: 16,
                                              ),
                                            ),
                                            const SizedBox(height: 6),
                                            Text(
                                              desc,
                                              maxLines: 2,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: AppColors.muted),
                                            ),
                                            const SizedBox(height: 10),
                                            Row(
                                              children: [
                                                Text(
                                                  createdAt == null ? '' : _timeAgo(createdAt),
                                                  style: const TextStyle(
                                                    color: AppColors.muted,
                                                    fontSize: 12,
                                                  ),
                                                ),
                                                const SizedBox(width: 10),
                                                GlowPill(
                                                  text: ReportUi.statusLabel(status),
                                                  color: statusC,
                                                ),
                                                const Spacer(),
                                                if (followedIds.contains(doc.id))
                                                  const Icon(Icons.bookmark_rounded, size: 18),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                    ],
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
              ),
            ],
          ),
        );
      },
    );
  }
}

class _HomeInitData {
  final Map<String, dynamic> userData;
  final bool isAdmin;

  _HomeInitData({required this.userData, required this.isAdmin});
}
