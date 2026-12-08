import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/services/security_guard_service.dart';
import '../../../../core/widgets/gemgala_background.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_state.dart';
import '../widgets/account_verification_sheet.dart';

class ReferralApplyResult {
  final bool ok;
  final String message;
  final bool permanentFailure;

  const ReferralApplyResult({
    required this.ok,
    required this.message,
    this.permanentFailure = false,
  });
}

class _ReferralClaimRecord {
  final String referredUserId;
  final String referredName;
  final int rewardDiamonds;
  final DateTime claimedAt;

  const _ReferralClaimRecord({
    required this.referredUserId,
    required this.referredName,
    required this.rewardDiamonds,
    required this.claimedAt,
  });

  Map<String, dynamic> toJson() => {
        'referred_user_id': referredUserId,
        'referred_name': referredName,
        'reward_diamonds': rewardDiamonds,
        'claimed_at': claimedAt.toIso8601String(),
      };

  factory _ReferralClaimRecord.fromJson(Map<String, dynamic> json) {
    return _ReferralClaimRecord(
      referredUserId: json['referred_user_id']?.toString() ?? '',
      referredName: json['referred_name']?.toString() ?? 'Verified Friend',
      rewardDiamonds: (json['reward_diamonds'] as num?)?.toInt() ?? 10000,
      claimedAt: DateTime.tryParse(json['claimed_at']?.toString() ?? '') ??
          DateTime.now(),
    );
  }
}

class InviteFriendsPage extends StatefulWidget {
  const InviteFriendsPage({super.key});

  static const String pendingReferralPrefsKey = 'pending_referral_code';
  static const int referralRewardDiamonds = 10000;
  static const double referralRewardUsd = 1.00;

  /// Generates a deterministic 8-character uppercase alphanumeric ID from [userId]
  /// using safe 30-bit arithmetic (identical on Flutter Web & Mobile).
  static String shortIdForUser(String userId) {
    if (userId.isEmpty) return 'GUEST000';
    int h1 = 5381;
    int h2 = 2166136261 & 0x3fffffff;
    for (int i = 0; i < userId.length; i++) {
      final c = userId.codeUnitAt(i);
      h1 = ((h1 * 33) ^ c) & 0x3fffffff;
      h2 = ((h2 * 131) + c) & 0x3fffffff;
    }
    final p1 = h1.toRadixString(36).toUpperCase().padLeft(4, '0');
    final p2 = h2.toRadixString(36).toUpperCase().padLeft(4, '0');
    return '${p1.substring(p1.length - 4)}${p2.substring(p2.length - 4)}';
  }

  static String referralCodeForUser(String userId) {
    return 'RC-${shortIdForUser(userId)}';
  }

  static String referralLinkForCode(String code) {
    if (kIsWeb) {
      return '${Uri.base.origin}/?ref=$code';
    }
    return 'https://royalchat.live/invite?ref=$code';
  }

  /// Ensures this user's referral code -> userId mapping exists in Supabase `system_messages`.
  static Future<void> ensureReferralCodeRegistered({
    required String userId,
    required String nickname,
  }) async {
    if (userId.isEmpty) return;
    final code = referralCodeForUser(userId);
    try {
      final prefs = await SharedPreferences.getInstance();
      final cacheKey = 'referral_code_registered_$userId';
      if (prefs.getString(cacheKey) == code) return;

      final existing = await SupabaseConfig.client
          .from('system_messages')
          .select('id')
          .eq('type', 'referral_code')
          .eq('title', code)
          .limit(1)
          .maybeSingle();

      if (existing == null) {
        await SupabaseConfig.client.from('system_messages').insert({
          'title': code,
          'type': 'referral_code',
          'content': jsonEncode({
            'code': code,
            'user_id': userId,
            'nickname': nickname,
            'created_at': DateTime.now().toIso8601String(),
          }),
          'is_read': true,
        });
      }
      await prefs.setString(cacheKey, code);
    } catch (e) {
      debugPrint('[InviteFriends] ensureReferralCodeRegistered note: $e');
    }
  }

