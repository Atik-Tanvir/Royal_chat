import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';
import '../../../profile/presentation/bloc/profile_state.dart';

class LuckyRaceGameDrawer extends StatefulWidget {
  final VoidCallback? onRechargeTap;
  final int playerCount;

  const LuckyRaceGameDrawer({
    super.key,
    this.onRechargeTap,
    this.playerCount = 1,
  });

  static void show(
    BuildContext context, {
    VoidCallback? onRechargeTap,
    int playerCount = 1,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LuckyRaceGameDrawer(
        onRechargeTap: onRechargeTap,
        playerCount: playerCount,
      ),
    );
  }

  @override
  State<LuckyRaceGameDrawer> createState() => _LuckyRaceGameDrawerState();
}

class _LuckyRaceGameDrawerState extends State<LuckyRaceGameDrawer> {
  int _selectedLane = 0; // 0: Stock, 1: ATV, 2: SUV
  int _selectedChip = 500;
  int _secondsRemaining = 33;
  int _totalPool = 0;
  bool _autoRepeat = false;
  bool _isRacing = false;
  int? _winnerLaneIndex;
  double _raceProgress = 0.0;
  Timer? _timer;
  Timer? _raceTimer;

  bool get _isLocked => _secondsRemaining <= 5 || _isRacing;

  final List<int> _chips = [100, 500, 1000, 5000, 10000];

  final List<Map<String, dynamic>> _lanes = [
    {
      'title': 'STOCK RACER',
      'sub': 'Balanced Speed',
      'odds': '1.9x',
      'pool': 0,
      'color': const Color(0xFF3B82F6),
      'icon': Icons.directions_car_filled,
      'myBet': 0,
    },
    {
      'title': 'ATV DESERT',
      'sub': 'High Torque',
      'odds': '3.4x',
      'pool': 0,
      'color': const Color(0xFF10B981),
      'icon': Icons.two_wheeler,
      'myBet': 0,
    },
    {
      'title': 'SUV BEAST',
      'sub': 'Super Jackpot',
      'odds': '9.9x',
      'pool': 0,
      'color': const Color(0xFFFF5252),
      'icon': Icons.agriculture,
      'myBet': 0,
    },
  ];

