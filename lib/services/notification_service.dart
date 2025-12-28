import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'announcement_listener.dart';
import 'report_status_listener.dart';
import 'emergency_alert_listener.dart';
import 'local_notifications_service.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  bool _statusUpdatesEnabled = true;
  bool _emergencyAlertsEnabled = true;

  Future<void> init() async {
    await LocalNotificationsService.instance.init();
    await FirebaseMessaging.instance.requestPermission();
  }

  Future<void> subscribeAllUsers() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
  }

  void startWatchingAnnouncements() {
    AnnouncementListener.instance.start();
  }

  void startWatchingFollowedReports() {
    if (_statusUpdatesEnabled) {
      ReportStatusListener.instance.start();
    }
    if (_emergencyAlertsEnabled) {
      EmergencyAlertListener.instance.start();
    }
  }

  Future<void> setStatusUpdatesEnabled(bool enabled) async {
    _statusUpdatesEnabled = enabled;
    if (enabled) {
      ReportStatusListener.instance.start();
    } else {
      ReportStatusListener.instance.stop();
    }
  }

  Future<void> setEmergencyAlertsEnabled(bool enabled) async {
    _emergencyAlertsEnabled = enabled;
    if (enabled) {
      EmergencyAlertListener.instance.start();
    } else {
      EmergencyAlertListener.instance.stop();
    }
  }

  Future<void> subscribeReport(String reportId) async {}

  Future<void> unsubscribeReport(String reportId) async {}
}