  /// Automatically applies a stored `pending_referral_code` once the user is verified.
  static Future<ReferralApplyResult?> tryApplyPendingReferralIfVerified({
    required String userId,
    String nickname = '',
  }) async {
    if (userId.isEmpty || !AuthSessionManager.isAccountVerified) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final pending = prefs.getString(pendingReferralPrefsKey)?.trim() ?? '';
      if (pending.isEmpty) return null;

      if (prefs.getBool('referral_redeemed_$userId') == true) {
        await prefs.remove(pendingReferralPrefsKey);
        return null;
      }

      final result = await applyReferralCode(
        rawCode: pending,
        currentUserId: userId,
        currentUserName: nickname,
      );

      if (result.ok || result.permanentFailure) {
        await prefs.remove(pendingReferralPrefsKey);
      }
      return result;
    } catch (e) {
      debugPrint('[InviteFriends] tryApplyPendingReferralIfVerified note: $e');
      return null;
    }
  }

  /// Validates and applies a friend's referral code once (for verified accounts),
  /// crediting the referrer 10,000 Diamonds ($1.00 USD).
  static Future<ReferralApplyResult> applyReferralCode({
    required String rawCode,
    required String currentUserId,
    String currentUserName = '',
  }) async {
    final cleaned = rawCode.trim().toUpperCase();
    if (cleaned.isEmpty) {
      return const ReferralApplyResult(
        ok: false,
        message: 'Please enter a valid referral code.',
      );
    }

    if (currentUserId.isEmpty) {
      return const ReferralApplyResult(
        ok: false,
        message: 'Please sign in first to apply a referral code.',
      );
    }

    if (!AuthSessionManager.isAccountVerified) {
      return const ReferralApplyResult(
        ok: false,
        message:
            'Please verify your Google, Email, or Phone account before applying a referral code.',
      );
    }

    final normalizedCode =
        cleaned.startsWith('RC-') ? cleaned : 'RC-$cleaned';
    final myCode = referralCodeForUser(currentUserId);
    if (normalizedCode == myCode) {
      return const ReferralApplyResult(
        ok: false,
        message: 'You cannot apply your own referral code.',
        permanentFailure: true,
      );
    }

    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool('referral_redeemed_$currentUserId') == true) {
      return const ReferralApplyResult(
        ok: false,
        message: 'You have already redeemed a referral code on this account.',
        permanentFailure: true,
      );
    }

    // Remote duplicate redemption check in Supabase system_messages
    try {
      final alreadyRemote = await SupabaseConfig.client
          .from('system_messages')
          .select('id')
          .eq('type', 'referral_claim')
          .ilike('content', '%"referred_user_id":"$currentUserId"%')
          .limit(1)
          .maybeSingle();

      if (alreadyRemote != null) {
        await prefs.setBool('referral_redeemed_$currentUserId', true);
        await prefs.remove(pendingReferralPrefsKey);
        return const ReferralApplyResult(
          ok: false,
          message: 'You have already redeemed a referral code on this account.',
          permanentFailure: true,
        );
      }
    } catch (e) {
      debugPrint('[InviteFriends] Remote duplicate check note: $e');
    }

    // Resolve normalizedCode -> referrerUserId
    String referrerUserId = '';
    String referrerName = 'Your Friend';
    try {
      final codeRow = await SupabaseConfig.client
          .from('system_messages')
          .select('content')
          .eq('type', 'referral_code')
          .eq('title', normalizedCode)
          .limit(1)
          .maybeSingle();

      if (codeRow != null && codeRow['content'] != null) {
        final decoded = jsonDecode(codeRow['content'].toString());
        if (decoded is Map<String, dynamic>) {
          referrerUserId = decoded['user_id']?.toString() ?? '';
          final nick = decoded['nickname']?.toString() ?? '';
          if (nick.isNotEmpty) referrerName = nick;
        }
      }

      if (referrerUserId.isEmpty) {
        final profiles = await SupabaseConfig.client
            .from('profiles')
            .select('id, nickname, is_banned')
            .limit(500);
        for (final row in (profiles as List)) {
          final id = row['id']?.toString() ?? '';
          if (id.isEmpty) continue;
          if (referralCodeForUser(id) == normalizedCode ||
              id.toUpperCase() == cleaned) {
            referrerUserId = id;
            final nick = row['nickname']?.toString() ?? '';
            if (nick.isNotEmpty) referrerName = nick;
            break;
          }
        }
      }
    } catch (e) {
      debugPrint('[InviteFriends] Referral lookup error: $e');
      return const ReferralApplyResult(
        ok: false,
        message: 'Unable to verify referral code right now. Please try again.',
      );
    }

    if (referrerUserId.isEmpty) {
      return ReferralApplyResult(
        ok: false,
        message: 'Referral code "$normalizedCode" was not found.',
      );
    }

    if (referrerUserId == currentUserId) {
      return const ReferralApplyResult(
        ok: false,
        message: 'You cannot apply your own referral code.',
        permanentFailure: true,
      );
    }

    // Verify referrer profile exists & is active
    Map<String, dynamic>? referrerProfile;
    try {
      referrerProfile = await SupabaseConfig.client
          .from('profiles')
          .select('id, nickname, gem_balance, is_banned')
          .eq('id', referrerUserId)
          .maybeSingle();
    } catch (e) {
      debugPrint('[InviteFriends] Referrer profile fetch note: $e');
    }

    if (referrerProfile == null) {
      return const ReferralApplyResult(
        ok: false,
        message: 'Referrer account could not be found.',
      );
    }
    if (referrerProfile['is_banned'] == true) {
      return const ReferralApplyResult(
        ok: false,
        message: 'This referral code is no longer active.',
        permanentFailure: true,
      );
    }
    final resolvedNick = referrerProfile['nickname']?.toString() ?? '';
    if (resolvedNick.isNotEmpty) referrerName = resolvedNick;

    // Server-verified & rate-limited 10,000 Diamond ($1.00) credit to referrer
    final claimRes = await SecurityGuardService.claimRewardServerVerified(
      actionType: 'referral_bonus',
      userId: referrerUserId,
      amount: referralRewardDiamonds.toDouble(),
      currency: 'gem',
      description: 'Referral Bonus ($normalizedCode) from $currentUserId',
    );

    if (!claimRes.ok) {
      return ReferralApplyResult(
        ok: false,
        message: claimRes.blockedReason ??
            'Referral reward blocked by security policy.',
      );
    }

    // Standalone / offline fallback if server endpoint was unreachable
    if (!claimRes.verifiedByServer) {
      try {
        final currentGems =
            (referrerProfile['gem_balance'] as num?)?.toDouble() ?? 0.0;
        await SupabaseConfig.client
            .from('profiles')
            .update({'gem_balance': currentGems + referralRewardDiamonds})
            .eq('id', referrerUserId);
      } catch (e) {
        debugPrint('[InviteFriends] Fallback gem update error: $e');
        return const ReferralApplyResult(
          ok: false,
          message: 'Failed to credit referral reward. Please try again.',
        );
      }
    }

    // Record referral_claim ledger entry in Supabase system_messages
    final claimRecord = _ReferralClaimRecord(
      referredUserId: currentUserId,
      referredName: currentUserName.isNotEmpty ? currentUserName : 'Verified Friend',
      rewardDiamonds: referralRewardDiamonds,
      claimedAt: DateTime.now(),
    );

    try {
      await SupabaseConfig.client.from('system_messages').insert({
        'title': referrerUserId,
        'type': 'referral_claim',
        'content': jsonEncode({
          'referrer_user_id': referrerUserId,
          'referrer_name': referrerName,
          'referrer_code': normalizedCode,
          ...claimRecord.toJson(),
          'reward_usd': referralRewardUsd,
        }),
        'is_read': true,
      });
    } catch (e) {
      debugPrint('[InviteFriends] system_messages referral_claim note: $e');
    }

    await prefs.setBool('referral_redeemed_$currentUserId', true);
    await prefs.setString('redeemed_referral_code_$currentUserId', normalizedCode);
    await prefs.remove(pendingReferralPrefsKey);

    return ReferralApplyResult(
      ok: true,
      message:
          '🎉 Referral code applied! $referrerName earned 10,000 💎 (\$1.00 USD).',
    );
  }

  @override
  State<InviteFriendsPage> createState() => _InviteFriendsPageState();
}