  final List<String> _recentWinners = ['Stock', 'SUV', 'Stock', 'ATV', 'Stock'];

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (t) {
      if (!mounted || _isRacing) return;
      if (_secondsRemaining > 1) {
        setState(() => _secondsRemaining--);
      } else {
        setState(() => _secondsRemaining = 0);
        _resolveRaceRound();
      }
    });
  }

  String _formatCoins(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }

  Future<void> _resolveRaceRound() async {
    if (_isRacing || !mounted) return;
    final random = Random();
    // Weighted selection: Stock (50%), ATV (35%), SUV (15%)
    final roll = random.nextInt(100);
    int winnerIndex = 0;
    String winnerKey = 'Stock';
    double multiplier = 1.9;

    if (roll < 50) {
      winnerIndex = 0;
      winnerKey = 'Stock';
      multiplier = 1.9;
    } else if (roll < 85) {
      winnerIndex = 1;
      winnerKey = 'ATV';
      multiplier = 3.4;
    } else {
      winnerIndex = 2;
      winnerKey = 'SUV';
      multiplier = 9.9;
    }

    setState(() {
      _isRacing = true;
      _raceProgress = 0.0;
      _winnerLaneIndex = null;
    });

    // Run ~2.0s animated race ticks + ~0.8s winner reveal (~2.8s total)
    int tick = 0;
    const totalTicks = 8;
    _raceTimer?.cancel();
    _raceTimer = Timer.periodic(const Duration(milliseconds: 250), (timer) async {
      if (!mounted) {
        timer.cancel();
        return;
      }
      tick++;
      if (tick < totalTicks) {
        setState(() => _raceProgress = tick / totalTicks);
        return;
      }

      timer.cancel();

      final prevBets = _lanes.map((lane) => lane['myBet'] as int).toList();
      final prevTotalBet = prevBets.fold(0, (a, b) => a + b);
      final userBet = prevBets[winnerIndex];
      final winPayout = (userBet * multiplier).round();

      setState(() {
        _raceProgress = 1.0;
        _winnerLaneIndex = winnerIndex;
        _recentWinners.insert(0, winnerKey);
        if (_recentWinners.length > 5) _recentWinners.removeLast();
      });

      if (userBet > 0 && winPayout > 0) {
        final currentUserId = AuthSessionManager.currentUserId;
        if (currentUserId != null) {
          try {
            final profileBloc = context.read<ProfileBloc>();
            final newBalance = profileBloc.state.profile.coinBalance + winPayout;
            profileBloc.add(
              ProfileBalancesUpdatedFromRealtimeEvent(coinBalance: newBalance),
            );
            await SupabaseConfig.client
                .from('profiles')
                .update({'coin_balance': newBalance})
                .eq('id', currentUserId);

            final tx = WalletTransaction(
              id: 'RW-${DateTime.now().millisecondsSinceEpoch}',
              userId: currentUserId,
              type: 'conversion',
              title: 'Lucky Race Won ($winnerKey ${multiplier}x)',
              amount: winPayout.toDouble(),
              currency: 'coin',
              status: 'Completed',
              gateway: 'Lucky Race',
              createdAt: DateTime.now(),
            );
            await WalletTransactionService.recordTransaction(tx);
            await WalletTransactionService.recordSupabaseCoinTransaction(
              userId: currentUserId,
              type: 'game_win',
              amount: winPayout.toDouble(),
              balanceAfter: newBalance,
              description: 'Lucky Race Won ($winnerKey ${multiplier}x)',
            );

            if (mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text(
                    '🎉 Congratulations! You won $winPayout coins on $winnerKey!',
                  ),
                  backgroundColor: const Color(0xFF10B981),
                ),
              );
            }
          } catch (e) {
            debugPrint('[LuckyRace] Payout error: $e');
          }
        }
      }

      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;

      // Reset pools and bets to 0 cleanly for the next round
      setState(() {
        _isRacing = false;
        _winnerLaneIndex = null;
        _raceProgress = 0.0;
        _secondsRemaining = 35;
        _totalPool = 0;
        for (final lane in _lanes) {
          lane['pool'] = 0;
          lane['myBet'] = 0;
        }
      });

      // If Auto-Repeat is active, only repeat if user still has enough balance
      if (_autoRepeat && prevTotalBet > 0) {
        final currentUserId = AuthSessionManager.currentUserId;
        final profileBloc = context.read<ProfileBloc>();
        final availableBalance = profileBloc.state.profile.coinBalance;
        if (currentUserId != null && availableBalance >= prevTotalBet) {
          final newBalance = availableBalance - prevTotalBet;
          profileBloc.add(
            ProfileBalancesUpdatedFromRealtimeEvent(coinBalance: newBalance),
          );
          setState(() {
            for (int i = 0; i < _lanes.length; i++) {
              _lanes[i]['myBet'] = prevBets[i];
              _lanes[i]['pool'] = prevBets[i];
            }
            _totalPool = prevTotalBet;
          });
          try {
            await SupabaseConfig.client
                .from('profiles')
                .update({'coin_balance': newBalance})
                .eq('id', currentUserId);
            final tx = WalletTransaction(
              id: 'RB-${DateTime.now().millisecondsSinceEpoch}',
              userId: currentUserId,
              type: 'recharge',
              title: 'Lucky Race Auto-Repeat Bet',
              amount: prevTotalBet.toDouble(),
              currency: 'coin',
              status: 'Completed',
              gateway: 'Lucky Race',
              createdAt: DateTime.now(),
            );
            await WalletTransactionService.recordTransaction(tx);
          } catch (e) {
            debugPrint('[LuckyRace] Auto-repeat balance update error: $e');
          }
        } else {
          if (mounted) {
            setState(() => _autoRepeat = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Auto-repeat paused: insufficient coins.'),
                backgroundColor: Colors.redAccent,
              ),
            );
          }
        }
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _raceTimer?.cancel();
    super.dispose();
  }

  void _placeBet() async {
    if (_isLocked) return;

    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please sign in to place bets!')),
      );
      return;
    }

    final profileBloc = context.read<ProfileBloc>();
    final currentBalance = profileBloc.state.profile.coinBalance;
    if (currentBalance < _selectedChip) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Insufficient coins! Please recharge.'),
          backgroundColor: Colors.redAccent,
        ),
      );
      return;
    }

    final newBalance = currentBalance - _selectedChip;
    profileBloc.add(
      ProfileBalancesUpdatedFromRealtimeEvent(coinBalance: newBalance),
    );

    setState(() {
      _lanes[_selectedLane]['myBet'] =
          (_lanes[_selectedLane]['myBet'] as int) + _selectedChip;
      _lanes[_selectedLane]['pool'] =
          (_lanes[_selectedLane]['pool'] as int) + _selectedChip;
      _totalPool += _selectedChip;
    });

    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'coin_balance': newBalance})
          .eq('id', currentUserId);

      final tx = WalletTransaction(
        id: 'RB-${DateTime.now().millisecondsSinceEpoch}',
        userId: currentUserId,
        type: 'recharge',
        title: 'Lucky Race Bet on ${_lanes[_selectedLane]['title']}',
        amount: _selectedChip.toDouble(),
        currency: 'coin',
        status: 'Completed',
        gateway: 'Lucky Race',
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
    } catch (e) {
      debugPrint('[LuckyRace] Bet balance update error: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        color: Color(0xFF131722),
        borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        boxShadow: [
          BoxShadow(
            color: Colors.black54,
            blurRadius: 30,
            offset: Offset(0, -10),
          ),
        ],
      ),
      padding: EdgeInsets.only(
        top: 14,
        bottom: MediaQuery.of(context).padding.bottom + 16,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Drag handle
          Center(
            child: Container(
              width: 44,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Header
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF7A00), Color(0xFFFF0055)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.sports_score, color: Colors.white, size: 16),
                      SizedBox(width: 5),
                      Text(
                        'LUCKY RACE',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w900,
                          letterSpacing: 0.8,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: const Color(0xFF10B981).withValues(alpha: 0.16),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: const Color(0xFF34D399).withValues(alpha: 0.45),
                    ),
                  ),
                  child: Text(
                    '👥 ${max(1, widget.playerCount)} Playing',
                    style: const TextStyle(
                      color: Color(0xFF6EE7B7),
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const Spacer(),
                // Timer
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFE2C55).withValues(alpha: 0.2),
                    border: Border.all(
                      color: const Color(0xFFFE2C55).withValues(alpha: 0.5),
                    ),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.timer_outlined,
                        size: 14,
                        color: Color(0xFFFF5252),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        '${_secondsRemaining}s',
                        style: const TextStyle(
                          color: Color(0xFFFF5252),
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                IconButton(
                  icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                  padding: EdgeInsets.zero,
                  constraints: const BoxConstraints(),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),

          // Total Pool Banner & History
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Text(
                  'Pool: ',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.5),
                    fontSize: 12,
                  ),
                ),
                Text(
                  '🪙 ${_formatCoins(_totalPool)}',
                  style: const TextStyle(
                    color: Color(0xFFFFD700),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const Spacer(),
                Text(
                  'Past: ',
                  style: TextStyle(
                    color: Colors.white.withValues(alpha: 0.4),
                    fontSize: 11,
                  ),
                ),
                ..._recentWinners.map((winner) {
                  Color c = winner == 'Stock'
                      ? const Color(0xFF3B82F6)
                      : (winner == 'ATV'
                          ? const Color(0xFF10B981)
                          : const Color(0xFFFF5252));
                  return Container(
                    margin: const EdgeInsets.only(left: 4),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: c.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(6),
                      border: Border.all(color: c.withValues(alpha: 0.5)),
                    ),
                    child: Text(
                      winner[0],
                      style: TextStyle(
                        color: c,
                        fontSize: 10,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  );
                }),
              ],
            ),
          ),
          const SizedBox(height: 10),

          if (_isLocked)
            Container(
              margin: const EdgeInsets.fromLTRB(18, 0, 18, 8),
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 5),
              decoration: BoxDecoration(
                color: const Color(0xFFFF0055).withValues(alpha: 0.22),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFFFF2A55), width: 1.3),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    _isRacing ? Icons.flag_rounded : Icons.lock_rounded,
                    color: const Color(0xFFFF416C),
                    size: 14,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    _isRacing
                        ? (_winnerLaneIndex != null
                            ? '🏆 ${_lanes[_winnerLaneIndex!]['title']} WINS!'
                            : '🏁 BET LOCKED • RACE IN PROGRESS...')
                        : '🔒 BET LOCKED • RACE STARTS IN ${_secondsRemaining}s',
                    style: const TextStyle(
                      color: Color(0xFFFF416C),
                      fontSize: 11,
                      fontWeight: FontWeight.w900,
                      letterSpacing: 0.6,
                    ),
                  ),
                ],
              ),
            )
          else
            const SizedBox(height: 4),

          // 3 Betting Lanes
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: IgnorePointer(
              ignoring: _isLocked,
              child: Opacity(
                opacity: _isLocked && _winnerLaneIndex == null ? 0.72 : 1.0,
                child: Row(
                  children: List.generate(3, (index) {
                    final lane = _lanes[index];
                    final isSelected = _selectedLane == index;
                    final isWinner = _winnerLaneIndex == index;
                    final Color laneColor = lane['color'] as Color;
                    final double laneProgress = _isRacing
                        ? (_winnerLaneIndex == index
                            ? 1.0
                            : (_raceProgress * (0.68 + index * 0.1)).clamp(0.0, 0.92))
                        : 0.0;

                    return Expanded(
                      child: GestureDetector(
                        onTap: _isLocked
                            ? null
                            : () => setState(() => _selectedLane = index),
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 200),
                          margin: EdgeInsets.only(
                            left: index == 0 ? 0 : 5,
                            right: index == 2 ? 0 : 5,
                          ),
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isWinner
                                ? laneColor.withValues(alpha: 0.28)
                                : isSelected
                                    ? laneColor.withValues(alpha: 0.15)
                                    : const Color(0xFF1E2433),
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                              color: isWinner
                                  ? const Color(0xFFFFD700)
                                  : isSelected
                                      ? laneColor
                                      : Colors.white.withValues(alpha: 0.08),
                              width: (isWinner || isSelected) ? 2 : 1,
                            ),
                            boxShadow: isWinner
                                ? [
                                    BoxShadow(
                                      color: const Color(0xFFFFD700).withValues(alpha: 0.45),
                                      blurRadius: 14,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : isSelected
                                    ? [
                                        BoxShadow(
                                          color: laneColor.withValues(alpha: 0.3),
                                          blurRadius: 12,
                                          offset: const Offset(0, 4),
                                        ),
                                      ]
                                    : null,
                          ),
                          child: Column(
                            children: [
                              // Odds Badge
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 3,
                                ),
                                decoration: BoxDecoration(
                                  color: laneColor,
                                  borderRadius: BorderRadius.circular(8),
                                ),
                                child: Text(
                                  isWinner ? '🏆 ${lane['odds']}' : lane['odds'] as String,
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w900,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 10),
                              // Car Icon
                              Icon(
                                lane['icon'] as IconData,
                                color: laneColor,
                                size: 38,
                              ),
                              const SizedBox(height: 8),
                              Text(
                                lane['title'] as String,
                                textAlign: TextAlign.center,
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 11,
                                  fontWeight: FontWeight.w800,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                lane['sub'] as String,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Colors.white.withValues(alpha: 0.45),
                                  fontSize: 9,
                                ),
                              ),
                              if (_isRacing) ...[
                                const SizedBox(height: 6),
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(4),
                                  child: LinearProgressIndicator(
                                    value: laneProgress,
                                    minHeight: 5,
                                    backgroundColor: Colors.black38,
                                    valueColor: AlwaysStoppedAnimation<Color>(laneColor),
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              // Pool on this car
                              Text(
                                '🪙 ${_formatCoins(lane['pool'] as int)}',
                                style: const TextStyle(
                                  color: Color(0xFFFFD700),
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              if ((lane['myBet'] as int) > 0) ...[
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: const Color(0xFF6366F1),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: Text(
                                    'My: ${lane['myBet']}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Chips Selection Row
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                Expanded(
                  child: IgnorePointer(
                    ignoring: _isLocked,
                    child: Opacity(
                      opacity: _isLocked ? 0.5 : 1.0,
                      child: SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: _chips.map((chip) {
                            final isChipSelected = _selectedChip == chip;
                            return GestureDetector(
                              onTap: _isLocked
                                  ? null
                                  : () => setState(() => _selectedChip = chip),
                              child: Container(
                                margin: const EdgeInsets.only(right: 8),
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  color: isChipSelected
                                      ? const Color(0xFFFFD700)
                                      : const Color(0xFF1E2433),
                                  borderRadius: BorderRadius.circular(20),
                                  border: Border.all(
                                    color: isChipSelected
                                        ? const Color(0xFFFFD700)
                                        : Colors.white.withValues(alpha: 0.1),
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    const RoyalCoinIcon(size: 13),
                                    const SizedBox(width: 4),
                                    Text(
                                      chip >= 1000 ? '${chip ~/ 1000}K' : '$chip',
                                      style: TextStyle(
                                        color: isChipSelected
                                            ? Colors.black87
                                            : Colors.white,
                                        fontSize: 12,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                  ),
                ),
                // Auto-repeat toggle
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      'Auto',
                      style: TextStyle(
                        color: Colors.white.withValues(alpha: 0.7),
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    Transform.scale(
                      scale: 0.75,
                      child: Switch(
                        value: _autoRepeat,
                        onChanged: (val) => setState(() => _autoRepeat = val),
                        activeColor: const Color(0xFF6366F1),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          // Bottom Bar: Balance & Bet Button
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18),
            child: Row(
              children: [
                // Coins Balance Pill
                BlocBuilder<ProfileBloc, ProfileState>(
                  builder: (context, profileState) {
                    final balance = profileState.profile.coinBalance.toInt();
                    final balanceStr = balance.toString().replaceAllMapped(
                      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
                      (m) => '${m[1]},',
                    );

                    return GestureDetector(
                      onTap: widget.onRechargeTap,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFF1E2433),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: Colors.white.withValues(alpha: 0.08),
                          ),
                        ),
                        child: Row(
                          children: [
                            const RoyalCoinIcon(size: 16),
                            const SizedBox(width: 6),
                            Text(
                              balanceStr,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 13,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                            const SizedBox(width: 6),
                            const Icon(
                              Icons.add_circle,
                              color: Color(0xFF10B981),
                              size: 16,
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
                const SizedBox(width: 12),
                // Big Bet Button (Locked during last 5s & race)
                Expanded(
                  child: IgnorePointer(
                    ignoring: _isLocked,
                    child: Opacity(
                      opacity: _isLocked ? 0.5 : 1.0,
                      child: GestureDetector(
                        onTap: _isLocked ? null : _placeBet,
                        child: Container(
                          height: 48,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              colors: _isLocked
                                  ? const [Color(0xFF374151), Color(0xFF1F2937)]
                                  : const [Color(0xFF6366F1), Color(0xFF8B5CF6)],
                            ),
                            borderRadius: BorderRadius.circular(14),
                            boxShadow: _isLocked
                                ? null
                                : [
                                    BoxShadow(
                                      color: const Color(0xFF6366F1).withValues(alpha: 0.4),
                                      blurRadius: 14,
                                      offset: const Offset(0, 4),
                                    ),
                                  ],
                          ),
                          alignment: Alignment.center,
                          child: Text(
                            _isRacing
                                ? '🏁 RACING...'
                                : (_isLocked
                                    ? '🔒 BET LOCKED'
                                    : 'BET ${_lanes[_selectedLane]['odds']}'),
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 14,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 0.8,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
