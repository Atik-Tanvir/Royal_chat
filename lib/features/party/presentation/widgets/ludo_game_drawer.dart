import 'dart:async';
import 'dart:math';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/config/supabase_config.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/services/wallet_transaction_service.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../../../profile/domain/entities/wallet_transaction.dart';
import '../../../profile/presentation/bloc/profile_bloc.dart';
import '../../../profile/presentation/bloc/profile_event.dart';
import '../../../profile/presentation/bloc/profile_state.dart';

class LudoGameDrawer extends StatefulWidget {
  final String? roomTitle;
  final int playerCount;
  final VoidCallback? onRechargeTap;

  const LudoGameDrawer({
    super.key,
    this.roomTitle,
    this.playerCount = 0,
    this.onRechargeTap,
  });

  static void show(
    BuildContext context, {
    String? roomTitle,
    int playerCount = 0,
    VoidCallback? onRechargeTap,
  }) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => LudoGameDrawer(
        roomTitle: roomTitle,
        playerCount: playerCount,
        onRechargeTap: onRechargeTap,
      ),
    );
  }

  @override
  State<LudoGameDrawer> createState() => _LudoGameDrawerState();
}

class _LudoGameDrawerState extends State<LudoGameDrawer> {
  static const int _finishSteps = 12;
  static const double _multiplier = 3.5;
  static const List<int> _stakeChips = [100, 500, 1000, 5000];

  static const List<Map<String, dynamic>> _houses = [
    {
      'name': 'Red',
      'emoji': '🔴',
      'color': Color(0xFFEF4444),
    },
    {
      'name': 'Green',
      'emoji': '🟢',
      'color': Color(0xFF10B981),
    },
    {
      'name': 'Yellow',
      'emoji': '🟡',
      'color': Color(0xFFF59E0B),
    },
    {
      'name': 'Blue',
      'emoji': '🔵',
      'color': Color(0xFF3B82F6),
    },
  ];

  final Random _random = Random();
  Timer? _rollTimer;

  int _selectedHouse = 0;
  int _selectedStake = 500;
  bool _isRolling = false;
  bool _showLowBalancePrompt = false;
  bool _didWinLastRound = false;
  int? _winnerHouseIndex;
  String? _resultBannerText;
  String? _inlineNotice;

  List<int> _steps = [0, 0, 0, 0];
  List<int> _diceFaces = [1, 1, 1, 1];
  bool _hasRolledOnce = false;

  @override
  void dispose() {
    _rollTimer?.cancel();
    super.dispose();
  }

  Future<void> _persistCoinChange({
    required String userId,
    required double newBalance,
    required String txType,
    required String localTxType,
    required String title,
    required double amount,
  }) async {
    try {
      await SupabaseConfig.client
          .from('profiles')
          .update({'coin_balance': newBalance})
          .eq('id', userId);

      final tx = WalletTransaction(
        id: 'LD-${DateTime.now().millisecondsSinceEpoch}',
        userId: userId,
        type: localTxType,
        title: title,
        amount: amount,
        currency: 'coin',
        status: 'Completed',
        gateway: 'Ludo Rush',
        createdAt: DateTime.now(),
      );
      await WalletTransactionService.recordTransaction(tx);
      await WalletTransactionService.recordSupabaseCoinTransaction(
        userId: userId,
        type: txType,
        amount: amount,
        balanceAfter: newBalance,
        description: title,
      );
    } catch (e) {
      debugPrint('[LudoGameDrawer] Balance sync error: $e');
    }
  }