class _InviteFriendsPageState extends State<InviteFriendsPage> {
  final TextEditingController _codeController = TextEditingController();
  bool _isLoadingStats = true;
  bool _isApplyingCode = false;
  bool _alreadyRedeemed = false;
  String? _redeemedCode;
  List<_ReferralClaimRecord> _claims = const [];

  @override
  void initState() {
    super.initState();
    _initReferralData();
  }

  @override
  void dispose() {
    _codeController.dispose();
    super.dispose();
  }

  String _resolveUserId() {
    final blocUid = context.read<ProfileBloc>().state.profile.userId;
    final authUid = AuthSessionManager.currentUserId ?? '';
    return authUid.isNotEmpty ? authUid : blocUid;
  }

  Future<void> _initReferralData() async {
    final userId = _resolveUserId();
    final nickname = context.read<ProfileBloc>().state.profile.nickname;

    await InviteFriendsPage.ensureReferralCodeRegistered(
      userId: userId,
      nickname: nickname,
    );

    final prefs = await SharedPreferences.getInstance();
    bool redeemed = prefs.getBool('referral_redeemed_$userId') ?? false;
    String? redeemedCode = prefs.getString('redeemed_referral_code_$userId');
    final pendingCode =
        prefs.getString(InviteFriendsPage.pendingReferralPrefsKey) ?? '';

    if (pendingCode.isNotEmpty && _codeController.text.isEmpty) {
      _codeController.text = pendingCode;
    }

    // Load referral stats from SharedPreferences cache first
    final cachedList = _loadCachedClaims(prefs, userId);
    if (mounted) {
      setState(() {
        _alreadyRedeemed = redeemed;
        _redeemedCode = redeemedCode;
        _claims = cachedList;
      });
    }

    // Fetch live referral_claim records from Supabase system_messages
    try {
      final rows = await SupabaseConfig.client
          .from('system_messages')
          .select('content, created_at')
          .eq('type', 'referral_claim')
          .eq('title', userId)
          .order('created_at', ascending: false);

      final Map<String, _ReferralClaimRecord> dedup = {};
      for (final row in (rows as List)) {
        try {
          final contentStr = row['content']?.toString() ?? '';
          if (contentStr.isEmpty) continue;
          final map = jsonDecode(contentStr) as Map<String, dynamic>;
          final record = _ReferralClaimRecord.fromJson(map);
          if (record.referredUserId.isNotEmpty &&
              !dedup.containsKey(record.referredUserId)) {
            dedup[record.referredUserId] = record;
          }
        } catch (_) {}
      }

      if (dedup.isNotEmpty) {
        final remoteClaims = dedup.values.toList()
          ..sort((a, b) => b.claimedAt.compareTo(a.claimedAt));
        await _saveCachedClaims(prefs, userId, remoteClaims);
        if (mounted) {
          setState(() {
            _claims = remoteClaims;
          });
        }
      }

      // Check if current user already redeemed remotely
      if (!redeemed && userId.isNotEmpty) {
        final redeemedRow = await SupabaseConfig.client
            .from('system_messages')
            .select('content')
            .eq('type', 'referral_claim')
            .ilike('content', '%"referred_user_id":"$userId"%')
            .limit(1)
            .maybeSingle();

        if (redeemedRow != null && redeemedRow['content'] != null) {
          redeemed = true;
          try {
            final parsed =
                jsonDecode(redeemedRow['content'].toString()) as Map<String, dynamic>;
            redeemedCode = parsed['referrer_code']?.toString();
          } catch (_) {}
          await prefs.setBool('referral_redeemed_$userId', true);
          if (redeemedCode != null && redeemedCode.isNotEmpty) {
            await prefs.setString('redeemed_referral_code_$userId', redeemedCode);
          }
          if (mounted) {
            setState(() {
              _alreadyRedeemed = true;
              _redeemedCode = redeemedCode;
            });
          }
        }
      }
    } catch (e) {
      debugPrint('[InviteFriends] Load stats note: $e');
    }

    if (mounted) {
      setState(() => _isLoadingStats = false);
    }

    // Auto-apply pending ?ref= code once verified
    if (!redeemed &&
        pendingCode.isNotEmpty &&
        AuthSessionManager.isAccountVerified &&
        mounted) {
      final res = await InviteFriendsPage.tryApplyPendingReferralIfVerified(
        userId: userId,
        nickname: nickname,
      );
      if (res != null && mounted) {
        setState(() {
          if (res.ok || res.permanentFailure) {
            _alreadyRedeemed = true;
            _redeemedCode = pendingCode;
          }
        });
        _showSnack(res.message, isError: !res.ok);
      }
    }
  }

