import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/security_guard_service.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';

class SignInRewardDialog extends StatefulWidget {
  final VoidCallback? onClaimed;

  const SignInRewardDialog({super.key, this.onClaimed});

  static void show(BuildContext context, {VoidCallback? onClaimed}) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (ctx) => SignInRewardDialog(onClaimed: onClaimed),
    );
  }

  @override
  State<SignInRewardDialog> createState() => _SignInRewardDialogState();
}

class _SignInRewardDialogState extends State<SignInRewardDialog> {
  static const String _prefMonthKey = 'royal_signin_month';
  static const String _prefDaysKey = 'royal_signin_days';
  static const String _prefLastDateKey = 'royal_signin_last_date';

  // Exact 30-day progressive coin rewards:
  // Days 1-3 (+30), Days 4-10 (+50), Days 11-20 (+100), Days 21-30 (+200)
  static const List<int> _monthlyRewards = [
    50, 80, 110,
    160, 210, 260, 310, 360, 410, 460,
    560, 660, 760, 860, 960, 1060, 1160, 1260, 1360, 1460,
    1660, 1860, 2060, 2260, 2460, 2660, 2860, 3060, 3260, 3460,
  ];

  int _claimedCount = 0;
  int _nextDayNumber = 1;
  bool _claimedToday = false;
  bool _monthCompleted = false;
  bool _isLoading = true;
  bool _isClaiming = false;

  @override
  void initState() {
    super.initState();
    _loadState();
  }

  Future<void> _loadState() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final now = DateTime.now();
      final currentMonth = now.toIso8601String().substring(0, 7);
      final todayStr = now.toIso8601String().substring(0, 10);

      final savedMonth = prefs.getString(_prefMonthKey) ?? '';
      int savedCount = prefs.getInt(_prefDaysKey) ?? 0;
      String savedLastDate = prefs.getString(_prefLastDateKey) ?? '';

      if (savedMonth != currentMonth) {
        savedCount = 0;
        savedLastDate = '';
        await prefs.setString(_prefMonthKey, currentMonth);
        await prefs.setInt(_prefDaysKey, 0);
        await prefs.remove(_prefLastDateKey);
      } else {
        savedCount = savedCount.clamp(0, 30);
      }

      final bool claimedToday = savedLastDate.isNotEmpty && savedLastDate == todayStr;
      final bool monthCompleted = savedCount >= 30;
      final int claimedCount = claimedToday ? savedCount.clamp(1, 30) : savedCount;
      final int nextDayNumber = claimedToday
          ? claimedCount
          : (savedCount + 1).clamp(1, 30);