  void _startLudoRound() {
    if (_isRolling) return;

    final currentUserId = AuthSessionManager.currentUserId;
    if (currentUserId == null || currentUserId.isEmpty) {
      setState(() {
        _inlineNotice = 'Please sign in to play Ludo Rush with coins.';
        _showLowBalancePrompt = false;
      });
      return;
    }

    final profileBloc = context.read<ProfileBloc>();
    final currentBalance = profileBloc.state.profile.coinBalance;
    if (currentBalance < _selectedStake) {
      setState(() {
        _showLowBalancePrompt = true;
        _inlineNotice = null;
        _resultBannerText = null;
      });
      return;
    }

    final houseName = _houses[_selectedHouse]['name'] as String;
    final balanceAfterBet = currentBalance - _selectedStake;

    profileBloc.add(
      ProfileBalancesUpdatedFromRealtimeEvent(coinBalance: balanceAfterBet),
    );
    _persistCoinChange(
      userId: currentUserId,
      newBalance: balanceAfterBet,
      txType: 'game_bet',
      localTxType: 'recharge',
      title: 'Ludo Rush Stake ($houseName House)',
      amount: _selectedStake.toDouble(),
    );

    setState(() {
      _isRolling = true;
      _hasRolledOnce = true;
      _showLowBalancePrompt = false;
      _inlineNotice = null;
      _resultBannerText = null;
      _didWinLastRound = false;
      _winnerHouseIndex = null;
      _steps = [0, 0, 0, 0];
      _diceFaces = [1, 1, 1, 1];
    });

    _rollTimer?.cancel();
    _rollTimer = Timer.periodic(const Duration(milliseconds: 450), (timer) {
      if (!mounted) {
        timer.cancel();
        return;
      }

      final nextSteps = List<int>.from(_steps);
      final nextDice = List<int>.from(_diceFaces);
      for (int i = 0; i < 4; i++) {
        final roll = _random.nextInt(6) + 1;
        nextDice[i] = roll;
        nextSteps[i] += roll;
      }

      final anyFinished = nextSteps.any((s) => s >= _finishSteps);

      if (!anyFinished) {
        setState(() {
          _steps = nextSteps;
          _diceFaces = nextDice;
        });
        return;
      }

      timer.cancel();

      int maxSteps = -1;
      final List<int> leaders = [];
      for (int i = 0; i < 4; i++) {
        if (nextSteps[i] > maxSteps) {
          maxSteps = nextSteps[i];
          leaders
            ..clear()
            ..add(i);
        } else if (nextSteps[i] == maxSteps) {
          leaders.add(i);
        }
      }
      final winnerIdx = leaders[_random.nextInt(leaders.length)];
      final winnerHouse = _houses[winnerIdx];
      final didWin = winnerIdx == _selectedHouse;
      final winCoins = (_selectedStake * _multiplier).round();

      setState(() {
        _steps = nextSteps;
        _diceFaces = nextDice;
        _isRolling = false;
        _winnerHouseIndex = winnerIdx;
        _didWinLastRound = didWin;
        _resultBannerText = didWin
            ? '🏆 You Won +${_formatCoins(winCoins)} Coins! (${winnerHouse['emoji']} ${winnerHouse['name']} finished first)'
            : '${winnerHouse['emoji']} ${winnerHouse['name']} House Won! Pick a house & roll again.';
      });

      if (didWin && winCoins > 0) {
        final latestBalance = context.read<ProfileBloc>().state.profile.coinBalance;
        final balanceAfterWin = latestBalance + winCoins;
        context.read<ProfileBloc>().add(
          ProfileBalancesUpdatedFromRealtimeEvent(coinBalance: balanceAfterWin),
        );
        _persistCoinChange(
          userId: currentUserId,
          newBalance: balanceAfterWin,
          txType: 'game_win',
          localTxType: 'conversion',
          title: 'Ludo Rush Won (${winnerHouse['name']} 3.5x)',
          amount: winCoins.toDouble(),
        );
      }
    });
  }

