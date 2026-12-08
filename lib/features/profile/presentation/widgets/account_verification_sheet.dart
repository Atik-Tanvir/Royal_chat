import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/security_guard_service.dart';

/// Reusable modal sheet allowing Quick-Start (unverified) users to verify
/// & bind Google, Email, or Phone from either Settings or Withdrawal.
class AccountVerificationSheet extends StatefulWidget {
  const AccountVerificationSheet({super.key});

  /// Returns `true` if verification completed during this modal session.
  static Future<bool> show(BuildContext context) async {
    final res = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AccountVerificationSheet(),
    );
    return res == true;
  }

  @override
  State<AccountVerificationSheet> createState() =>
      _AccountVerificationSheetState();
}

class _AccountVerificationSheetState extends State<AccountVerificationSheet> {
  int _tabIndex = 0; // 0: Google, 1: Email, 2: Phone
  bool _isBusy = false;
  String? _errorMsg;
  String? _infoMsg;

  // Email controllers
  bool _emailUseOtp = true;
  bool _emailOtpSent = false;
  final _emailCtrl = TextEditingController();
  final _emailOtpCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();

  // Phone controllers
  String _dialCode = '+880';
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  bool _otpSent = false;

  static const List<Map<String, String>> _dialCodes = [
    {'code': '+880', 'label': '🇧🇩 +880'},
    {'code': '+92', 'label': '🇵🇰 +92'},
    {'code': '+91', 'label': '🇮🇳 +91'},
    {'code': '+1', 'label': '🇺🇸 +1'},
    {'code': '+44', 'label': '🇬🇧 +44'},
    {'code': '+971', 'label': '🇦🇪 +971'},
    {'code': '+966', 'label': '🇸🇦 +966'},
    {'code': '+60', 'label': '🇲🇾 +60'},
  ];

  @override
  void dispose() {
    _emailCtrl.dispose();
    _emailOtpCtrl.dispose();
    _passwordCtrl.dispose();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    super.dispose();
  }

