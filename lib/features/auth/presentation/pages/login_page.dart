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
import '../../../../core/services/security_guard_service.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../navigation/presentation/pages/main_navigation_page.dart';
import '../../../profile/presentation/pages/invite_friends_page.dart';
import '../../../profile/presentation/pages/profile_setup_page.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';

/// Luxury Multi-Method Login Screen:
/// - Google Sign-In (Native OAuth & Web fallback)
/// - Email & Password Authentication (Sign In & Sign Up)
/// - Developer Quick Login Bypass
class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  bool _isLoading = false;
  bool _isNewRegistration = false;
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

    // Capture ?ref=CODE on Web if arriving via referral link
    _captureReferralCode();

    // Royal Chat Live initial location access prompt upon arriving at Login UI
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _checkAndPromptLocation();
    });
  }

  Future<void> _captureReferralCode() async {
    if (!kIsWeb) return;
    try {
      final ref = Uri.base.queryParameters['ref']?.trim();
      if (ref != null && ref.isNotEmpty) {
        final prefs = await SharedPreferences.getInstance();
        await prefs.setString('pending_referral_code', ref.toUpperCase());
      }
    } catch (e) {
      debugPrint('[LoginPage] Capture referral code note: $e');
    }
  }

  Future<void> _checkAndPromptLocation() async {
    await Future.delayed(const Duration(milliseconds: 600));
    if (!mounted) return;

    try {
      final prefs = await SharedPreferences.getInstance();
      final alreadyAsked = prefs.getBool('royalchat_location_prompted') ?? false;

      if (!alreadyAsked) {
        _showLocationAccessDialog();
      }
    } catch (e) {
      debugPrint('[LoginPage] Location check error: $e');
    }
  }

  Future<Map<String, String>> _requestLocationPermission() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool('royalchat_location_prompted', true);

      if (!kIsWeb) {
        final status = await Permission.location.request();
        debugPrint('[Permission] Location status: $status');
      }

      await prefs.setBool('location_granted', true);
      final region = await AuthSessionManager.detectAndSaveDeviceRegion();
      await prefs.setString('user_country', region['country'] ?? 'Global');
      await prefs.setString('user_country_flag', region['flag'] ?? '🌍');
      return region;
    } catch (e) {
      debugPrint('[Permission] Error requesting location: $e');
      return {'country': 'Global', 'flag': '🌍'};
    }
  }

  void _showLocationAccessDialog() {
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
                'Share Your Live Location',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 19,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 10),

              // Clean description without country name or flag
              const Text(
                'Share your live location to discover active nearby party voice rooms and get friend suggestions near you.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 13,
                  height: 1.45,
                ),
              ),
              const SizedBox(height: 22),

              // Primary "Allow" button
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
                          content: Text('📍 Live location enabled — nearby rooms & friends unlocked!'),
                          backgroundColor: AppColors.gemEmerald,
                          duration: Duration(seconds: 2),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.my_location_rounded, size: 20),
                  label: const Text(
                    'Allow',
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

              // "Not Now" button
              TextButton(
                onPressed: () async {
                  final prefs = await SharedPreferences.getInstance();
                  await prefs.setBool('royalchat_location_prompted', true);
                  if (dlgContext.mounted) {
                    Navigator.pop(dlgContext);
                  }
                },
                child: const Text(
                  'Not Now',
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

  // --- INSTANT START WITHOUT PRIOR VERIFICATION ---
  Future<void> _startWithoutVerification() async {
    setState(() => _isLoading = true);
    try {
      final quickUid = await AuthSessionManager.getOrCreateQuickStartUserId();
      final existingName = AuthSessionManager.currentUserName ?? '';
      final displayName =
          existingName.isNotEmpty ? existingName : 'Royal Player';

      final allowed = await _syncUserProfile(
        userId: quickUid,
        nickname: displayName,
        email: '',
        avatarUrl: AuthSessionManager.currentUserAvatar ?? '',
        authMethod: 'quick_start',
      );
      if (!allowed) {
        if (mounted) setState(() => _isLoading = false);
        return;
      }

      await AuthSessionManager.saveSession(
        userId: quickUid,
        name: displayName,
        email: '',
        avatarUrl: AuthSessionManager.currentUserAvatar ?? '',
      );
      await AuthSessionManager.restoreVerificationStatus(quickUid);

      if (mounted) {
        context.read<ProfileBloc>().add(LoadUserProfileEvent());
        _navigateToHome();
      }
    } catch (e) {
      debugPrint('[QuickStart] Error: $e');
      if (mounted) {
        setState(() => _isLoading = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Unable to start right now: $e'),
            backgroundColor: Colors.redAccent,
          ),
        );
      }
    }
  }

  // --- DEMO / BYPASS LOGIN ---
  Future<void> _loginAsDemoUser() async {
    setState(() => _isLoading = true);
    try {
      const String demoId = 'developer_demo_user';
      const String demoName = 'Shihab & Partner';
      const String demoEmail = 'dev@royalchatlive.com';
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
      await AuthSessionManager.setAccountVerified(
        method: 'google',
        contact: email,
        userId: finalUserId,
      );
      await InviteFriendsPage.tryApplyPendingReferralIfVerified(
        userId: finalUserId,
        nickname: displayName,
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
          await AuthSessionManager.setAccountVerified(
            method: 'email',
            contact: email,
            userId: userId,
          );
          await InviteFriendsPage.tryApplyPendingReferralIfVerified(
            userId: userId,
            nickname: name,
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
      // Security precheck: Disposable email, Emulator/Root, IP/VPN/Proxy
      if (userId != 'developer_demo_user') {
        final secCheck = await SecurityGuardService.precheckAction(
          action: 'register',
          userId: userId,
          email: email,
        );
        if (!secCheck.allowed) {
          if (mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(
                  '⛔ ${secCheck.reason ?? 'Registration blocked by security policy.'}',
                ),
                backgroundColor: Colors.redAccent,
                duration: const Duration(seconds: 5),
              ),
            );
          }
          return false;
        }
      }

      // Enforce strictly 1 account per device (blocks switching to or creating a different account)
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

      final existing = await SupabaseConfig.client
          .from('profiles')
          .select()
          .eq('id', userId)
          .maybeSingle();

      if (existing == null) {
        _isNewRegistration = true;

        // Lifetime 1-time 2,000 coins signup bonus
        final claimed = await AuthSessionManager.claimOneTimeSignupBonus(userId);
        final double welcomeCoins = claimed ? 2000.0 : 0.0;

        await SupabaseConfig.client.from('profiles').insert({
          'id': userId,
          'nickname': nickname,
          'avatar_url': avatarUrl,
          'country': AuthSessionManager.currentUserCountry ?? 'Global',
          'country_flag': AuthSessionManager.currentUserCountryFlag ?? '🌍',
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
        await AuthSessionManager.markDeviceRegistered(
          userId: userId,
          authMethod: authMethod,
          hint: email,
        );
      }
      return true;
    } catch (e) {
      debugPrint('[LoginPage] Profile sync error: $e');
      return true;
    }
  }

  void _navigateToHome() {
    if (!mounted) return;
    final needsOnboarding =
        _isNewRegistration || !AuthSessionManager.isProfileSetupCompleted;
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        transitionDuration: const Duration(milliseconds: 600),
        pageBuilder: (_, __, ___) => needsOnboarding
            ? const ProfileSetupPage()
            : const MainNavigationPage(),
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

                    // Primary Instant "Start" Button (No prior verification required)
                    _buildStartButton(),
                    const SizedBox(height: 8),
                    Text(
                      'Start instantly without Google, Email, or Phone verification',
                      textAlign: TextAlign.center,
                      style: GoogleFonts.inter(
                        fontSize: 11,
                        color: Colors.white54,
                      ),
                    ),
                    const SizedBox(height: 22),

                    // Divider "Or verify & sign in"
                    Row(
                      children: [
                        Expanded(
                          child: Divider(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 12),
                          child: Text(
                            'Or sign in with',
                            style: GoogleFonts.inter(
                              color: Colors.white54,
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Expanded(
                          child: Divider(
                            color: Colors.white.withValues(alpha: 0.14),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Circular Social Sign-In Options (Google & Email)
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        _buildSocialCircleButton(
                          label: 'Google',
                          backgroundColor: Colors.white,
                          iconWidget: _buildGoogleIcon(),
                          onTap: _isLoading ? null : _signInWithGoogle,
                        ),
                        const SizedBox(width: 28),
                        _buildSocialCircleButton(
                          label: 'Email',
                          backgroundColor: const Color(0xFF0E2E23),
                          borderColor: const Color(0xFF10B981).withValues(alpha: 0.55),
                          iconWidget: const Icon(
                            Icons.email_rounded,
                            color: Color(0xFF10B981),
                            size: 24,
                          ),
                          onTap: _isLoading ? null : _showEmailLoginSheet,
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),

                    // Forgot Password / Account Recovery
                    TextButton.icon(
                      onPressed: _isLoading ? null : _showForgotPasswordHub,
                      icon: const Icon(Icons.lock_reset_rounded, color: Colors.white70, size: 16),
                      label: Text(
                        'Forgot Password? Reset via Email / Google',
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

  Widget _buildStartButton() {
    final hasLatest = AuthSessionManager.hasLatestDeviceAccount;
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Container(
          width: double.infinity,
          height: 54,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              colors: [Color(0xFF10B981), Color(0xFF059669)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(28),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF10B981).withValues(alpha: 0.38),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(28),
              onTap: _isLoading ? null : _startWithoutVerification,
              child: Center(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(
                      Icons.play_arrow_rounded,
                      color: Colors.black,
                      size: 24,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Start',
                      style: GoogleFonts.inter(
                        color: Colors.black,
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.4,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        if (hasLatest)
          Positioned(
            top: -10,
            right: 14,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
              decoration: BoxDecoration(
                color: const Color(0xFFFBBF24),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.25),
                    blurRadius: 6,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                'Latest Login',
                style: GoogleFonts.inter(
                  color: Colors.black,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
      ],
    );
  }

  Widget _buildSocialCircleButton({
    required String label,
    required Color backgroundColor,
    Color? borderColor,
    required Widget iconWidget,
    required VoidCallback? onTap,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 50,
          height: 50,
          decoration: BoxDecoration(
            color: backgroundColor,
            shape: BoxShape.circle,
            border: borderColor != null
                ? Border.all(color: borderColor, width: 1.4)
                : null,
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              onTap: onTap,
              child: Center(child: iconWidget),
            ),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          label,
          style: GoogleFonts.inter(
            color: Colors.white70,
            fontSize: 11,
            fontWeight: FontWeight.w600,
          ),
        ),
      ],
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
    if (SecurityGuardService.isDisposableEmail(email)) {
      setState(() => _errorMsg =
          'Temporary or disposable email addresses are not allowed. Please use a permanent email.');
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
    if (SecurityGuardService.isDisposableEmail(email)) {
      setState(() => _errorMsg =
          'Temporary or disposable email addresses are not allowed. Please use a permanent email.');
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