  String _formatCoins(int value) {
    return value.toString().replaceAllMapped(
      RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))'),
      (m) => '${m[1]},',
    );
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.of(context).size.height;
    final bottomPadding = MediaQuery.of(context).padding.bottom;

    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: screenHeight * 0.78),
      child: Container(
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              Color(0xFF07382D),
              Color(0xFF04221B),
            ],
          ),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(26)),
          border: Border(
            top: BorderSide(
              color: AppColors.goldCoin.withValues(alpha: 0.45),
              width: 1.5,
            ),
          ),
          boxShadow: const [
            BoxShadow(
              color: Colors.black54,
              blurRadius: 24,
              offset: Offset(0, -8),
            ),
          ],
        ),
        child: SingleChildScrollView(
          padding: EdgeInsets.fromLTRB(16, 10, 16, bottomPadding + 16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Center(
                child: Container(
                  width: 42,
                  height: 4,
                  decoration: BoxDecoration(
                    color: Colors.white24,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              _buildHeader(context),
              const SizedBox(height: 10),
              _buildMetaBanner(),
              const SizedBox(height: 10),
              IgnorePointer(
                ignoring: _isRolling,
                child: Column(
                  children: List.generate(4, _buildHouseCard),
                ),
              ),
              if (_isRolling) ...[
                const SizedBox(height: 4),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF0055).withValues(alpha: 0.2),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(color: const Color(0xFFFF416C)),
                  ),
                  child: const Text(
                    '🔒 ROLLING DICE • BOARD LOCKED',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: Color(0xFFFF416C),
                      fontSize: 10.5,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
              ],
              if (_resultBannerText != null) ...[
                const SizedBox(height: 6),
                _buildResultBanner(),
              ],
              if (_showLowBalancePrompt) ...[
                const SizedBox(height: 6),
                _buildLowBalancePrompt(),
              ],
              if (_inlineNotice != null) ...[
                const SizedBox(height: 6),
                _buildInlineNotice(),
              ],
              const SizedBox(height: 10),
              IgnorePointer(
                ignoring: _isRolling,
                child: Opacity(
                  opacity: _isRolling ? 0.55 : 1.0,
                  child: _buildStakeChips(),
                ),
              ),
              const SizedBox(height: 12),
              IgnorePointer(
                ignoring: _isRolling,
                child: Opacity(
                  opacity: _isRolling ? 0.7 : 1.0,
                  child: _buildPlayButton(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(BuildContext context) {
    final trimmedRoom = widget.roomTitle?.trim();
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                '🎲 Ludo Rush • Live Room',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                ),
              ),
              const SizedBox(height: 5),
              Wrap(
                spacing: 6,
                runSpacing: 4,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  if (trimmedRoom != null && trimmedRoom.isNotEmpty)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(
                          color: Colors.white.withValues(alpha: 0.12),
                        ),
                      ),
                      child: Text(
                        trimmedRoom,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.gemEmerald.withValues(alpha: 0.2),
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: AppColors.gemEmerald.withValues(alpha: 0.5),
                      ),
                    ),
                    child: Text(
                      '👥 ${max(1, widget.playerCount)} Playing',
                      style: const TextStyle(
                        color: Color(0xFF34D399),
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        BlocBuilder<ProfileBloc, ProfileState>(
          builder: (context, profileState) {
            final balance = profileState.profile.coinBalance.toInt();
            return GestureDetector(
              onTap: widget.onRechargeTap,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: const Color(0xFF052B21),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: AppColors.goldCoin.withValues(alpha: 0.55),
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const RoyalCoinIcon(size: 15),
                    const SizedBox(width: 5),
                    Text(
                      _formatCoins(balance),
                      style: const TextStyle(
                        color: AppColors.goldCoin,
                        fontSize: 12,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(width: 5),
                    const Icon(
                      Icons.add_circle_rounded,
                      size: 16,
                      color: Color(0xFF34D399),
                    ),
                  ],
                ),
              ),
            );
          },
        ),
        const SizedBox(width: 4),
        IconButton(
          onPressed: () => Navigator.pop(context),
          icon: const Icon(Icons.close_rounded, color: Colors.white60, size: 20),
          padding: EdgeInsets.zero,
          constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
        ),
      ],
    );
  }

  Widget _buildMetaBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.25),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
      ),
      child: Row(
        children: [
          const Text(
            'Pick a house • First to 12 steps 🏆 wins!',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 11,
              fontWeight: FontWeight.w600,
            ),
          ),
          const Spacer(),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
            decoration: BoxDecoration(
              color: AppColors.goldCoin.withValues(alpha: 0.18),
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: AppColors.goldCoin.withValues(alpha: 0.5),
              ),
            ),
            child: const Text(
              '3.5x Payout',
              style: TextStyle(
                color: AppColors.goldCoin,
                fontSize: 10,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHouseCard(int index) {
    final house = _houses[index];
    final houseName = house['name'] as String;
    final emoji = house['emoji'] as String;
    final houseColor = house['color'] as Color;
    final isSelected = _selectedHouse == index;
    final isWinner = _winnerHouseIndex == index;
    final currentStep = _steps[index].clamp(0, _finishSteps);
    final progress = currentStep / _finishSteps;
    final diceValue = _diceFaces[index];

    return GestureDetector(
      onTap: _isRolling
          ? null
          : () {
              setState(() {
                _selectedHouse = index;
                _showLowBalancePrompt = false;
                _inlineNotice = null;
              });
            },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        margin: const EdgeInsets.only(bottom: 7),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        decoration: BoxDecoration(
          color: isSelected
              ? houseColor.withValues(alpha: 0.18)
              : const Color(0xFF063025),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: isWinner
                ? AppColors.goldCoin
                : (isSelected
                    ? houseColor
                    : Colors.white.withValues(alpha: 0.1)),
            width: (isSelected || isWinner) ? 1.8 : 1,
          ),
        ),
        child: Column(
          children: [
            Row(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 16)),
                const SizedBox(width: 7),
                Text(
                  '$houseName House',
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white.withValues(alpha: 0.88),
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                const SizedBox(width: 6),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: houseColor.withValues(alpha: 0.22),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    '3.5x',
                    style: TextStyle(
                      color: houseColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                const Spacer(),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(
                    color: Colors.black38,
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: Colors.white.withValues(alpha: 0.14),
                    ),
                  ),
                  child: Text(
                    _hasRolledOnce ? '🎲 $diceValue' : '🎲 -',
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 11,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '$currentStep/$_finishSteps',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(width: 4),
                Text(
                  isWinner ? '🏆' : '🏁',
                  style: const TextStyle(fontSize: 13),
                ),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(6),
              child: LinearProgressIndicator(
                value: progress,
                minHeight: 6,
                backgroundColor: Colors.black38,
                valueColor: AlwaysStoppedAnimation<Color>(houseColor),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildResultBanner() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: _didWinLastRound
            ? AppColors.gemEmerald.withValues(alpha: 0.22)
            : Colors.white.withValues(alpha: 0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _didWinLastRound
              ? AppColors.goldCoin
              : Colors.white.withValues(alpha: 0.16),
        ),
      ),
      child: Text(
        _resultBannerText!,
        textAlign: TextAlign.center,
        style: TextStyle(
          color: _didWinLastRound ? AppColors.goldCoin : Colors.white,
          fontSize: 12,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }

  Widget _buildLowBalancePrompt() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: const Color(0xFFEF4444).withValues(alpha: 0.16),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: const Color(0xFFEF4444).withValues(alpha: 0.45),
        ),
      ),
      child: Row(
        children: [
          const Icon(
            Icons.account_balance_wallet_outlined,
            color: Color(0xFFFCA5A5),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Need $_selectedStake coins to roll. Recharge to continue!',
              style: const TextStyle(
                color: Color(0xFFFEE2E2),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          const SizedBox(width: 8),
          GestureDetector(
            onTap: () {
              if (widget.onRechargeTap != null) {
                widget.onRechargeTap!();
              }
            },
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
              decoration: BoxDecoration(
                color: AppColors.goldCoin,
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Text(
                'Recharge',
                style: TextStyle(
                  color: Colors.black87,
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInlineNotice() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.amber.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.amber.withValues(alpha: 0.4)),
      ),
      child: Text(
        _inlineNotice!,
        textAlign: TextAlign.center,
        style: const TextStyle(
          color: Colors.amberAccent,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }

  Widget _buildStakeChips() {
    return Row(
      children: _stakeChips.map((chip) {
        final isSelected = _selectedStake == chip;
        return Expanded(
          child: GestureDetector(
            onTap: _isRolling
                ? null
                : () {
                    setState(() {
                      _selectedStake = chip;
                      _showLowBalancePrompt = false;
                    });
                  },
            child: Container(
              margin: EdgeInsets.only(right: chip == _stakeChips.last ? 0 : 8),
              padding: const EdgeInsets.symmetric(vertical: 8),
              decoration: BoxDecoration(
                color: isSelected
                    ? AppColors.goldCoin
                    : const Color(0xFF063025),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: isSelected
                      ? AppColors.goldCoin
                      : Colors.white.withValues(alpha: 0.14),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const RoyalCoinIcon(size: 13),
                  const SizedBox(width: 4),
                  Text(
                    '$chip',
                    style: TextStyle(
                      color: isSelected ? Colors.black87 : Colors.white,
                      fontSize: 12,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildPlayButton() {
    final selectedHouseName = _houses[_selectedHouse]['name'] as String;
    return GestureDetector(
      onTap: _isRolling ? null : _startLudoRound,
      child: Container(
        height: 48,
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: _isRolling
                ? const [Color(0xFF0F7658), Color(0xFF065F46)]
                : const [Color(0xFF10B981), Color(0xFF059669)],
          ),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: AppColors.goldCoin.withValues(alpha: 0.65),
          ),
          boxShadow: [
            BoxShadow(
              color: AppColors.gemEmerald.withValues(alpha: 0.35),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        alignment: Alignment.center,
        child: Text(
          _isRolling
              ? '🎲 Rolling Dice...'
              : '🎲 Roll & Play Ludo ($selectedHouseName • $_selectedStake)',
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w900,
          ),
        ),
      ),
    );
  }
}