      if (mounted) {
        setState(() {
          _claimedCount = claimedCount;
          _nextDayNumber = nextDayNumber;
          _claimedToday = claimedToday;
          _monthCompleted = monthCompleted;
          _isLoading = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _claimReward() async {
    if (_isLoading || _isClaiming || _claimedToday || _monthCompleted) return;
    final profileBloc = context.read<ProfileBloc>();

    final now = DateTime.now();
    final currentMonth = now.toIso8601String().substring(0, 7);
    final todayStr = now.toIso8601String().substring(0, 10);

    final prefs = await SharedPreferences.getInstance();
    final savedMonth = prefs.getString(_prefMonthKey) ?? '';
    final savedLastDate = prefs.getString(_prefLastDateKey) ?? '';
    final savedCount = (savedMonth == currentMonth)
        ? (prefs.getInt(_prefDaysKey) ?? 0).clamp(0, 30)
        : 0;

    if (savedMonth == currentMonth && (savedLastDate == todayStr || savedCount >= 30)) {
      if (mounted) {
        setState(() {
          _claimedCount = savedCount;
          _claimedToday = savedLastDate == todayStr;
          _monthCompleted = savedCount >= 30;
          _nextDayNumber = _claimedToday
              ? savedCount.clamp(1, 30)
              : (savedCount + 1).clamp(1, 30);
        });
      }
      return;
    }

    final targetDay = (savedCount + 1).clamp(1, 30);
    final rewardCoins = _monthlyRewards[targetDay - 1].toDouble();

    setState(() => _isClaiming = true);
    final userId = AuthSessionManager.currentUserId ??
        profileBloc.state.profile.userId;
    final claimRes = await SecurityGuardService.claimRewardServerVerified(
      actionType: 'daily_checkin',
      userId: userId,
      amount: rewardCoins,
      currency: 'coin',
      description: 'Day $targetDay Daily Check-in Reward',
    );
    if (!mounted) return;

    if (!claimRes.ok) {
      setState(() => _isClaiming = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            claimRes.blockedReason ??
                'Daily check-in blocked by security policy.',
          ),
          backgroundColor: Colors.redAccent,
          behavior: SnackBarBehavior.floating,
        ),
      );
      return;
    }

    await prefs.setString(_prefMonthKey, currentMonth);
    await prefs.setInt(_prefDaysKey, targetDay);
    await prefs.setString(_prefLastDateKey, todayStr);

    if (!mounted) return;

    profileBloc.add(
          ClaimDailyRewardEvent(
            dayNumber: targetDay,
            rewardCoins: rewardCoins,
            alreadyCreditedOnServer: claimRes.verifiedByServer,
          ),
        );

    setState(() {
      _isClaiming = false;
      _claimedCount = targetDay;
      _nextDayNumber = targetDay;
      _claimedToday = true;
      _monthCompleted = targetDay >= 30;
    });

    widget.onClaimed?.call();

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          '🎉 Claimed ${_formatCoins(rewardCoins.toInt())} Coins! Day $targetDay check-in complete.',
        ),
        backgroundColor: const Color(0xFF10B981),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  String get _ctaLabel {
    if (_monthCompleted) {
      return 'Month Completed · Resets Next Month';
    }
    if (_claimedToday) {
      return 'Claimed Today ✓ · Next Tomorrow';
    }
    final coins = _formatCoins(_monthlyRewards[_nextDayNumber - 1]);
    return 'Claim Day $_nextDayNumber (+$coins Coins)';
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Dialog(
        backgroundColor: Colors.transparent,
        child: Center(child: CircularProgressIndicator(color: AppColors.goldCoin)),
      );
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          // Main White Modal Card
          Container(
            margin: const EdgeInsets.only(top: 65),
            padding: const EdgeInsets.fromLTRB(16, 52, 16, 20),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(28),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.35),
                  blurRadius: 24,
                  offset: const Offset(0, 8),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Monthly Check-in Header & Subtitle
                Text(
                  'Monthly Check-in: $_claimedCount / 30 days',
                  style: const TextStyle(
                    color: Color(0xFF1E293B),
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Resets automatically on the 1st of each month',
                  style: TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 11.5,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 14),

                // Scrollable 30-Day Monthly Reward Grid
                SizedBox(
                  height: 280,
                  child: GridView.builder(
                    padding: EdgeInsets.zero,
                    itemCount: _monthlyRewards.length,
                    gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: 5,
                      mainAxisSpacing: 6,
                      crossAxisSpacing: 6,
                      childAspectRatio: 0.78,
                    ),
                    itemBuilder: (context, index) => _buildDayTile(index),
                  ),
                ),

                const SizedBox(height: 16),

                // Bottom Action Button: "Claim Daily Reward"
                GestureDetector(
                  onTap: (_claimedToday || _monthCompleted || _isClaiming)
                      ? null
                      : _claimReward,
                  child: Container(
                    width: double.infinity,
                    height: 48,
                    decoration: BoxDecoration(
                      gradient: (_claimedToday || _monthCompleted)
                          ? const LinearGradient(
                              colors: [Color(0xFFCBD5E1), Color(0xFF94A3B8)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            )
                          : const LinearGradient(
                              colors: [Color(0xFFFFA726), Color(0xFFFF7043)],
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                            ),
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: (_claimedToday || _monthCompleted)
                          ? []
                          : [
                              BoxShadow(
                                color: const Color(0xFFFF7043).withValues(alpha: 0.4),
                                blurRadius: 12,
                                offset: const Offset(0, 4),
                              ),
                            ],
                    ),
                    alignment: Alignment.center,
                    child: Text(
                      _ctaLabel,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.3,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          // Peeking Cat Mascot with Turquoise Ribbon Banner
          Positioned(
            top: 0,
            child: _buildMascotHeader(),
          ),

          // Modal Close Button '✕' on top right
          Positioned(
            top: 76,
            right: 12,
            child: GestureDetector(
              onTap: () => Navigator.pop(context),
              child: Container(
                width: 28,
                height: 28,
                decoration: BoxDecoration(
                  color: Colors.black.withValues(alpha: 0.6),
                  shape: BoxShape.circle,
                ),
                child: const Center(
                  child: Icon(Icons.close_rounded, color: Colors.white, size: 18),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDayTile(int index) {
    final int dayNumber = index + 1;
    final int coins = _monthlyRewards[index];
    final bool isClaimed = dayNumber <= _claimedCount;
    final bool isTarget = !_claimedToday && !_monthCompleted && dayNumber == _nextDayNumber;
    final bool isMilestone = dayNumber == 10 || dayNumber == 20 || dayNumber == 30;

    final Color bgColor;
    final Color borderColor;
    final double borderWidth;

    if (isTarget) {
      bgColor = const Color(0xFFFFF7ED);
      borderColor = const Color(0xFFF97316);
      borderWidth = 1.8;
    } else if (isClaimed) {
      bgColor = const Color(0xFFECFDF5);
      borderColor = const Color(0xFF99F6E4);
      borderWidth = 1.0;
    } else if (isMilestone) {
      bgColor = const Color(0xFFFFFBEB);
      borderColor = const Color(0xFFFCD34D);
      borderWidth = 1.2;
    } else {
      bgColor = const Color(0xFFF8FAFC);
      borderColor = const Color(0xFFE2E8F0);
      borderWidth = 1.0;
    }

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: borderColor, width: borderWidth),
        boxShadow: isTarget
            ? [
                BoxShadow(
                  color: const Color(0xFFF97316).withValues(alpha: 0.18),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : null,
      ),
      clipBehavior: Clip.antiAlias,
      child: Stack(
        children: [
          if (isClaimed)
            Positioned(
              top: 0,
              right: 0,
              child: Container(
                width: 16,
                height: 16,
                decoration: const BoxDecoration(
                  color: Color(0xFF14B8A6),
                  borderRadius: BorderRadius.only(
                    bottomLeft: Radius.circular(8),
                  ),
                ),
                child: const Center(
                  child: Icon(Icons.check, size: 10, color: Colors.white),
                ),
              ),
            ),
          if (isMilestone)
            Positioned(
              top: 0,
              left: 0,
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                decoration: const BoxDecoration(
                  color: Color(0xFFF59E0B),
                  borderRadius: BorderRadius.only(
                    bottomRight: Radius.circular(7),
                  ),
                ),
                child: const Icon(
                  Icons.star_rounded,
                  size: 9,
                  color: Colors.white,
                ),
              ),
            ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    'Day $dayNumber',
                    style: TextStyle(
                      color: isTarget
                          ? const Color(0xFFEA580C)
                          : (isMilestone
                              ? const Color(0xFFB45309)
                              : (isClaimed
                                  ? const Color(0xFF0D9488)
                                  : const Color(0xFF475569))),
                      fontSize: 9.5,
                      fontWeight: (isTarget || isMilestone) ? FontWeight.w800 : FontWeight.w600,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 3),
                  RoyalCoinIcon(size: 16),
                  const SizedBox(height: 3),
                  Text(
                    _formatCoins(coins),
                    style: TextStyle(
                      color: isTarget
                          ? const Color(0xFFC2410C)
                          : (isMilestone
                              ? const Color(0xFFB45309)
                              : const Color(0xFFD97706)),
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatCoins(int amount) {
    return amount.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (Match m) => '${m[1]},',
    );
  }

  Widget _buildMascotHeader() {
    return SizedBox(
      height: 120,
      width: 260,
      child: Stack(
        alignment: Alignment.topCenter,
        clipBehavior: Clip.none,
        children: [
          // Golden Aura Glow
          Positioned(
            top: 6,
            child: Container(
              width: 140,
              height: 95,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    const Color(0xFFFFD54F).withValues(alpha: 0.6),
                    const Color(0xFFFFE082).withValues(alpha: 0.2),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),

          // Floating gems & coins
          const Positioned(
            left: 20,
            top: 40,
            child: Icon(Icons.diamond, color: Color(0xFF34D399), size: 18),
          ),
          Positioned(
            right: 22,
            top: 42,
            child: RoyalCoinIcon(size: 16),
          ),
          const Positioned(
            left: 54,
            top: 20,
            child: Icon(Icons.star_rounded, color: Color(0xFFFDE047), size: 15),
          ),
          const Positioned(
            right: 56,
            top: 22,
            child: Icon(Icons.diamond, color: Color(0xFF2DD4BF), size: 15),
          ),

          // Smiling Cat Illustration
          Positioned(
            top: 8,
            child: SizedBox(
              width: 110,
              height: 75,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  // Left Orange Ear
                  Positioned(
                    top: 0,
                    right: 20,
                    child: Transform.rotate(
                      angle: 0.3,
                      child: Container(
                        width: 22,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Color(0xFFF97316),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(16),
                            topRight: Radius.circular(6),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // Right White Ear
                  Positioned(
                    top: 0,
                    left: 20,
                    child: Transform.rotate(
                      angle: -0.3,
                      child: Container(
                        width: 22,
                        height: 26,
                        decoration: const BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(6),
                            topRight: Radius.circular(16),
                          ),
                        ),
                        child: Center(
                          child: Container(
                            width: 10,
                            height: 14,
                            decoration: const BoxDecoration(
                              color: Color(0xFFFFCDD2),
                              borderRadius: BorderRadius.all(Radius.circular(6)),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  // White Cat Face with Orange Spot
                  Positioned(
                    top: 12,
                    child: Container(
                      width: 82,
                      height: 56,
                      decoration: const BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.all(Radius.elliptical(82, 56)),
                        boxShadow: [
                          BoxShadow(
                            color: Color(0x20000000),
                            blurRadius: 6,
                            offset: Offset(0, 3),
                          ),
                        ],
                      ),
                      child: Stack(
                        children: [
                          Positioned(
                            right: 0,
                            top: 0,
                            child: Container(
                              width: 28,
                              height: 28,
                              decoration: const BoxDecoration(
                                color: Color(0xFFF97316),
                                borderRadius: BorderRadius.only(
                                  bottomLeft: Radius.circular(20),
                                  topRight: Radius.circular(28),
                                ),
                              ),
                            ),
                          ),
                          // Cute Happy Face: ^  ^ eyes, smiling mouth
                          Align(
                            alignment: const Alignment(0, 0.2),
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Container(
                                      width: 12,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(color: Colors.black.withOpacity(0.85), width: 2),
                                        ),
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                      ),
                                    ),
                                    const SizedBox(width: 14),
                                    Container(
                                      width: 12,
                                      height: 4,
                                      decoration: BoxDecoration(
                                        border: Border(
                                          top: BorderSide(color: Colors.black.withOpacity(0.85), width: 2),
                                        ),
                                        borderRadius: const BorderRadius.vertical(top: Radius.circular(8)),
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 3),
                                Container(
                                  width: 7,
                                  height: 5,
                                  decoration: const BoxDecoration(
                                    color: Color(0xFFEF4444),
                                    borderRadius: BorderRadius.vertical(bottom: Radius.circular(6)),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // Left Paw
                  Positioned(
                    bottom: 0,
                    left: 25,
                    child: Container(
                      width: 14,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black12, width: 0.8),
                      ),
                    ),
                  ),
                  // Right Paw
                  Positioned(
                    bottom: 0,
                    right: 25,
                    child: Container(
                      width: 14,
                      height: 12,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.black12, width: 0.8),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Turquoise Ribbon Banner: "Sign-in Reward"
          Positioned(
            bottom: 0,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 8),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF2DD4BF), Color(0xFF14B8A6), Color(0xFF0D9488)],
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                ),
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF0D9488).withValues(alpha: 0.5),
                    blurRadius: 10,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: const Text(
                'Claim Daily Reward',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w900,
                  letterSpacing: 0.3,
                  shadows: [
                    Shadow(
                      color: Color(0x40000000),
                      blurRadius: 3,
                      offset: Offset(0, 1),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}
