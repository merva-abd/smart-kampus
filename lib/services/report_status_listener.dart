import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'local_notifications_service.dart';

class ReportStatusListener {
  ReportStatusListener._();
  static final instance = ReportStatusListener._();

  final Map<String, StreamSubscription<DocumentSnapshot<Map<String, dynamic>>>>
      _reportSubs = {};

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _followingSub;

  void start() {
    stop();

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    _followingSub = FirebaseFirestore.instance
        .collection('users')
        .doc(user.uid)
        .collection('followingReports')
        .snapshots()
        .listen((snap) {
      final followedIds = <String>{};
      for (final d in snap.docs) {
        final id = (d.data()['reportId'] ?? '').toString();
        if (id.isNotEmpty) followedIds.add(id);
      }

      for (final id in _reportSubs.keys.toList()) {
        if (!followedIds.contains(id)) {
          _reportSubs[id]?.cancel();
          _reportSubs.remove(id);
        }
      }

      for (final id in followedIds) {
        if (_reportSubs.containsKey(id)) continue;

        final sub = FirebaseFirestore.instance
            .collection('reports')
            .doc(id)
            .snapshots()
            .listen((docSnap) async {
          if (!docSnap.exists) return;
          final data = docSnap.data() ?? {};
          final title = (data['title'] ?? 'Report').toString();
          final status = (data['status'] ?? '').toString();
          if (status.isEmpty) return;

          await LocalNotificationsService.instance.show(
            title: 'Status updated',
            body: '$title → $status',
          );
        });

        _reportSubs[id] = sub;
      }
    });
  }

  void stop() {
    _followingSub?.cancel();
    _followingSub = null;

    for (final sub in _reportSubs.values) {
      sub.cancel();
    }
    _reportSubs.clear();
  }
}
