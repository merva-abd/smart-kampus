import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';

import 'followed_reports_screen.dart';
import '../ui/neon_widgets.dart';
import '../ui/app_colors.dart';

class ProfileSettingsScreen extends StatefulWidget {
  final Future<void> Function()? onLogout;

  const ProfileSettingsScreen({super.key, this.onLogout});

  @override
  State<ProfileSettingsScreen> createState() => _ProfileSettingsScreenState();
}

class _ProfileSettingsScreenState extends State<ProfileSettingsScreen> {
  final _db = FirebaseFirestore.instance;

  User? get _user => FirebaseAuth.instance.currentUser;

  Stream<DocumentSnapshot<Map<String, dynamic>>> _profileStream() {
    final uid = _user?.uid;
    if (uid == null) {
      return const Stream.empty();
    }
    return _db.collection('users').doc(uid).snapshots();
  }

  Future<void> _editName(String currentName) async {
    final user = _user;
    if (user == null) return;

    final ctrl = TextEditingController(text: currentName == '-' ? '' : currentName);

    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Edit name'),
        content: TextField(
          controller: ctrl,
          textInputAction: TextInputAction.done,
          decoration: const InputDecoration(
            labelText: 'Full name',
            hintText: 'Enter your name',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (ok != true) return;

    final newName = ctrl.text.trim();

    if (newName.isEmpty || newName.length < 2) {
      if (!mounted) return;
      AppSnack.error(context, 'Name must be at least 2 characters.');
      return;
    }

    if (newName.length > 40) {
      if (!mounted) return;
      AppSnack.error(context, 'Name is too long (max 40).');
      return;
    }

    try {
      await _db.collection('users').doc(user.uid).update({
        'fullName': newName,
        'updatedAt': FieldValue.serverTimestamp(),
      });

      await user.updateDisplayName(newName);

      if (!mounted) return;
      AppSnack.success(context, 'Name updated ✅');
    } on FirebaseException catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Firestore error: ${e.code}');
    } catch (e) {
      if (!mounted) return;
      AppSnack.error(context, 'Error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = _user;

    return NeonScaffold(
      appBar: AppBar(title: const Text('Profile & Settings')),
      body: user == null
          ? const AppEmptyState(
              icon: Icons.lock_outline_rounded,
              title: 'Not logged in',
              subtitle: 'Please login to view your profile.',
            )
          : StreamBuilder<DocumentSnapshot<Map<String, dynamic>>>(
              stream: _profileStream(),
              builder: (context, snap) {
                if (snap.hasError) {
                  return AppEmptyState(
                    icon: Icons.warning_amber_rounded,
                    title: 'Something went wrong',
                    subtitle: '${snap.error}',
                  );
                }
                if (!snap.hasData) return const Center(child: CircularProgressIndicator());

                final data = snap.data!.data() ?? {};

                final name = (data['fullName'] ?? '-').toString();
                final email = (data['email'] ?? (user.email ?? '-')).toString();
                final role = (data['role'] ?? '-').toString();
                final dept = (data['department'] ?? '-').toString();

                return ListView(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 18),
                  children: [
                    NeonCard(
                      child: Row(
                        children: [
                          Container(
                            width: 56,
                            height: 56,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: AppColors.neonPurple.withOpacity(0.18),
                              boxShadow: [
                                BoxShadow(
                                  blurRadius: 22,
                                  color: AppColors.neonPurple.withOpacity(0.15),
                                ),
                              ],
                            ),
                            child: const Icon(Icons.person_rounded, color: AppColors.neonPurple),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Expanded(
                                      child: Text(
                                        name,
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Edit name',
                                      icon: const Icon(Icons.edit_rounded),
                                      onPressed: () => _editName(name),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(email, style: const TextStyle(color: AppColors.muted)),
                                const SizedBox(height: 10),
                                Wrap(
                                  spacing: 10,
                                  runSpacing: 10,
                                  children: [
                                    GlowPill(text: dept, color: AppColors.neonBlue),
                                    GlowPill(text: 'Role: $role', color: AppColors.neonPink),
                                  ],
                                ),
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
                            Expanded(
                              child: Text('Followed Reports', style: TextStyle(fontWeight: FontWeight.w800)),
                            ),
                            Icon(Icons.chevron_right_rounded),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),
                    SizedBox(
                      height: 52,
                      child: OutlinedButton.icon(
                        onPressed: widget.onLogout,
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
