import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'local_notifications_service.dart';

class AnnouncementListener {
  AnnouncementListener._();
  static final instance = AnnouncementListener._();

  StreamSubscription<QuerySnapshot<Map<String, dynamic>>>? _sub;
  DateTime? _lastSeen;

  void start() {
    stop();

    _sub = FirebaseFirestore.instance
        .collection('announcements')
        .orderBy('createdAt', descending: true)
        .limit(10)
        .snapshots()
        .listen((snap) async {
      for (final doc in snap.docs) {
        final data = doc.data();
        final ts = data['createdAt'];
        final createdAt = ts is Timestamp ? ts.toDate() : null;
        if (createdAt == null) continue;

        if (_lastSeen != null && !createdAt.isAfter(_lastSeen!)) continue;

        final title = (data['title'] ?? 'Announcement').toString();
        final body = (data['body'] ?? '').toString();

        await LocalNotificationsService.instance.show(title: title, body: body);
      }

      final newest = snap.docs.isNotEmpty
          ? (snap.docs.first.data()['createdAt'] as Timestamp?)?.toDate()
          : null;
      if (newest != null) _lastSeen = newest;
    });
  }

  void stop() {
    _sub?.cancel();
    _sub = null;
  }
}
