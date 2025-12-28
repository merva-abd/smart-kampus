import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'followed_reports_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/app_colors.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<Map<String, dynamic>> _loadProfile() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};

    final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
    final data = doc.data() ?? {};
    return {
      'email': user.email ?? '',
      'name': data['name'] ?? data['fullName'] ?? '',
      'department': data['department'] ?? data['unit'] ?? '',
      'role': (data['role'] ?? 'user').toString(),
    };
  }

  Future<void> _logout(BuildContext context) async {
    await FirebaseAuth.instance.signOut();
    if (context.mounted) {
      Navigator.pushNamedAndRemoveUntil(context, '/login', (_) => false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return NeonScaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: FutureBuilder<Map<String, dynamic>>(
        future: _loadProfile(),
        builder: (context, snap) {
          if (!snap.hasData) {
            return const Center(child: CircularProgressIndicator());
          }
          final data = snap.data ?? {};
          final name = (data['name'] ?? '').toString();
          final email = (data['email'] ?? '').toString();
          final department = (data['department'] ?? '').toString();
          final role = (data['role'] ?? 'user').toString();

          return ListView(
            padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
            children: [
              NeonCard(
                child: Row(
                  children: [
                    Container(
                      width: 54,
                      height: 54,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.neonBlue.withOpacity(0.16),
                      ),
                      child: const Icon(Icons.person_rounded, color: AppColors.neonBlue),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            name.isEmpty ? 'User' : name,
                            style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                          ),
                          const SizedBox(height: 4),
                          Text(email, style: const TextStyle(color: AppColors.muted)),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 10,
                            runSpacing: 10,
                            children: [
                              if (department.isNotEmpty)
                                GlowPill(text: department, color: AppColors.neonPurple),
                              GlowPill(text: 'Role: $role', color: AppColors.neonPink),
                            ],
                          )
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 12),
              InkWell(
                borderRadius: BorderRadius.circular(22),
                onTap: () {
                  Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => const FollowedReportsScreen()),
                  );
                },
                child: NeonCard(
                  padding: const EdgeInsets.all(14),
                  child: const Row(
                    children: [
                      Icon(Icons.bookmark_rounded),
                      SizedBox(width: 10),
                      Expanded(child: Text('Followed Reports', style: TextStyle(fontWeight: FontWeight.w800))),
                      Icon(Icons.chevron_right_rounded),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 18),
              SizedBox(
                height: 52,
                child: OutlinedButton.icon(
                  onPressed: () => _logout(context),
                  icon: const Icon(Icons.logout_rounded),
                  label: const Text('Logout'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
