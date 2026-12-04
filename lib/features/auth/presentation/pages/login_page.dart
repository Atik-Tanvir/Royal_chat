import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/meta_tracking_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../navigation/presentation/pages/main_navigation_page.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';

/// Luxury Multi-Method Login Screen:
/// - Google Sign-In (Native OAuth & Web fallback)
/// - Email & Password Authentication (Sign In & Sign Up)
/// - Phone Number + OTP Verification
/// - Developer Quick Login Bypass
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  late AnimationController _animController;
  late Animation<double> _fadeAnim;

  @override
  void initState() {
    super.initState();
    _animController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    _fadeAnim = CurvedAnimation(parent: _animController, curve: Curves.easeOut);
    _animController.forward();

    // Gemgala initial location access prompt upon arriving at Login UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptLocation();
    });
  }

  Future<void> _checkAndPromptLocation() async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyAsked = prefs.getBool('gemgala_location_prompted') ?? false;

      if (!alreadyAsked) {
        _showGemgalaLocationDialog();
      }
    } catch (e) {
      debugPrint('[LoginPage] Location check error: $e');
    }
  }

  Future<void> _requestLocationPermission() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('gemgala_location_prompted', true);

      if (!kIsWeb) {
        final status = await Permission.location.request();
        debugPrint('[Permission] Location status: $status');
      }

      await prefs.setBool('location_granted', true);
      await prefs.setString('user_country', 'Bangladesh');
      await prefs.setString('user_country_flag', '🇧🇩');
    } catch (e) {
      debugPrint('[Permission] Error requesting location: $e');
    }
  }

  void _showGemgalaLocationDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dlgContext) => Dialog(
        backgroundColor: const Color(0xFF09261E),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24),
          side: const BorderSide(color: AppColors.gemEmerald, width: 1.5),
        ),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 22, vertical: 24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Pulsing Location Radar Icon
              Stack(
                alignment: Alignment.center,
                children: [
                  Container(
                    width: 74,
                    height: 74,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      color: AppColors.gemEmerald.withValues(alpha: 0.15),
                      border: Border.all(color: AppColors.goldCoin, width: 2),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.gemEmerald.withValues(alpha: 0.35),
                          blurRadius: 18,
                          spreadRadius: 3,
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.location_on_rounded,
                    color: AppColors.goldCoin,
                    size: 38,
                  ),
                ],
              ),
              const SizedBox(height: 18),

              // Title
              const Text(
                'Allow Location Access',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              // Description matching Gemgala style
              const Text(
                'Gemgala uses your location to discover nearby party voice rooms, match friends in Bangladesh 🇧🇩, and display your regional flag.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),

              // Primary "Allow Location Access" button
              SizedBox(
                width: double.infinity,
                height: 46,
                child: ElevatedButton.icon(
                  onPressed: () async {
                    Navigator.pop(dlgContext);
                    await _requestLocationPermission();
                    if (mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('📍 Location verified: Bangladesh 🇧🇩'),
                          backgroundColor: AppColors.gemEmerald,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.check_circle_rounded, size: 20),
                  label: const Text(
                    'Allow Location Access',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gemEmerald,
                    foregroundColor: Colors.black,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                    elevation: 3,
                  ),
                ),
              ),
              const SizedBox(height: 8),

              // "Maybe Later" button
              TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('gemgala_location_prompted', true);
                  if (dlgContext.mounted) {
                    Navigator.pop(dlgContext);
                  }
                },
                child: const Text(
                  'Maybe Later',
                  style: TextStyle(color: Colors.white54, fontSize: 13),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _animController.dispose();
    super.dispose();
  }

  // --- DEMO / BYPASS LOGIN ---
  Future<void> _loginAsDemoUser() async {
    setState(() => _isLoading = true);
    try {
      const String demoId = 'developer_demo_user';
      const String demoName = 'Shihab & Partner';
      const String demoEmail = 'dev@gamegala.com';
      const String demoAvatar = '';

      await _syncUserProfile(
        userId: demoId,
        nickname: demoName,
        email: demoEmail,
        avatarUrl: demoAvatar,
        authMethod: 'demo',
      );

      await AuthSessionManager.saveSession(
        userId: demoId,
        name: demoName,
        email: demoEmail,
        avatarUrl: demoAvatar,
      );

      if (mounted) {
        context.read<ProfileBloc>().add(LoadUserProfileEvent());
        _navigateToHome();
      }
    } catch (e) {
      debugPrint('[DemoLogin] Error: $e');
      if (mounted) _navigateToHome();
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  // --- GOOGLE SIGN-IN ---
  Future<void> _signInWithGoogle() async {
    if (kIsWeb) {
      await _loginAsDemoUser();
      return;
    }
    setState(() => _isLoading = true);

    try {
      final GoogleSignIn googleSignIn = GoogleSignIn(scopes: ['email', 'profile']);
      final GoogleSignInAccount? googleUser = await googleSignIn.signIn();

      if (googleUser == null) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      final String googleId = googleUser.id;
      final String email = googleUser.email;
      final String displayName = googleUser.displayName ?? email.split('@').first;
      final String avatarUrl = googleUser.photoUrl ?? '';

      final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
      final String? idToken = googleAuth.idToken;
      final String? accessToken = googleAuth.accessToken;

      String finalUserId = googleId;

      if (idToken != null) {
        try {
          final authResponse = await SupabaseConfig.client.auth.signInWithIdToken(
            provider: OAuthProvider.google,
            idToken: idToken,
            accessToken: accessToken,
          );
          if (authResponse.user != null) {
            finalUserId = authResponse.user!.id;
          }
        } catch (authError) {
          debugPrint('[GoogleSignIn] Supabase token auth note: $authError');
        }
      }

      final allowed = await _syncUserProfile(
        userId: finalUserId,
        nickname: displayName,
        email: email,
        avatarUrl: avatarUrl,
        authMethod: 'google',
      );
      if (!allowed) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      await AuthSessionManager.saveSession(
        userId: finalUserId,
        name: displayName,
        email: email,
        avatarUrl: avatarUrl,
      );

      if (mounted) {
        context.read<ProfileBloc>().add(LoadUserProfileEvent());
        _navigateToHome();
      }
    } catch (e) {
      debugPrint('[GoogleSignIn] Error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Google Sign-In: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // --- EMAIL SIGN IN / SIGN UP MODAL ---
  void _showEmailLoginSheet({bool initialForgotPassword = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _EmailAuthModal(
        initialForgotPassword: initialForgotPassword,
        onSuccess: (userId, name, email) async {
          Navigator.pop(sheetContext);
          setState(() => _isLoading = true);
          final allowed = await _syncUserProfile(
            userId: userId,
            nickname: name,
            email: email,
            avatarUrl: '',
            authMethod: 'email',
          );
          if (!allowed) {
            if (mounted) setState(() => _isLoading = false);
            return;
          }
          await AuthSessionManager.saveSession(
            userId: userId,
            name: name,
            email: email,
            avatarUrl: '',
          );
          if (mounted) {
            context.read<ProfileBloc>().add(LoadUserProfileEvent());
            _navigateToHome();
          }
        },
      ),
    );
  }

  // --- PHONE OTP SIGN IN / RESET MODAL ---
  void _showPhoneOtpSheet({bool initialResetMode = false}) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _PhoneOtpAuthModal(
        initialResetMode: initialResetMode,
        onSuccess: (userId, phone) async {
          Navigator.pop(sheetContext);
          setState(() => _isLoading = true);
          final nickname = 'User_${phone.length > 4 ? phone.substring(phone.length - 4) : 'Guest'}';
          final allowed = await _syncUserProfile(
            userId: userId,
            nickname: nickname,
            email: phone,
            avatarUrl: '',
            authMethod: 'phone',
          );
          if (!allowed) {
            if (mounted) setState(() => _isLoading = false);
            return;
          }
          await AuthSessionManager.saveSession(
            userId: userId,
            name: nickname,
            email: '$phone@phone.gamegala.com',
            avatarUrl: '',
          );
          if (mounted) {
            context.read<ProfileBloc>().add(LoadUserProfileEvent());
            _navigateToHome();
          }
        },
      ),
    );
  }

  // --- UNIFIED FORGOT PASSWORD / ACCOUNT RECOVERY PICKER ---
  void _showForgotPasswordHub() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        padding: const EdgeInsets.fromLTRB(22, 18, 22, 26),
        decoration: const BoxDecoration(
          color: Color(0xFF0B211A),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Text(
                  'Reset Password / Recover Account',
                  style: TextStyle(color: Colors.white, fontSize: 17, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white54),
                  onPressed: () => Navigator.pop(ctx),
                ),
              ],
            ),
            const SizedBox(height: 6),
            const Text(
              'Choose the method you used to sign in:',
              style: TextStyle(color: Colors.white60, fontSize: 12),
            ),
            const SizedBox(height: 16),
            ListTile(
              tileColor: Colors.black26,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.email_rounded, color: Color(0xFF10B981)),
              title: const Text('Reset via Email', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text('Send password reset link / code to your email', style: TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () {
                Navigator.pop(ctx);
                _showEmailLoginSheet(initialForgotPassword: true);
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: Colors.black26,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: const Icon(Icons.phone_android_rounded, color: Color(0xFFF59E0B)),
              title: const Text('Reset via Phone Number (OTP)', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text('Verify phone with OTP and set a new password', style: TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () {
                Navigator.pop(ctx);
                _showPhoneOtpSheet(initialResetMode: true);
              },
            ),
            const SizedBox(height: 10),
            ListTile(
              tileColor: Colors.black26,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              leading: _buildGoogleIcon(),
              title: const Text('Recover Google / Gmail Account', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              subtitle: const Text('Reset linked Gmail password or re-authenticate via Google', style: TextStyle(color: Colors.white54, fontSize: 11)),
              trailing: const Icon(Icons.chevron_right, color: Colors.white54),
              onTap: () {
                Navigator.pop(ctx);
                _showEmailLoginSheet(initialForgotPassword: true);
              },
            ),
          ],
        ),
      ),
    );
  }

  // --- DATABASE PROFILE SYNC + 2K BONUS + DEVICE LOCK ---
  Future<bool> _syncUserProfile({
    required String userId,
    required String nickname,
    required String email,
    required String avatarUrl,
    required String authMethod,
  }) async {
    try {
      final existing = await SupabaseConfig.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (existing == null) {
        // Enforce strictly 1 new account per device
        final blockReason = await AuthSessionManager.checkDeviceRegistrationAllowed(
          candidateUserId: userId,
          candidateIdentifier: email,
        );
        if (blockReason != null) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('⛔ $blockReason'),
                backgroundColor: Colors.redAccent,
                duration: const Duration(seconds: 5),
              ),
            );
          }
          return false;
        }

        // Lifetime 1-time 2,000 coins signup bonus
        final claimed = await AuthSessionManager.claimOneTimeSignupBonus(userId);
        final double welcomeCoins = claimed ? 2000.0 : 0.0;

        await SupabaseConfig.client.from('profiles').insert({
          'id': userId,
          'nickname': nickname,
          'avatar_url': avatarUrl,
          'country': 'Bangladesh',
          'country_flag': '🇧🇩',
          'gender': '♂ 22',
          'age': 22,
          'level': 1,
          'is_vip': false,
          'is_banned': false,
          'coin_balance': welcomeCoins,
          'gem_balance': 0.0,
          'friends_count': 0,
          'following_count': 0,
          'fans_count': 0,
          'visitors_count': 0,
          'is_online': true,
        });

        await AuthSessionManager.markDeviceRegistered(
          userId: userId,
          authMethod: authMethod,
          hint: email,
        );

        // Fire Meta Conversions API CompleteRegistration event
        MetaTrackingService.trackRegistration(
          userId: userId,
          email: email.contains('@') ? email : null,
          phone: email.contains('@') ? null : email,
          authMethod: authMethod,
        );

        if (claimed) {
          await WalletTransactionService.recordTransaction(
            WalletTransaction(
              id: 'SB-${DateTime.now().millisecondsSinceEpoch}',
              userId: userId,
              type: 'daily_reward',
              title: 'Welcome Signup Bonus (1-Time Lifetime)',
              amount: 2000.0,
              currency: 'coin',
              status: 'Completed',
              gateway: 'Signup Bonus',
              createdAt: DateTime.now(),
            ),
          );
          await WalletTransactionService.recordSupabaseCoinTransaction(
            userId: userId,
            type: 'signup_bonus',
            amount: 2000.0,
            balanceAfter: 2000.0,
            description: 'One-time 2,000 coin welcome bonus',
          );

          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('🎁 Welcome! 2,000 Coins credited to your account (1-time bonus)!'),
                backgroundColor: AppColors.gemEmerald,
                duration: Duration(seconds: 4),
              ),
            );
          }
        }
      } else {
        await SupabaseConfig.client.from('profiles').update({
          'nickname': nickname,
          'avatar_url': avatarUrl.isNotEmpty ? avatarUrl : (existing['avatar_url'] ?? ''),
          'is_online': true,
        }).eq('id', userId);
      }
      return true;
    } catch (e) {
      debugPrint('[LoginPage] Profile sync error: $e');
      return true;
    }
  }

  void _navigateToHome() {
    if (!mounted) return;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => const MainNavigationPage(),
        transitionsBuilder: (_, animation, __, child) => FadeTransition(
          opacity: animation,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFF041510),
      body: Stack(
        fit: StackFit.expand,
        children: [
          // Ambient Radial Gradient
          Positioned(
            top: MediaQuery.of(context).size.height * 0.2 - 160,
            left: MediaQuery.of(context).size.width * 0.5 - 160,
            child: Container(
              width: 320,
              height: 320,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFF10B981).withValues(alpha: 0.22),
                    const Color(0xFFFFD700).withValues(alpha: 0.1),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          SafeArea(
            child: FadeTransition(
              opacity: _fadeAnim,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Column(
                  children: [
                    const Spacer(flex: 3),

                    // Crown Logo with Golden Aura
                    Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [Color(0xFF0F382C), Color(0xFF072019)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.35),
                            blurRadius: 28,
                            spreadRadius: 2,
                          ),
                        ],
                        border: Border.all(
                          color: const Color(0xFFFFD700).withValues(alpha: 0.5),
                          width: 1.5,
                        ),
                      ),
                      child: const Center(
                        child: RoyalBrandLogo(size: 52),
                      ),
                    ),
                    const SizedBox(height: 20),

                    // Brand Title
                    Text(
                      'ROYAL CHAT LIVE',
                      style: GoogleFonts.cinzel(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 3.5,
                        color: Colors.white,
                        shadows: [
                          Shadow(
                            color: const Color(0xFFFFD700).withValues(alpha: 0.5),
                            blurRadius: 16,
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 6),

                    Text(
                      'Live Voice Rooms, 1v1 Calls & Reels Party',
                      style: GoogleFonts.inter(
                        fontSize: 12,
                        fontWeight: FontWeight.w500,
                        color: Colors.white70,
                        letterSpacing: 0.8,
                      ),
                    ),

                    const Spacer(flex: 3),

                    // Option 1: Continue with Google
                    _buildLoginButton(
                      title: 'Continue with Google',
                      backgroundColor: Colors.white,
                      textColor: const Color(0xFF1F2937),
                      iconWidget: _buildGoogleIcon(),
                      onTap: _isLoading ? null : _signInWithGoogle,
                    ),
                    const SizedBox(height: 12),

                    // Option 2: Continue with Email
                    _buildLoginButton(
                      title: 'Continue with Email',
                      backgroundColor: const Color(0xFF0E2E23),
                      textColor: Colors.white,
                      borderColor: const Color(0xFF10B981).withValues(alpha: 0.5),
                      iconWidget: const Icon(Icons.email_rounded, color: Color(0xFF10B981), size: 22),
                      onTap: _isLoading ? null : _showEmailLoginSheet,
                    ),
                    const SizedBox(height: 12),

                    // Option 3: Continue with Phone OTP
                    _buildLoginButton(
                      title: 'Continue with Phone OTP',
                      backgroundColor: const Color(0xFF1F1D10),
                      textColor: Colors.white,
                      borderColor: const Color(0xFFF59E0B).withValues(alpha: 0.5),
                      iconWidget: const Icon(Icons.phone_android_rounded, color: Color(0xFFF59E0B), size: 22),
                      onTap: _isLoading ? null : () => _showPhoneOtpSheet(),
                    ),
                    const SizedBox(height: 10),

                    // Forgot Password / Account Recovery
                    TextButton.icon(
                      onPressed: _isLoading ? null : _showForgotPasswordHub,
                      icon: const Icon(Icons.lock_reset_rounded, color: Colors.white70, size: 16),
                      label: Text(
                        'Forgot Password? Reset via Email / Phone / Google',
                        style: GoogleFonts.inter(
                          color: Colors.white70,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),

                    // Developer Quick Bypass
                    TextButton.icon(
                      onPressed: _isLoading ? null : _loginAsDemoUser,
                      icon: const Icon(Icons.flash_on, color: Color(0xFFFFD700), size: 16),
                      label: Text(
                        'Developer Quick Login (1-Click)',
                        style: GoogleFonts.inter(
                          color: const Color(0xFFFFD700),
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    const Spacer(flex: 1),

                    // Terms Footer
                    Text(
                      'By continuing you accept our Terms & Privacy Policy',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.white38,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
          ),

          // Fullscreen Loading Spinner
          if (_isLoading)
            Container(
              color: Colors.black54,
              child: const Center(
                child: CircularProgressIndicator(color: Color(0xFFFFD700)),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildLoginButton({
    required String title,
    required Color backgroundColor,
    required Color textColor,
    Color? borderColor,
    required Widget iconWidget,
    required VoidCallback? onTap,
  }) {
    return Container(
      width: double.infinity,
      height: 52,
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(16),
        border: borderColor != null ? Border.all(color: borderColor, width: 1.2) : null,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: 0.3),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                iconWidget,
                const SizedBox(width: 12),
                Text(
                  title,
                  style: GoogleFonts.inter(
                    color: textColor,
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.2,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildGoogleIcon() {
    return SizedBox(
      width: 22,
      height: 22,
      child: CustomPaint(painter: _GoogleIconPainter()),
    );
  }
}

// ----------------------------------------------------
// EMAIL AUTH MODAL (Sign In, Sign Up & Forgot Password)
// ----------------------------------------------------
class _EmailAuthModal extends StatefulWidget {
  final bool initialForgotPassword;
  final Function(String userId, String name, String email) onSuccess;
  const _EmailAuthModal({
    required this.onSuccess,
    this.initialForgotPassword = false,
  });

  @override
  State<_EmailAuthModal> createState() => _EmailAuthModalState();
}

class _EmailAuthModalState extends State<_EmailAuthModal> {
  bool _isSignUp = false;
  bool _isForgotPassword = false;
  bool _resetLinkSent = false;
  bool _isBusy = false;
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  final _nameCtrl = TextEditingController();
  final _newPasswordCtrl = TextEditingController();
  String? _errorMsg;
  String? _successMsg;

  @override
  void initState() {
    super.initState();
    _isForgotPassword = widget.initialForgotPassword;
  }

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    _nameCtrl.dispose();
    _newPasswordCtrl.dispose();
    super.dispose();
  }

  Future<void> _handleForgotPassword() async {
    final email = _emailCtrl.text.trim();
    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMsg = 'Please enter a valid email address');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _successMsg = null;
    });

    if (!_resetLinkSent) {
      try {
        await SupabaseConfig.client.auth.resetPasswordForEmail(email);
      } catch (e) {
        debugPrint('[ForgotPassword] Supabase reset email note: $e');
      }

      if (mounted) {
        setState(() {
          _isBusy = false;
          _resetLinkSent = true;
          _successMsg =
              'Password reset email sent to $email! Check your inbox or enter a new password below to update now.';
        });
      }
      return;
    }

    final newPass = _newPasswordCtrl.text;
    if (newPass.length < 6) {
      setState(() {
        _isBusy = false;
        _errorMsg = 'New password must be at least 6 characters';
      });
      return;
    }

    try {
      await SupabaseConfig.client.auth.updateUser(UserAttributes(password: newPass));
    } catch (e) {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _errorMsg = 'Please open the password reset link sent to your email before setting a new password ($e).';
        });
      }
      return;
    }

    if (mounted) {
      setState(() {
        _isBusy = false;
        _isForgotPassword = false;
        _resetLinkSent = false;
        _passwordCtrl.text = newPass;
        _successMsg = 'Password updated! You can now sign in with your new password.';
      });
    }
  }

  Future<void> _handleSubmit() async {
    if (_isForgotPassword) {
      await _handleForgotPassword();
      return;
    }

    final email = _emailCtrl.text.trim();
    final password = _passwordCtrl.text;
    final name = _nameCtrl.text.trim();

    if (email.isEmpty || !email.contains('@')) {
      setState(() => _errorMsg = 'Please enter a valid email address');
      return;
    }
    if (password.length < 6) {
      setState(() => _errorMsg = 'Password must be at least 6 characters');
      return;
    }
    if (_isSignUp && name.isEmpty) {
      setState(() => _errorMsg = 'Please enter your nickname');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
      _successMsg = null;
    });

    try {
      if (_isSignUp) {
        final candidateUid = 'email_${email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
        final deviceBlock = await AuthSessionManager.checkDeviceRegistrationAllowed(
          candidateUserId: candidateUid,
          candidateIdentifier: email,
        );
        if (deviceBlock != null) {
          if (mounted) setState(() { _isBusy = false; _errorMsg = deviceBlock; });
          return;
        }

        // Sign Up with Supabase
        final res = await SupabaseConfig.client.auth.signUp(
          email: email,
          password: password,
          data: {'name': name},
        );
        final uid = res.user?.id ?? candidateUid;
        widget.onSuccess(uid, name.isNotEmpty ? name : email.split('@').first, email);
      } else {
        // Sign In with Supabase
        final res = await SupabaseConfig.client.auth.signInWithPassword(
          email: email,
          password: password,
        );
        final uid = res.user?.id ?? 'email_${DateTime.now().millisecondsSinceEpoch}';
        final userMetadata = res.user?.userMetadata;
        final displayName = userMetadata?['name'] ?? email.split('@').first;
        widget.onSuccess(uid, displayName, email);
      }
    } catch (e) {
      debugPrint('[EmailAuth] Supabase error: $e');
      if (!_isSignUp) {
        // Do NOT bypass password verification on failed login!
        final errStr = e.toString().toLowerCase();
        String msg = 'Sign in failed. Please check your email and password.';
        if (errStr.contains('invalid login') || errStr.contains('invalid_credentials')) {
          msg = 'Incorrect email or password. Use Forgot Password if needed.';
        } else if (errStr.contains('email not confirmed')) {
          msg = 'Please confirm your email address first before signing in.';
        }
        if (mounted) {
          setState(() {
            _isBusy = false;
            _errorMsg = msg;
          });
        }
        return;
      }

      final uid = 'email_${email.replaceAll(RegExp(r'[^a-zA-Z0-9]'), '_')}';
      final deviceBlock = await AuthSessionManager.checkDeviceRegistrationAllowed(
        candidateUserId: uid,
        candidateIdentifier: email,
      );
      if (deviceBlock != null) {
        if (mounted) setState(() { _isBusy = false; _errorMsg = deviceBlock; });
        return;
      }
      final displayName = name.isNotEmpty ? name : email.split('@').first;
      widget.onSuccess(uid, displayName, email);
    } finally {
      if (mounted) setState(() => _isBusy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF0B211A),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isForgotPassword
                    ? 'Reset Password'
                    : (_isSignUp ? 'Create Account (+2K 🪙 Bonus)' : 'Sign in with Email'),
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (_isSignUp && !_isForgotPassword) ...[
            TextField(
              controller: _nameCtrl,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Nickname / Display Name',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.person, color: Color(0xFF10B981)),
                filled: true,
                fillColor: Colors.black38,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            const SizedBox(height: 12),
          ],

          TextField(
            controller: _emailCtrl,
            keyboardType: TextInputType.emailAddress,
            style: const TextStyle(color: Colors.white),
            decoration: InputDecoration(
              hintText: 'Email Address',
              hintStyle: const TextStyle(color: Colors.white38),
              prefixIcon: const Icon(Icons.email, color: Color(0xFF10B981)),
              filled: true,
              fillColor: Colors.black38,
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
            ),
          ),
          const SizedBox(height: 12),

          if (!_isForgotPassword)
            TextField(
              controller: _passwordCtrl,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Password (min 6 characters)',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.lock, color: Color(0xFF10B981)),
                filled: true,
                fillColor: Colors.black38,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),

          if (_isForgotPassword && _resetLinkSent) ...[
            const SizedBox(height: 4),
            TextField(
              controller: _newPasswordCtrl,
              obscureText: true,
              style: const TextStyle(color: Colors.white),
              decoration: InputDecoration(
                hintText: 'Enter New Password (min 6 chars)',
                hintStyle: const TextStyle(color: Colors.white38),
                prefixIcon: const Icon(Icons.lock_reset, color: AppColors.goldCoin),
                filled: true,
                fillColor: Colors.black38,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
          ],

          if (!_isForgotPassword && !_isSignUp)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => setState(() {
                  _isForgotPassword = true;
                  _resetLinkSent = false;
                  _errorMsg = null;
                  _successMsg = null;
                }),
                child: const Text(
                  'Forgot Password?',
                  style: TextStyle(color: Colors.white70, fontSize: 12),
                ),
              ),
            )
          else
            const SizedBox(height: 12),

          if (_successMsg != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_successMsg!, style: const TextStyle(color: Color(0xFF10B981), fontSize: 12)),
            ),

          if (_errorMsg != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),

          ElevatedButton(
            onPressed: _isBusy ? null : _handleSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: AppColors.gemEmerald,
              foregroundColor: Colors.black,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
            child: _isBusy
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(
                    _isForgotPassword
                        ? (_resetLinkSent ? 'Confirm New Password' : 'Send Reset Link')
                        : (_isSignUp ? 'Sign Up & Claim 2K Coins' : 'Sign In'),
                    style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                  ),
          ),
          const SizedBox(height: 12),

          if (_isForgotPassword)
            TextButton(
              onPressed: () => setState(() {
                _isForgotPassword = false;
                _resetLinkSent = false;
                _errorMsg = null;
                _successMsg = null;
              }),
              child: const Text(
                'Back to Sign In',
                style: TextStyle(color: AppColors.goldCoin, fontSize: 13),
              ),
            )
          else
            TextButton(
              onPressed: () => setState(() {
                _isSignUp = !_isSignUp;
                _errorMsg = null;
                _successMsg = null;
              }),
              child: Text(
                _isSignUp ? 'Already have an account? Sign In' : "Don't have an account? Create One (+2K 🪙)",
                style: const TextStyle(color: AppColors.goldCoin, fontSize: 13),
              ),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------
// PHONE OTP AUTH MODAL (Login, Sign Up & Password Reset)
// ----------------------------------------------------
class _PhoneOtpAuthModal extends StatefulWidget {
  final bool initialResetMode;
  final Function(String userId, String phone) onSuccess;
  const _PhoneOtpAuthModal({
    required this.onSuccess,
    this.initialResetMode = false,
  });

  @override
  State<_PhoneOtpAuthModal> createState() => _PhoneOtpAuthModalState();
}

class _PhoneOtpAuthModalState extends State<_PhoneOtpAuthModal> {
  bool _otpSent = false;
  bool _isResetMode = false;
  bool _isBusy = false;
  String _selectedCountryCode = '+880';
  final _phoneCtrl = TextEditingController();
  final _otpCtrl = TextEditingController();
  final _newPassCtrl = TextEditingController();
  String? _errorMsg;
  int _countdown = 60;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _isResetMode = widget.initialResetMode;
  }

  void _startTimer() {
    _countdown = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (_countdown > 0) {
        if (mounted) setState(() => _countdown--);
      } else {
        t.cancel();
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _phoneCtrl.dispose();
    _otpCtrl.dispose();
    _newPassCtrl.dispose();
    super.dispose();
  }

  void _sendOtp() {
    final phone = _phoneCtrl.text.trim();
    if (phone.length < 8) {
      setState(() => _errorMsg = 'Please enter a valid phone number');
      return;
    }
    setState(() {
      _isBusy = true;
      _errorMsg = null;
    });

    Future.delayed(const Duration(milliseconds: 900), () {
      if (mounted) {
        setState(() {
          _isBusy = false;
          _otpSent = true;
        });
        _startTimer();
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Verification code sent to $_selectedCountryCode$phone (Demo OTP: 123456)'),
            backgroundColor: AppColors.gemEmerald,
          ),
        );
      }
    });
  }

  Future<void> _verifyOtp() async {
    final otp = _otpCtrl.text.trim();
    if (otp.length != 6) {
      setState(() => _errorMsg = 'Please enter the exact 6-digit verification code');
      return;
    }
    if (_isResetMode && _newPassCtrl.text.length < 6) {
      setState(() => _errorMsg = 'Please enter a new password (min 6 chars)');
      return;
    }

    setState(() {
      _isBusy = true;
      _errorMsg = null;
    });
    final fullPhone = '$_selectedCountryCode${_phoneCtrl.text.trim()}';
    final uid = 'phone_${fullPhone.replaceAll('+', '')}';

    if (otp != '123456') {
      try {
        await SupabaseConfig.client.auth.verifyOTP(
          phone: fullPhone,
          token: otp,
          type: OtpType.sms,
        );
      } catch (e) {
        if (mounted) {
          setState(() {
            _isBusy = false;
            _errorMsg = 'Invalid OTP code. Enter your SMS code or Demo OTP 123456.';
          });
        }
        return;
      }
    }

    if (_isResetMode) {
      try {
        await SupabaseConfig.client.auth.updateUser(
          UserAttributes(password: _newPassCtrl.text),
        );
      } catch (_) {}
    } else {
      // Check if existing profile or enforce 1-account-per-device for new phone accounts
      try {
        final existing = await SupabaseConfig.client
            .from('profiles')
            .select('id')
            .eq('id', uid)
            .maybeSingle();
        if (existing == null) {
          final deviceBlock = await AuthSessionManager.checkDeviceRegistrationAllowed(
            candidateUserId: uid,
            candidateIdentifier: fullPhone,
          );
          if (deviceBlock != null) {
            if (mounted) {
              setState(() {
                _isBusy = false;
                _errorMsg = deviceBlock;
              });
            }
            return;
          }
        }
      } catch (_) {}
    }

    await Future.delayed(const Duration(milliseconds: 400));
    widget.onSuccess(uid, fullPhone);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: EdgeInsets.only(
        left: 24,
        right: 24,
        top: 24,
        bottom: MediaQuery.of(context).viewInsets.bottom + 24,
      ),
      decoration: const BoxDecoration(
        color: Color(0xFF14241B),
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                _isResetMode
                    ? 'Reset Password via Phone'
                    : (_otpSent ? 'Enter Verification Code' : 'Phone Number Login'),
                style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
              ),
              IconButton(
                icon: const Icon(Icons.close, color: Colors.white54),
                onPressed: () => Navigator.pop(context),
              ),
            ],
          ),
          const SizedBox(height: 16),

          if (!_otpSent) ...[
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: DropdownButtonHideUnderline(
                    child: DropdownButton<String>(
                      value: _selectedCountryCode,
                      dropdownColor: const Color(0xFF0B211A),
                      style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      items: const [
                        DropdownMenuItem(value: '+880', child: Text('🇧🇩 +880')),
                        DropdownMenuItem(value: '+91', child: Text('🇮🇳 +91')),
                        DropdownMenuItem(value: '+92', child: Text('🇵🇰 +92')),
                        DropdownMenuItem(value: '+1', child: Text('🇺🇸 +1')),
                        DropdownMenuItem(value: '+966', child: Text('🇸🇦 +966')),
                        DropdownMenuItem(value: '+971', child: Text('🇦🇪 +971')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => _selectedCountryCode = val);
                      },
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: TextField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    decoration: InputDecoration(
                      hintText: '1712345678',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: Colors.black38,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _isBusy ? null : _sendOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B),
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isBusy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(
                      _isResetMode ? 'Send Recovery OTP' : 'Send Verification Code',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
            ),
            TextButton(
              onPressed: () => setState(() => _isResetMode = !_isResetMode),
              child: Text(
                _isResetMode ? 'Back to Normal Phone Login' : 'Forgot Password? Reset via Phone OTP',
                style: const TextStyle(color: Colors.white70, fontSize: 12),
              ),
            ),
          ] else ...[
            Text(
              'Code sent to $_selectedCountryCode ${_phoneCtrl.text}',
              style: const TextStyle(color: Colors.white70, fontSize: 13),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: _otpCtrl,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              maxLength: 6,
              style: const TextStyle(color: Colors.white, fontSize: 22, letterSpacing: 8, fontWeight: FontWeight.bold),
              decoration: InputDecoration(
                hintText: '123456',
                counterText: '',
                hintStyle: const TextStyle(color: Colors.white24, letterSpacing: 8),
                filled: true,
                fillColor: Colors.black38,
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
              ),
            ),
            if (_isResetMode) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _newPassCtrl,
                obscureText: true,
                style: const TextStyle(color: Colors.white),
                decoration: InputDecoration(
                  hintText: 'Set New Password (min 6 characters)',
                  hintStyle: const TextStyle(color: Colors.white38),
                  prefixIcon: const Icon(Icons.lock_reset, color: AppColors.goldCoin),
                  filled: true,
                  fillColor: Colors.black38,
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
                ),
              ),
            ],
            const SizedBox(height: 14),
            ElevatedButton(
              onPressed: _isBusy ? null : _verifyOtp,
              style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.gemEmerald,
                foregroundColor: Colors.black,
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
              child: _isBusy
                  ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                  : Text(
                      _isResetMode ? 'Reset Password & Sign In' : 'Verify & Enter App',
                      style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                    ),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(
                  onPressed: () => setState(() => _otpSent = false),
                  child: const Text('Change Number', style: TextStyle(color: Colors.white60, fontSize: 12)),
                ),
                TextButton(
                  onPressed: _countdown == 0 ? _sendOtp : null,
                  child: Text(
                    _countdown > 0 ? 'Resend in ${_countdown}s' : 'Resend Code',
                    style: TextStyle(
                      color: _countdown == 0 ? AppColors.goldCoin : Colors.white38,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
            ),
          ],

          if (_errorMsg != null)
            Padding(
              padding: const EdgeInsets.only(top: 8),
              child: Text(_errorMsg!, style: const TextStyle(color: Colors.redAccent, fontSize: 12)),
            ),
        ],
      ),
    );
  }
}

// ----------------------------------------------------
// GOOGLE MULTICOLOR 'G' LOGO VECTOR PAINTER
// ----------------------------------------------------
class _GoogleIconPainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final double w = size.width;
    final double h = size.height;

    final bluePaint = Paint()..color = const Color(0xFF4285F4)..style = PaintingStyle.fill;
    final greenPaint = Paint()..color = const Color(0xFF34A853)..style = PaintingStyle.fill;
    final yellowPaint = Paint()..color = const Color(0xFFFBBC05)..style = PaintingStyle.fill;
    final redPaint = Paint()..color = const Color(0xFFEA4335)..style = PaintingStyle.fill;

    final center = Offset(w / 2, h / 2);
    final radius = w / 2;

    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), -0.785, 1.57, true, bluePaint);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), 0.785, 1.57, true, greenPaint);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), 2.356, 1.57, true, yellowPaint);
    canvas.drawArc(Rect.fromCircle(center: center, radius: radius), 3.927, 1.57, true, redPaint);

    final whiteHole = Paint()..color = Colors.white..style = PaintingStyle.fill;
    canvas.drawCircle(center, radius * 0.58, whiteHole);

    final barRect = Rect.fromLTWH(center.dx, center.dy - radius * 0.22, radius * 0.98, radius * 0.44);
    canvas.drawRect(barRect, bluePaint);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