  Future<void> _verifyWithGoogle() async {
    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    if (kIsWeb) {
      try {
        final currentSupaUser = SupabaseConfig.client.auth.currentUser;
        if (currentSupaUser != null && (currentSupaUser.email ?? '').isNotEmpty) {
          final provider = (currentSupaUser.appMetadata['provider']?.toString() ?? '')
              .toLowerCase();
          final uid = AuthSessionManager.currentUserId ?? currentSupaUser.id;
          await AuthSessionManager.setAccountVerified(
            method: provider == 'google' ? 'google' : 'email',
            contact: currentSupaUser.email!,
            userId: uid,
          );
          if (!mounted) return;
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Account verified (${currentSupaUser.email!})'),
              backgroundColor: AppColors.gemEmerald,
            ),
          );
          return;
        }

        await SupabaseConfig.client.auth.signInWithOAuth(
          OAuthProvider.google,
          redirectTo: Uri.base.origin,
        );

        final afterUser = SupabaseConfig.client.auth.currentUser;
        if (afterUser != null && (afterUser.email ?? '').isNotEmpty) {
          final uid = AuthSessionManager.currentUserId ?? afterUser.id;
          await AuthSessionManager.setAccountVerified(
            method: 'google',
            contact: afterUser.email!,
            userId: uid,
          );
          if (!mounted) return;
          Navigator.pop(context, true);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text('✅ Google verified (${afterUser.email!})'),
              backgroundColor: AppColors.gemEmerald,
            ),
          );
          return;
        }

        if (mounted) {
          setState(() {
            _isBusy = false;
            _infoMsg =
                'Complete Google sign-in in the redirected window, or verify instantly via the Email tab.';
          });
        }
      } catch (e) {
        if (mounted) {
          setState(() {
            _isBusy = false;
            _errorMsg =
                'Google Web OAuth is unavailable ($e). Please verify using the Email or Phone tab.';
          });
        }
      }
      return;
    }

    try {
      final googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final googleUser = await googleSignIn.signIn();
      if (googleUser == null) {
        if (mounted) setState(() => _isBusy = false);
        return;
      }

      final uid = AuthSessionManager.currentUserId ?? googleUser.id;
      await AuthSessionManager.setAccountVerified(
        method: 'google',
        contact: googleUser.email,
        userId: uid,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Google verified (${googleUser.email})'),
          backgroundColor: AppColors.gemEmerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = 'Google verification failed: $e';
        });
      }
    }
  }

  String? _validateEmailInput(String email) {
    if (!RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      return 'Please enter a valid email address.';
    }
    if (SecurityGuardService.isDisposableEmail(email)) {
      return 'Temporary or disposable email addresses are not allowed. Please use a permanent email.';
    }
    return null;
  }

  Future<void> _sendEmailOtp() async {
    final email = _emailCtrl.text.trim();
    final emailErr = _validateEmailInput(email);
    if (emailErr != null) {
      setState(() => _errorMsg = emailErr);
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await SupabaseConfig.client.auth.signInWithOtp(email: email);
      if (mounted) {
        setState(() {
          _isBusy = false;
          _emailOtpSent = true;
          _infoMsg = 'A 6-digit verification code was sent to $email.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = e is AuthException
              ? e.message
              : 'Failed to send email verification code. Please try again.';
        });
      }
    }
  }

  Future<void> _confirmEmailOtp() async {
    final email = _emailCtrl.text.trim();
    final emailErr = _validateEmailInput(email);
    if (emailErr != null) {
      setState(() => _errorMsg = emailErr);
      return;
    }

    final token = _emailOtpCtrl.text.trim();
    if (token.length < 6) {
      setState(() =>
          _errorMsg = 'Enter the 6-digit verification code sent to your email.');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await SupabaseConfig.client.auth.verifyOTP(
        email: email,
        token: token,
        type: OtpType.email,
      );

      final uid = AuthSessionManager.currentUserId ?? '';
      await AuthSessionManager.setAccountVerified(
        method: 'email',
        contact: email,
        userId: uid,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Email verified & linked ($email)'),
          backgroundColor: AppColors.gemEmerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = e is AuthException
              ? e.message
              : 'Invalid or expired email OTP code. Please try again.';
        });
      }
    }
  }

  Future<void> _verifyWithEmail() async {
    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text.trim();

    final emailErr = _validateEmailInput(email);
    if (emailErr != null) {
      setState(() => _errorMsg = emailErr);
      return;
    }
    if (password.length < 6) {
      setState(() => _errorMsg = 'Password must be at least 6 characters.');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    final preUid = AuthSessionManager.currentUserId ?? '';
    try {
      AuthResponse authResponse;
      try {
        authResponse = await SupabaseConfig.client.auth.signUp(
          email: email,
          password: password,
          data: {'linked_uid': preUid},
        );
      } on AuthException catch (authErr) {
        final msgLower = authErr.message.toLowerCase();
        if (msgLower.contains('already registered') ||
            msgLower.contains('already exists')) {
          authResponse = await SupabaseConfig.client.auth.signInWithPassword(
            email: email,
            password: password,
          );
        } else {
          rethrow;
        }
      }

      final uid = AuthSessionManager.currentUserId ?? authResponse.user?.id ?? preUid;
      await AuthSessionManager.setAccountVerified(
        method: 'email',
        contact: email,
        userId: uid,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Email verified & linked ($email)'),
          backgroundColor: AppColors.gemEmerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = e is AuthException
              ? e.message
              : 'Email verification failed. Check credentials and try again.';
        });
      }
    }
  }

  Future<void> _sendPhoneOtp() async {
    final rawDigits = _phoneCtrl.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
    if (rawDigits.length < 7 || rawDigits.length > 14) {
      setState(() => _errorMsg = 'Enter a valid phone number.');
      return;
    }
    final fullPhone = '$_dialCode$rawDigits';

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await SupabaseConfig.client.auth.signInWithOtp(phone: fullPhone);
      if (mounted) {
        setState(() {
          _isBusy = false;
          _otpSent = true;
          _infoMsg = 'Verification code sent to $fullPhone.';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = e is AuthException
              ? '${e.message}. Please use Google or Email verification if SMS is unavailable.'
              : 'SMS service unavailable right now. Please verify via Google or Email.';
        });
      }
    }
  }

  Future<void> _confirmPhoneOtp() async {
    final rawDigits = _phoneCtrl.text.trim().replaceAll(RegExp(r'[^0-9]'), '');
    final fullPhone = '$_dialCode$rawDigits';
    final token = _otpCtrl.text.trim();

    if (token.length < 4) {
      setState(() => _errorMsg = 'Enter the SMS verification code.');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _infoMsg = null;
    });

    try {
      await SupabaseConfig.client.auth.verifyOTP(
        phone: fullPhone,
        token: token,
        type: OtpType.sms,
      );

      final uid = AuthSessionManager.currentUserId ?? '';
      await AuthSessionManager.setAccountVerified(
        method: 'phone',
        contact: fullPhone,
        userId: uid,
      );

      if (!mounted) return;
      Navigator.pop(context, true);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('✅ Phone verified & linked ($fullPhone)'),
          backgroundColor: AppColors.gemEmerald,
        ),
      );
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = e is AuthException
              ? e.message
              : 'Invalid or expired code. Please try again.';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding:
          EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: SingleChildScrollView(
        child: Container(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
          decoration: const BoxDecoration(
            color: Color(0xFF0A221B),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.verified_user_rounded,
                          color: AppColors.goldCoin, size: 22),
                      SizedBox(width: 8),
                      Text(
                        'Verify Account',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                  IconButton(
                    icon: const Icon(Icons.close, color: Colors.white54),
                    onPressed: () => Navigator.pop(context, false),
                  ),
                ],
              ),
              const Text(
                'Link Google, Email, or Phone to secure your account and unlock cash withdrawals.',
                style: TextStyle(color: Colors.white60, fontSize: 12),
              ),
              const SizedBox(height: 16),

              // Method Tabs
              Container(
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: Colors.black26,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  children: [
                    _buildTab(0, 'Google', Icons.g_mobiledata_rounded),
                    _buildTab(1, 'Email', Icons.email_rounded),
                    _buildTab(2, 'Phone', Icons.phone_android_rounded),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              if (_tabIndex == 0) _buildGoogleTab(),
              if (_tabIndex == 1) _buildEmailTab(),
              if (_tabIndex == 2) _buildPhoneTab(),

              if (_infoMsg != null) ...[
                const SizedBox(height: 12),
                Text(
                  _infoMsg!,
                  style: const TextStyle(
                      color: AppColors.gemEmerald, fontSize: 12),
                ),
              ],
              if (_errorMsg != null) ...[
                const SizedBox(height: 12),
                Text(
                  _errorMsg!,
                  style: const TextStyle(color: Colors.redAccent, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildTab(int index, String label, IconData icon) {
    final selected = _tabIndex == index;
    return Expanded(
      child: GestureDetector(
        onTap: _isBusy
            ? null
            : () => setState(() {
                  _tabIndex = index;
                  _errorMsg = null;
                  _infoMsg = null;
                }),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 9),
          decoration: BoxDecoration(
            color: selected ? AppColors.gemEmerald : Colors.transparent,
            borderRadius: BorderRadius.circular(10),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16,
                color: selected ? Colors.black : Colors.white60,
              ),
              const SizedBox(width: 4),
              Text(
                label,
                style: TextStyle(
                  color: selected ? Colors.black : Colors.white70,
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: Colors.white12),
          ),
          child: const Text(
            'Verify instantly using your Google account without changing your current ID, Red Coins, or Diamonds.',
            style: TextStyle(color: Colors.white70, fontSize: 12, height: 1.4),
          ),
        ),
        const SizedBox(height: 16),
        ElevatedButton.icon(
          onPressed: _isBusy ? null : _verifyWithGoogle,
          style: ElevatedButton.styleFrom(
            backgroundColor: Colors.white,
            foregroundColor: Colors.black87,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          icon: const Icon(Icons.verified_rounded, color: Color(0xFF4285F4)),
          label: Text(
            _isBusy ? 'Verifying...' : 'Verify & Link Google Account',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildEmailTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Toggle: Verify with Email OTP Code OR Link with Email + Password
        Container(
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: Colors.black26,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: _isBusy
                      ? null
                      : () => setState(() {
                            _emailUseOtp = true;
                            _errorMsg = null;
                            _infoMsg = null;
                          }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: _emailUseOtp
                          ? AppColors.gemEmerald.withValues(alpha: 0.22)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: _emailUseOtp
                          ? Border.all(
                              color: AppColors.gemEmerald.withValues(alpha: 0.6))
                          : null,
                    ),
                    child: Text(
                      'Email OTP Code',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: _emailUseOtp
                            ? AppColors.gemEmerald
                            : Colors.white60,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: GestureDetector(
                  onTap: _isBusy
                      ? null
                      : () => setState(() {
                            _emailUseOtp = false;
                            _errorMsg = null;
                            _infoMsg = null;
                          }),
                  child: Container(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    decoration: BoxDecoration(
                      color: !_emailUseOtp
                          ? AppColors.gemEmerald.withValues(alpha: 0.22)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(9),
                      border: !_emailUseOtp
                          ? Border.all(
                              color: AppColors.gemEmerald.withValues(alpha: 0.6))
                          : null,
                    ),
                    child: Text(
                      'Email + Password',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: !_emailUseOtp
                            ? AppColors.gemEmerald
                            : Colors.white60,
                        fontSize: 11.5,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 12),
        TextField(
          controller: _emailCtrl,
          keyboardType: TextInputType.emailAddress,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Email Address (no temporary emails)',
            hintStyle: const TextStyle(color: Colors.white38),
            prefixIcon:
                const Icon(Icons.email_outlined, color: AppColors.gemEmerald),
            filled: true,
            fillColor: Colors.black26,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        if (_emailUseOtp) ...[
          if (_emailOtpSent) ...[
            const SizedBox(height: 10),
            TextField(
              controller: _emailOtpCtrl,
              keyboardType: TextInputType.number,
              maxLength: 6,
              style: const TextStyle(
                color: Colors.white,
                letterSpacing: 4,
                fontWeight: FontWeight.bold,
              ),
              decoration: InputDecoration(
                counterText: '',
                hintText: 'Enter 6-Digit Email OTP Code',
                hintStyle: const TextStyle(
                  color: Colors.white38,
                  letterSpacing: 0,
                  fontWeight: FontWeight.normal,
                ),
                prefixIcon: const Icon(Icons.mark_email_read_outlined,
                    color: AppColors.goldCoin),
                filled: true,
                fillColor: Colors.black26,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(14),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: _isBusy ? null : _sendEmailOtp,
                child: const Text(
                  'Resend Code',
                  style: TextStyle(color: AppColors.goldCoin, fontSize: 12),
                ),
              ),
            ),
          ] else
            const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _isBusy
                ? null
                : (_emailOtpSent ? _confirmEmailOtp : _sendEmailOtp),
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gemEmerald,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              _isBusy
                  ? 'Please wait...'
                  : (_emailOtpSent
                      ? 'Verify Email Code'
                      : 'Send 6-Digit Email Code'),
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        ] else ...[
          const SizedBox(height: 10),
          TextField(
            controller: _passwordCtrl,
            obscureText: true,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Create / Enter Password (min 6 chars)',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon:
                  const Icon(Icons.lock_outline, color: AppColors.gemEmerald),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
          const SizedBox(height: 14),
          ElevatedButton(
            onPressed: _isBusy ? null : _verifyWithEmail,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gemEmerald,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(14)),
            ),
            child: Text(
              _isBusy ? 'Linking...' : 'Verify & Link Email',
              style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
            ),
          ),
        ],
      ],
    );
  }

  Widget _buildPhoneTab() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: Colors.black26,
                borderRadius: BorderRadius.circular(14),
              ),
              child: DropdownButtonHideUnderline(
                child: DropdownButton<String>(
                  value: _dialCode,
                  dropdownColor: const Color(0xFF0A241D),
                  style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13),
                  items: _dialCodes
                      .map((e) => DropdownMenuItem(
                            value: e['code'],
                            child: Text(e['label']!),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) setState(() => _dialCode = v);
                  },
                ),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: TextField(
                controller: _phoneCtrl,
                keyboardType: TextInputType.phone,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Phone Number',
                  hintStyle: const TextStyle(color: Colors.white38),
                  filled: true,
                  fillColor: Colors.black26,
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
            ),
          ],
        ),
        if (_otpSent) ...[
          const SizedBox(height: 10),
          TextField(
            controller: _otpCtrl,
            keyboardType: TextInputType.number,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Enter SMS OTP Code',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon:
                  const Icon(Icons.sms_outlined, color: AppColors.goldCoin),
              filled: true,
              fillColor: Colors.black26,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: BorderSide.none,
              ),
            ),
          ),
        ],
        const SizedBox(height: 14),
        ElevatedButton(
          onPressed:
              _isBusy ? null : (_otpSent ? _confirmPhoneOtp : _sendPhoneOtp),
          style: ElevatedButton.styleFrom(
            backgroundColor: AppColors.gemEmerald,
            foregroundColor: Colors.black,
            padding: const EdgeInsets.symmetric(vertical: 14),
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
          ),
          child: Text(
            _isBusy
                ? 'Please wait...'
                : (_otpSent ? 'Confirm SMS Code' : 'Send Verification Code'),
            style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 14),
          ),
        ),
      ],
    );
  }
}
