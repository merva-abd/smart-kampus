import 'package:cloud_firestore/cloud_firestore.dart';

class AnnouncementsService {
  AnnouncementsService._();

  static final _db = FirebaseFirestore.instance;

  static Stream<QuerySnapshot<Map<String, dynamic>>> streamLatestAnnouncement() {
    return _db
        .collection('announcements')
        // Use server-created time when available
        .orderBy('createdAt', descending: true)
        .limit(10) // we keep a few so docChanges works reliably
        .snapshots();
  }

  static Future<void> publishAnnouncement({
    required String title,
    required String body,
    required String target, // example: "all_users"
  }) async {
    await _db.collection('announcements').add({
      'title': title.trim(),
      'body': body.trim(),
      'target': target.trim(), // keep "all_users"
      'createdAt': FieldValue.serverTimestamp(),
      // fallback ordering/time on first write before serverTimestamp is resolved
      'createdAtClient': Timestamp.now(),
    });
  }
}
