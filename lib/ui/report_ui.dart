import 'package:flutter/material.dart';
import 'app_colors.dart';

class ReportUi {
  // Stored in Firestore (Turkish)
  static const String statusOpenTr = 'Açık';
  static const String statusReviewTr = 'İnceleniyor';
  static const String statusResolvedTr = 'Çözüldü';

  static String statusLabel(String storedTr) {
    switch (storedTr) {
      case statusOpenTr:
        return 'Open';
      case statusReviewTr:
        return 'In Review';
      case statusResolvedTr:
        return 'Resolved';
      default:
        return storedTr.isEmpty ? '-' : storedTr;
    }
  }

  static Color statusColor(String storedTr) {
    switch (storedTr) {
      case statusOpenTr:
        return AppColors.neonBlue;
      case statusReviewTr:
        return AppColors.warning;
      case statusResolvedTr:
        return AppColors.success;
      default:
        return AppColors.muted;
    }
  }

  static IconData typeIcon(String type) {
    switch (type) {
      case 'Health':
        return Icons.local_hospital_rounded;
      case 'Security':
        return Icons.shield_rounded;
      case 'Environment':
        return Icons.eco_rounded;
      case 'Lost & Found':
        return Icons.search_rounded;
      case 'Technical':
        return Icons.build_rounded;
      default:
        return Icons.report_rounded;
    }
  }

  static Color typeColor(String type) {
    switch (type) {
      case 'Health':
        return AppColors.neonPink;
      case 'Security':
        return AppColors.neonBlue;
      case 'Environment':
        return AppColors.success;
      case 'Lost & Found':
        return AppColors.neonPurple;
      case 'Technical':
        return AppColors.warning;
      default:
        return AppColors.muted;
    }
  }
}
