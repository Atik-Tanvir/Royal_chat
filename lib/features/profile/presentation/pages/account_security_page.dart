import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../auth/presentation/pages/login_page.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';

/// Nested Account & Security settings page so sensitive actions like Log Out
/// are tucked away inside Settings rather than exposed on the main Profile tab.
class AccountSecurityPage extends StatefulWidget {
  const AccountSecurityPage({super.key});

  @override
  State<AccountSecurityPage> createState() => _AccountSecurityPageState();
}

class _AccountSecurityPageState extends State<AccountSecurityPage> {
  bool _showAdvanced = false;

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      builder: (dlgCtx) => AlertDialog(
        backgroundColor: AppColors.dialogSurface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
          side: BorderSide(color: Colors.redAccent.withValues(alpha: 0.45)),
        ),
        title: const Row(
          children: [
            Icon(Icons.shield_outlined, color: Colors.amberAccent, size: 22),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'Confirm Log Out',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ],
        ),
        content: const Text(
          'Are you sure you want to log out?\n\nNote: This device remains locked to your single account — switching to or creating a different account on this device is not permitted.',
          style: TextStyle(color: Colors.white70, fontSize: 13, height: 1.45),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dlgCtx),
            child: const Text(
              'Stay Signed In',
              style: TextStyle(
                color: AppColors.gemEmerald,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.redAccent,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            onPressed: () {
              Navigator.pop(dlgCtx);
              context.read<ProfileBloc>().add(SignOutEvent());
              Navigator.of(context).pushAndRemoveUntil(
                MaterialPageRoute(builder: (_) => const LoginPage()),
                (route) => false,
              );
            },
            child: const Text(
              'Log Out',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final profile = context.watch<ProfileBloc>().state.profile;
    final uid = profile.userId;
    final email = AuthSessionManager.currentUserEmail ?? 'Linked to Device';

    return Scaffold(
      backgroundColor: const Color(0xFF041510),
      appBar: AppBar(
        backgroundColor: const Color(0xFF07241D),
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text(
          'Account & Security',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: const Color(0xFF0A241D),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(
                color: AppColors.gemEmerald.withValues(alpha: 0.35),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.verified_user_rounded,
                        color: AppColors.gemEmerald, size: 20),
                    SizedBox(width: 8),
                    Text(
                      'Single-Account Device Lock Active',
                      style: TextStyle(
                        color: AppColors.gemEmerald,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                const Text(
                  'For account safety and fair rewards, only 1 account is permitted per device. Account switching is disabled.',
                  style: TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                    height: 1.4,
                  ),
                ),
                const Divider(color: Colors.white12, height: 24),
                _infoRow('Account Name', profile.nickname),
                const SizedBox(height: 8),
                _infoRow('Account ID', uid, copyable: true),
                const SizedBox(height: 8),
                _infoRow('Login Identifier', email),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFF0A241D),
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: Colors.white12),
            ),
            child: Column(
              children: [
                const ListTile(
                  leading: Icon(Icons.privacy_tip_outlined,
                      color: AppColors.gemCyan),
                  title: Text(
                    'Community Guidelines & Privacy',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  subtitle: Text(
                    'Royal Chat Live follows international safety policies',
                    style: TextStyle(color: Colors.white54, fontSize: 11),
                  ),
                ),
                const Divider(color: Colors.white10, height: 1),
                const ListTile(
                  leading: Icon(Icons.info_outline_rounded,
                      color: AppColors.goldCoin),
                  title: Text(
                    'App Version',
                    style: TextStyle(color: Colors.white, fontSize: 14),
                  ),
                  trailing: Text(
                    'v1.0.0',
                    style: TextStyle(
                        color: Colors.white54,
                        fontSize: 12,
                        fontWeight: FontWeight.bold),
                  ),
                ),
                const Divider(color: Colors.white10, height: 1),
                ListTile(
                  onTap: () => setState(() => _showAdvanced = !_showAdvanced),
                  leading: const Icon(Icons.tune_rounded,
                      color: Colors.white54),
                  title: const Text(
                    'Advanced Session Options',
                    style: TextStyle(color: Colors.white70, fontSize: 14),
                  ),
                  trailing: Icon(
                    _showAdvanced
                        ? Icons.keyboard_arrow_up_rounded
                        : Icons.keyboard_arrow_down_rounded,
                    color: Colors.white54,
                  ),
                ),
                if (_showAdvanced) ...[
                  const Divider(color: Colors.white10, height: 1),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Only log out if you need to re-authenticate this same account.',
                          style: TextStyle(color: Colors.white54, fontSize: 11),
                        ),
                        const SizedBox(height: 10),
                        OutlinedButton.icon(
                          onPressed: () => _confirmLogout(context),
                          icon: const Icon(Icons.logout_rounded,
                              color: Colors.redAccent, size: 17),
                          label: const Text(
                            'Log Out',
                            style: TextStyle(
                              color: Colors.redAccent,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          style: OutlinedButton.styleFrom(
                            side: BorderSide(
                              color: Colors.redAccent.withValues(alpha: 0.45),
                            ),
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _infoRow(String label, String value, {bool copyable = false}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label,
            style: const TextStyle(color: Colors.white54, fontSize: 12)),
        Flexible(
          child: GestureDetector(
            onTap: copyable
                ? () {
                    Clipboard.setData(ClipboardData(text: value));
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(
                        content: Text('Account ID copied'),
                        backgroundColor: AppColors.gemEmerald,
                      ),
                    );
                  }
                : null,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    value,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (copyable) ...[
                  const SizedBox(width: 4),
                  const Icon(Icons.copy_rounded,
                      size: 13, color: AppColors.goldCoin),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}