  List<_ReferralClaimRecord> _loadCachedClaims(
    SharedPreferences prefs,
    String userId,
  ) {
    final raw = prefs.getStringList('referral_stats_$userId') ?? const [];
    final list = <_ReferralClaimRecord>[];
    for (final item in raw) {
      try {
        final map = jsonDecode(item) as Map<String, dynamic>;
        list.add(_ReferralClaimRecord.fromJson(map));
      } catch (_) {}
    }
    return list;
  }

  Future<void> _saveCachedClaims(
    SharedPreferences prefs,
    String userId,
    List<_ReferralClaimRecord> records,
  ) async {
    await prefs.setStringList(
      'referral_stats_$userId',
      records.map((r) => jsonEncode(r.toJson())).toList(),
    );
  }

  void _showSnack(String msg, {bool isError = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: isError ? Colors.redAccent : AppColors.gemEmerald,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _copyText(String text, String label) async {
    await Clipboard.setData(ClipboardData(text: text));
    _showSnack('$label copied to clipboard!');
  }

  Future<void> _shareInvite(String code, String link) async {
    final message =
        'Join me on Royal Chat Live! Verify your account and use my referral code $code (or tap $link) so we grow our Royal squad. Refer verified friends & earn \$1.00 USD (10,000 💎 Diamonds)!';
    await Clipboard.setData(ClipboardData(text: message));
    _showSnack('Invite message & referral link copied! Paste anywhere to share.');
  }

  Future<void> _handleApplyCode() async {
    if (_isApplyingCode || _alreadyRedeemed) return;

    final raw = _codeController.text.trim();
    if (raw.isEmpty) {
      _showSnack('Please enter your friend\'s referral code.', isError: true);
      return;
    }

    if (!AuthSessionManager.isAccountVerified) {
      _showSnack(
        'Verify your Google, Email, or Phone account to redeem a referral code.',
        isError: true,
      );
      final verified = await AccountVerificationSheet.show(context);
      if (!verified || !mounted) return;
    }

    setState(() => _isApplyingCode = true);
    final userId = _resolveUserId();
    final nickname = context.read<ProfileBloc>().state.profile.nickname;

    final res = await InviteFriendsPage.applyReferralCode(
      rawCode: raw,
      currentUserId: userId,
      currentUserName: nickname,
    );

    if (!mounted) return;
    setState(() {
      _isApplyingCode = false;
      if (res.ok || res.permanentFailure) {
        _alreadyRedeemed = true;
        _redeemedCode = raw.toUpperCase();
      }
    });

    _showSnack(res.message, isError: !res.ok);
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final userId = AuthSessionManager.currentUserId?.isNotEmpty == true
            ? AuthSessionManager.currentUserId!
            : state.profile.userId;
        final myCode = InviteFriendsPage.referralCodeForUser(userId);
        final myLink = InviteFriendsPage.referralLinkForCode(myCode);

        final friendsInvited = _claims.length;
        final diamondsEarned = _claims.fold<int>(
          0,
          (sum, c) => sum + c.rewardDiamonds,
        );
        final usdEarned =
            CurrencyConstants.diamondsToUsd(diamondsEarned.toDouble());

        return Scaffold(
          backgroundColor: AppColors.bgDarkGreen,
          body: GemgalaBackground(
            child: Column(
              children: [
                _buildHeader(context),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: _initReferralData,
                    color: AppColors.goldCoin,
                    child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
                      children: [
                        _buildHeroBanner(),
                        const SizedBox(height: 16),
                        _buildStatsRow(
                          friendsInvited: friendsInvited,
                          diamondsEarned: diamondsEarned,
                          usdEarned: usdEarned,
                        ),
                        const SizedBox(height: 16),
                        _buildShareCard(myCode, myLink),
                        const SizedBox(height: 16),
                        _buildRedeemCard(),
                        const SizedBox(height: 16),
                        _buildInvitedHistoryCard(),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildHeader(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(
              Icons.arrow_back_ios_new_rounded,
              color: Colors.white,
              size: 20,
            ),
            onPressed: () => Navigator.pop(context),
          ),
          const SizedBox(width: 4),
          const Text(
            'Invite Friends',
            style: TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: AppColors.gemEmerald.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.gemEmerald.withValues(alpha: 0.5),
              ),
            ),
            child: const Text(
              '\$1.00 / Friend',
              style: TextStyle(
                color: AppColors.gemCyan,
                fontSize: 11,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeroBanner() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF0E4D3A), Color(0xFF072B20)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(22),
        border: Border.all(
          color: AppColors.goldCoin.withValues(alpha: 0.45),
          width: 1.2,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.gemEmerald.withValues(alpha: 0.22),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  color: AppColors.goldCoin.withValues(alpha: 0.16),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.goldCoin.withValues(alpha: 0.5),
                  ),
                ),
                child: const Center(
                  child: Text('💎', style: TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 12),
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Refer a verified friend & earn \$1.00 USD (10,000 💎 Diamonds)!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w800,
                        height: 1.3,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Withdrawable Diamonds credited instantly when your invited friend verifies & applies your code.',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11.5,
                        height: 1.35,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStatsRow({
    required int friendsInvited,
    required int diamondsEarned,
    required double usdEarned,
  }) {
    return Row(
      children: [
        Expanded(
          child: _statBox(
            label: 'Friends Invited',
            value: _isLoadingStats ? '...' : '$friendsInvited',
            icon: '👥',
            accent: AppColors.gemCyan,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statBox(
            label: 'Diamonds Earned',
            value: _isLoadingStats ? '...' : '$diamondsEarned 💎',
            icon: '💎',
            accent: AppColors.goldCoin,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _statBox(
            label: 'USD Value',
            value: _isLoadingStats ? '...' : '\$${usdEarned.toStringAsFixed(2)}',
            icon: '💵',
            accent: AppColors.gemEmerald,
          ),
        ),
      ],
    );
  }

  Widget _statBox({
    required String label,
    required String value,
    required String icon,
    required Color accent,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      decoration: BoxDecoration(
        color: const Color(0xFF0A2B20),
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: accent.withValues(alpha: 0.3)),
      ),
      child: Column(
        children: [
          Text(icon, style: const TextStyle(fontSize: 18)),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: TextStyle(
                color: accent,
                fontSize: 15,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 10.5,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildShareCard(String code, String link) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A2B20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Your Referral Code & Invite Link',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 12),

          // Referral Code Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: const Color(0xFF041812),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(
                color: AppColors.goldCoin.withValues(alpha: 0.45),
              ),
            ),
            child: Row(
              children: [
                const Text(
                  'CODE',
                  style: TextStyle(
                    color: Colors.white54,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 1.1,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: SelectableText(
                    code,
                    style: const TextStyle(
                      color: AppColors.goldCoin,
                      fontSize: 17,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 1.2,
                    ),
                  ),
                ),
                TextButton.icon(
                  onPressed: () => _copyText(code, 'Referral Code'),
                  icon: const Icon(
                    Icons.copy_rounded,
                    size: 16,
                    color: AppColors.gemCyan,
                  ),
                  label: const Text(
                    'Copy Code',
                    style: TextStyle(
                      color: AppColors.gemCyan,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Referral Link Box
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: const Color(0xFF041812),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.link_rounded,
                  color: AppColors.gemEmerald,
                  size: 18,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: SelectableText(
                    link,
                    maxLines: 2,
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 11.5,
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Action buttons: Copy Link & Share Invite
          Row(
            children: [
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: () => _copyText(link, 'Referral Link'),
                  icon: const Icon(Icons.copy_all_rounded, size: 18),
                  label: const Text(
                    'Copy Link',
                    style: TextStyle(fontWeight: FontWeight.bold, fontSize: 13),
                  ),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppColors.gemCyan,
                    side: const BorderSide(color: AppColors.gemCyan),
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: () => _shareInvite(code, link),
                  icon: const Icon(Icons.share_rounded, size: 18),
                  label: const Text(
                    'Share Invite',
                    style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.gemEmerald,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildRedeemCard() {
    final isVerified = AuthSessionManager.isAccountVerified;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A2B20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.card_giftcard_rounded, color: AppColors.goldCoin, size: 20),
              SizedBox(width: 8),
              Text(
                'Have a Friend\'s Referral Code?',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            _alreadyRedeemed
                ? 'You already redeemed${_redeemedCode != null && _redeemedCode!.isNotEmpty ? " ($_redeemedCode)" : " a referral code"} on this account.'
                : 'Enter your inviter\'s code once after verifying your account to credit them 10,000 💎 (\$1.00 USD).',
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 12,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          if (!_alreadyRedeemed) ...[
            if (!isVerified)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF59E0B).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withValues(alpha: 0.45),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.verified_user_outlined,
                        color: Color(0xFFFBBF24), size: 16),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'Verification required: Google, Email, or Phone verification unlocks referral redemption.',
                        style: TextStyle(color: Color(0xFFFDE68A), fontSize: 11),
                      ),
                    ),
                  ],
                ),
              ),
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _codeController,
                    textCapitalization: TextCapitalization.characters,
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 1.0,
                    ),
                    decoration: InputDecoration(
                      hintText: 'e.g. RC-1A2B3C4D',
                      hintStyle: const TextStyle(color: Colors.white38),
                      filled: true,
                      fillColor: const Color(0xFF041812),
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 12,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                ElevatedButton(
                  onPressed: _isApplyingCode ? null : _handleApplyCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.goldCoin,
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  child: _isApplyingCode
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.black,
                          ),
                        )
                      : Text(
                          isVerified ? 'Apply' : 'Verify & Apply',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13,
                          ),
                        ),
                ),
              ],
            ),
          ] else
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: AppColors.gemEmerald.withValues(alpha: 0.14),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: AppColors.gemEmerald.withValues(alpha: 0.4),
                ),
              ),
              child: const Row(
                children: [
                  Icon(Icons.check_circle_rounded,
                      color: AppColors.gemEmerald, size: 18),
                  SizedBox(width: 8),
                  Text(
                    'Referral Code Redeemed',
                    style: TextStyle(
                      color: AppColors.gemEmerald,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildInvitedHistoryCard() {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFF0A2B20),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'Verified Referral History',
            style: TextStyle(
              color: Colors.white,
              fontSize: 15,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 10),
          if (_claims.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Text(
                'No verified friends invited yet. Share your link to earn your first \$1.00 (10,000 💎)!',
                style: TextStyle(color: Colors.white54, fontSize: 12),
              ),
            )
          else
            ..._claims.map(
              (c) => Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                decoration: BoxDecoration(
                  color: const Color(0xFF041812),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  children: [
                    const CircleAvatar(
                      radius: 16,
                      backgroundColor: Color(0xFF0F4C3A),
                      child: Icon(Icons.person_rounded,
                          color: AppColors.gemCyan, size: 18),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            c.referredName,
                            style: const TextStyle(
                              color: Colors.white,
                              fontWeight: FontWeight.bold,
                              fontSize: 13,
                            ),
                          ),
                          Text(
                            c.claimedAt.toIso8601String().substring(0, 10),
                            style: const TextStyle(
                              color: Colors.white54,
                              fontSize: 11,
                            ),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '+${c.rewardDiamonds} 💎',
                      style: const TextStyle(
                        color: AppColors.goldCoin,
                        fontWeight: FontWeight.w900,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
