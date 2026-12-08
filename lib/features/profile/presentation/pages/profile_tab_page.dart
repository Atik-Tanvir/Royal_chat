import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/config/auth_session_manager.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/currency_constants.dart';
import '../widgets/account_verification_sheet.dart';
import '../../../../core/widgets/custom_avatar.dart';
import '../../../../core/widgets/royal_brand_logo.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../../../../core/widgets/gemgala_background.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';
import '../bloc/profile_state.dart';
import '../../domain/entities/user_profile.dart';
import '../widgets/wallet_card_widget.dart';
import '../widgets/signin_reward_dialog.dart';
import 'coins_wallet_page.dart';
import 'user_detail_page.dart';
import 'wallet_transactions_page.dart';
import '../widgets/diamond_conversion_sheet.dart';
import '../../../leaderboard/presentation/pages/leaderboard_page.dart';
import 'account_security_page.dart';
import 'invite_friends_page.dart';
import 'task_center_page.dart';
import 'backpack_store_page.dart';
import '../../../moments/presentation/pages/social_profile_page.dart';
import '../widgets/edit_profile_sheet.dart';
import '../widgets/payout_methods_sheet.dart';
import '../../../../core/services/payout_methods_service.dart';
import '../../../../core/services/security_guard_service.dart';
import '../../../../core/widgets/payment_method_logo.dart';

class ProfileTabPage extends StatelessWidget {
  const ProfileTabPage({super.key});

  @override
  Widget build(BuildContext context) {
    return GemgalaBackground(
      child: BlocBuilder<ProfileBloc, ProfileState>(
        builder: (context, state) {
          final profile = state.profile;

          return SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildProfileHeader(context, profile),
                const SizedBox(height: 20),
                _buildSocialStats(profile),
                const SizedBox(height: 24),
                _buildWalletSection(context, profile),
                const SizedBox(height: 16),
                _buildFirstRechargeBanner(context),
                const SizedBox(height: 16),
                _buildGemgalaFeatureRow(context),
                const SizedBox(height: 20),
                _buildMenuList(context),
                const SizedBox(height: 24),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildProfileHeader(BuildContext context, UserProfile profile) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => UserDetailPage(
              username: profile.nickname,
              userId: profile.userId,
              countryFlag: profile.countryFlag,
              countryName: profile.country,
            ),
          ),
        );
      },
      child: Row(
        children: [
          // Avatar with Royal VIP Frame
          CustomAvatar(
            imageUrl: profile.avatarUrl,
            radius: 36,
            hasVipFrame: true,
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        profile.nickname,
                        style: AppTextStyles.headerMedium.copyWith(
                          fontSize: 18,
                          fontWeight: FontWeight.bold,
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    const SizedBox(width: 4),
                    const Icon(Icons.chevron_right, color: Colors.white60, size: 20),
                    const Spacer(),
                    InkWell(
                      onTap: () => EditProfileSheet.show(context),
                      borderRadius: BorderRadius.circular(12),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: AppColors.goldCoin.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: AppColors.goldCoin.withValues(alpha: 0.5), width: 1),
                        ),
                        child: const Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.edit_rounded, color: AppColors.goldCoin, size: 12),
                            SizedBox(width: 4),
                            Text(
                              'Edit',
                              style: TextStyle(
                                color: AppColors.goldCoin,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                // Badges row: Country, Gender/Age, Language, Level, VIP
                Wrap(
                  spacing: 6,
                  runSpacing: 4,
                  children: [
                    _buildPillBadge(
                      color: const Color(0xFF137752),
                      label: '${profile.countryFlag} ${profile.country}',
                    ),
                    _buildPillBadge(
                      color: const Color(0xFF1976D2),
                      label: profile.gender,
                    ),
                    _buildPillBadge(
                      color: const Color(0xFF5B21B6),
                      label: '🌐 ${profile.language}',
                    ),
                    _buildDiamondBadge('LV${profile.level}'),
                    _buildVipBadge(),
                  ],
                ),
                if (profile.userId.isNotEmpty) ...[
                  const SizedBox(height: 4),
                  Text(
                    'ID: ${profile.userId}',
                    style: const TextStyle(color: Colors.white54, fontSize: 10, fontFamily: 'monospace'),
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPillBadge({
    required Color color,
    required String label,
    IconData? icon,
    Color? iconColor,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.7),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.white.withOpacity(0.2)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 8, color: iconColor ?? Colors.white),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 10,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDiamondBadge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: const Color(0xFF37474F),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.gemCyan, width: 0.8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.diamond, size: 10, color: AppColors.gemCyan),
          const SizedBox(width: 2),
          Text(
            text,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 9,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildVipBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFFDF00), Color(0xFFF59E0B)],
        ),
        borderRadius: BorderRadius.circular(10),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RoyalBrandLogo(size: 13),
          SizedBox(width: 3),
          Text(
            'VIP',
            style: TextStyle(
              color: Colors.black,
              fontSize: 9,
              fontWeight: FontWeight.w900,
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSocialStats(UserProfile profile) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceAround,
      children: [
        _buildStatItem('${profile.friendsCount}', 'Friends'),
        _buildStatItem('${profile.followingCount}', 'Following'),
        _buildStatItem('${profile.fansCount}', 'Fans'),
        _buildStatItem('${profile.visitorsCount}', 'Visitors'),
      ],
    );
  }

  Widget _buildStatItem(String count, String label) {
    return Column(
      children: [
        Text(
          count,
          style: AppTextStyles.statNumber.copyWith(fontSize: 18),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          style: AppTextStyles.caption.copyWith(color: Colors.white70),
        ),
      ],
    );
  }

  Widget _buildWalletSection(BuildContext context, UserProfile profile) {
    final withdrawableUsd = CurrencyConstants.diamondsToUsd(profile.gemBalance);
    final coinsUsd = CurrencyConstants.redCoinsToUsd(profile.coinBalance);
    final totalUsd = withdrawableUsd + coinsUsd;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              'My Wallet',
              style: AppTextStyles.titleBold.copyWith(fontSize: 17),
            ),
            GestureDetector(
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => const WalletTransactionsPage(initialTabIndex: 0),
                  ),
                );
              },
              child: const Row(
                children: [
                  Icon(Icons.receipt_long_rounded, color: AppColors.goldCoin, size: 16),
                  SizedBox(width: 4),
                  Text(
                    'Records',
                    style: TextStyle(
                      color: AppColors.goldCoin,
                      fontSize: 13,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            WalletCardWidget(
              type: WalletCardType.gem,
              amount: profile.formattedGems,
              subLabel: 'Withdrawable • \$${withdrawableUsd.toStringAsFixed(2)}',
              onTap: () {
                _showWithdrawModal(context);
              },
            ),
            const SizedBox(width: 12),
            WalletCardWidget(
              type: WalletCardType.coin,
              amount: profile.formattedCoins,
              subLabel: 'Red Coins • \$${coinsUsd.toStringAsFixed(2)}',
              onTap: () {
                Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
                );
              },
            ),
          ],
        ),
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
          decoration: BoxDecoration(
            color: Colors.black.withValues(alpha: 0.28),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.35)),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Total Balance',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  Text(
                    '\$${totalUsd.toStringAsFixed(2)} USD',
                    style: const TextStyle(
                      color: AppColors.gemCyan,
                      fontSize: 15,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 6),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Flexible(
                    child: Text(
                      'Diamonds (Withdrawable): \$${withdrawableUsd.toStringAsFixed(2)}',
                      style: const TextStyle(
                        color: AppColors.gemEmerald,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Flexible(
                    child: Text(
                      'Red Coins (Non-withdrawable): \$${coinsUsd.toStringAsFixed(2)}',
                      textAlign: TextAlign.end,
                      style: const TextStyle(
                        color: AppColors.goldCoin,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                '90 Red Coins = 1 💎 • 10,000 💎 = \$1.00 USD',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildFirstRechargeBanner(BuildContext context) {
    return GestureDetector(
      onTap: () {
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CoinsWalletPage()),
        );
      },
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF6E40), Color(0xFFFF3D00)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(18),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF3D00).withOpacity(0.35),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(
                  'First Recharge +75%',
                  style: AppTextStyles.titleBold.copyWith(
                    color: Colors.white,
                    fontStyle: FontStyle.italic,
                    fontSize: 16,
                  ),
                ),
                const SizedBox(width: 6),
                const RoyalCoinIcon(size: 16),
              ],
            ),
            const SizedBox(height: 12),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceAround,
              children: [
                _buildBundleItem(icon: Icons.card_giftcard, label: '\$1', isSpecial: true),
                const Text('+', style: TextStyle(color: Colors.white70, fontSize: 18)),
                _buildBundleItem(customIcon: const RoyalCoinIcon(size: 22), label: '1.57M'),
                const Text('+', style: TextStyle(color: Colors.white70, fontSize: 18)),
                _buildBundleItem(icon: Icons.diamond, label: 'LV1'),
                const Text('+', style: TextStyle(color: Colors.white70, fontSize: 18)),
                _buildBundleItem(icon: Icons.circle_outlined, label: 'Frame'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBundleItem({IconData? icon, Widget? customIcon, required String label, bool isSpecial = false}) {
    return Container(
      width: 60,
      height: 60,
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.9),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          customIcon ?? Icon(icon, color: isSpecial ? AppColors.accentRed : AppColors.goldCoin, size: 22),
          const SizedBox(height: 2),
          Text(
            label,
            style: TextStyle(
              color: isSpecial ? AppColors.accentRed : Colors.black87,
              fontSize: 11,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  
  Widget _buildGemgalaFeatureRow(BuildContext context) {
    return Row(
      children: [
        _buildFeatureCard(
          context: context,
          icon: Icons.assignment_turned_in_rounded,
          title: 'Tasks',
          subtitle: 'Chests 🎁',
          color: const Color(0xFF00E676),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const TaskCenterPage()),
            );
          },
        ),
        const SizedBox(width: 10),
        _buildFeatureCard(
          context: context,
          icon: Icons.currency_exchange_rounded,
          title: 'Convert',
          subtitle: '🪙 ↔ 💎',
          color: const Color(0xFFF59E0B),
          onTap: () {
            DiamondConversionSheet.show(context);
          },
        ),
        const SizedBox(width: 10),
        _buildFeatureCard(
          context: context,
          icon: Icons.storefront_rounded,
          title: 'Store',
          subtitle: 'Rides 👑',
          color: const Color(0xFF00E5FF),
          onTap: () {
            Navigator.push(
              context,
              MaterialPageRoute(builder: (_) => const BackpackStorePage()),
            );
          },
        ),
      ],
    );
  }

  Widget _buildFeatureCard({
    required BuildContext context,
    required IconData icon,
    required String title,
    required String subtitle,
    required Color color,
    required VoidCallback onTap,
  }) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                color.withValues(alpha: 0.18),
                const Color(0xFF071C15),
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: color.withValues(alpha: 0.35), width: 1.2),
            boxShadow: [
              BoxShadow(
                color: color.withValues(alpha: 0.12),
                blurRadius: 8,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: color.withValues(alpha: 0.2),
                  shape: BoxShape.circle,
                  border: Border.all(color: color.withValues(alpha: 0.4), width: 1),
                ),
                child: Icon(icon, color: color, size: 22),
              ),
              const SizedBox(height: 8),
              Text(
                title,
                style: const TextStyle(
                  color: Colors.white,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.w600,
                  fontSize: 10,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMenuList(BuildContext context) {
    return Material(
      color: Colors.black12,
      borderRadius: BorderRadius.circular(16),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          _buildMenuItem(
            icon: Icons.dynamic_feed_rounded,
            iconColor: AppColors.accentOrange,
            title: 'My Social Profile (Posts & Photos)',
            trailingWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.accentOrange.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.accentOrange, width: 0.8),
                  ),
                  child: const Text(
                    'Moments',
                    style: TextStyle(color: AppColors.accentOrange, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SocialProfilePage()),
              );
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.receipt_long_rounded,
            iconColor: AppColors.goldCoin,
            title: 'Wallet Records & History',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const WalletTransactionsPage(initialTabIndex: 0),
                ),
              );
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.account_balance_wallet_rounded,
            iconColor: AppColors.gemCyan,
            title: 'Withdrawal',
            trailingWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                  decoration: BoxDecoration(
                    color: AppColors.gemEmerald.withValues(alpha: 0.15),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(color: AppColors.gemEmerald, width: 0.8),
                  ),
                  child: const Text(
                    'Min \$5.00',
                    style: TextStyle(color: AppColors.gemEmerald, fontSize: 10, fontWeight: FontWeight.bold),
                  ),
                ),
                const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
              ],
            ),
            onTap: () => _showWithdrawModal(context),
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.account_balance_wallet_outlined,
            iconColor: AppColors.gemEmerald,
            title: 'Payout Methods (Default & Saved)',
            onTap: () async {
              final existing = await PayoutMethodsService.loadBoundAccounts();
              if (!context.mounted) return;
              final chosen = await PayoutMethodsSheet.show(
                context,
                initialAccounts: existing,
              );
              if (chosen != null && context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      '${chosen.methodName} saved${chosen.isDefault ? ' & set as Default' : ''}',
                    ),
                    backgroundColor: AppColors.gemEmerald,
                  ),
                );
              }
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.person_add_rounded,
            iconColor: AppColors.gemEmerald,
            title: 'Invite Friends',
            trailingWidget: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  '10K 💎 / 👤',
                  style: AppTextStyles.caption.copyWith(color: AppColors.gemEmerald, fontWeight: FontWeight.bold),
                ),
                const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
              ],
            ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const InviteFriendsPage(),
                ),
              );
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.verified_user_rounded,
            iconColor: AppColors.gemCyan,
            title: 'Rankings & Leaderboard',
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(
                  builder: (_) => const LeaderboardPage(initialTabIndex: 0),
                ),
              );
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.event_note_rounded,
            iconColor: AppColors.accentOrange,
            title: 'Daily Check-in Rewards',
            onTap: () {
              SignInRewardDialog.show(context);
            },
          ),
          Divider(color: Colors.white.withOpacity(0.06), height: 1),
          _buildMenuItem(
            icon: Icons.security_rounded,
            iconColor: Colors.white70,
            title: 'Account & Security',
            trailingWidget: AuthSessionManager.isAccountVerified
                ? null
                : Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.2),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color:
                                const Color(0xFFF59E0B).withValues(alpha: 0.55),
                          ),
                        ),
                        child: const Text(
                          'Verify',
                          style: TextStyle(
                            color: Color(0xFFF59E0B),
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      const Icon(Icons.chevron_right,
                          color: Colors.white54, size: 20),
                    ],
                  ),
            onTap: () {
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AccountSecurityPage()),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildMenuItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    Widget? trailingWidget,
    required VoidCallback onTap,
  }) {
    return ListTile(
      onTap: onTap,
      leading: Container(
        width: 36,
        height: 36,
        decoration: BoxDecoration(
          color: iconColor.withOpacity(0.15),
          shape: BoxShape.circle,
        ),
        child: Icon(icon, color: iconColor, size: 20),
      ),
      title: Text(
        title,
        style: AppTextStyles.bodyLarge.copyWith(color: Colors.white, fontWeight: FontWeight.w500),
      ),
      trailing: trailingWidget ?? const Icon(Icons.chevron_right, color: Colors.white54, size: 20),
    );
  }

  void _showWithdrawModal(BuildContext context) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => const _WithdrawalModalSheet(),
    );
  }
}

class _WithdrawalModalSheet extends StatefulWidget {
  const _WithdrawalModalSheet();

  @override
  State<_WithdrawalModalSheet> createState() => _WithdrawalModalSheetState();
}

class _WithdrawalModalSheetState extends State<_WithdrawalModalSheet> {
  String _selectedGateway = 'bKash';
  final TextEditingController _accountController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _bankNameController = TextEditingController();
  final TextEditingController _usdController = TextEditingController(text: '5.00');
  List<BoundPayoutAccount> _boundAccounts = [];
  bool _saveAsDefault = true;
  bool _isSubmitting = false;
  String? _securityError;

  @override
  void initState() {
    super.initState();
    _loadSavedMethods();
  }

  BoundPayoutAccount? get _defaultAccount {
    for (final a in _boundAccounts) {
      if (a.isDefault) return a;
    }
    return null;
  }

  Future<void> _loadSavedMethods() async {
    final loaded = await PayoutMethodsService.loadBoundAccounts();
    if (!mounted) return;
    setState(() {
      _boundAccounts = loaded;
      final def = _defaultAccount;
      if (def != null) {
        _selectedGateway = def.methodName;
        _applyBoundAccountFields(def);
      }
    });
  }

  Future<void> _openPayoutMethodsSheet() async {
    final chosen = await PayoutMethodsSheet.show(
      context,
      initialAccounts: _boundAccounts,
      selectedMethod: _selectedGateway,
    );
    await _loadSavedMethods();
    if (chosen != null && mounted) {
      setState(() {
        _selectedGateway = chosen.methodName;
        _applyBoundAccountFields(chosen);
      });
    }
  }

  BoundPayoutAccount? _boundFor(String method) {
    for (final a in _boundAccounts) {
      if (a.methodName.toLowerCase() == method.toLowerCase()) return a;
    }
    return null;
  }

  void _applyBoundAccountFields(BoundPayoutAccount? bound) {
    if (bound != null) {
      _accountController.text = bound.accountNumber;
      _nameController.text = bound.holderName;
      _bankNameController.text = bound.bankName;
      _saveAsDefault = bound.isDefault;
    } else {
      _accountController.clear();
      _bankNameController.clear();
      _saveAsDefault = _boundAccounts.isEmpty;
    }
  }

  @override
  void dispose() {
    _accountController.dispose();
    _nameController.dispose();
    _bankNameController.dispose();
    _usdController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final currentGems = state.profile.gemBalance;
        final currentCoins = state.profile.coinBalance;
        final double availableUsd = CurrencyConstants.diamondsToUsd(currentGems);
        final double maxWithdrawableUsd = (currentGems / 100.0).floorToDouble() / 100.0;
        final double coinsUsd = CurrencyConstants.redCoinsToUsd(currentCoins);
        final double totalUsd = availableUsd + coinsUsd;

        final spec = PayoutMethodsService.specFor(_selectedGateway);
        final double usdAmount = double.tryParse(_usdController.text.trim()) ?? 0.0;
        final double gemsToWithdraw = CurrencyConstants.usdToDiamonds(usdAmount).roundToDouble();
        final double localCurrencyAmount = usdAmount * spec.usdExchangeRate;
        final String localCurrencySymbol = spec.currencySymbol;
        final String localCurrencyCode = spec.currencyCode;
        final bool hasMinBalance = currentGems >= CurrencyConstants.minWithdrawalDiamonds;
        final bool isAccountVerified = AuthSessionManager.isAccountVerified;
        final defaultAcc = _defaultAccount;
        final bool hasDefaultMethod = defaultAcc != null;
        final bool canSubmit =
            hasMinBalance && hasDefaultMethod && isAccountVerified && !_isSubmitting;

        final isUsdOrCrypto = spec.currencyCode == 'USD' || spec.currencyCode == 'USDT';
        final formattedLocal = isUsdOrCrypto
            ? '$localCurrencySymbol${localCurrencyAmount.toStringAsFixed(2)} $localCurrencyCode'
            : '$localCurrencySymbol${localCurrencyAmount.toStringAsFixed(0)} $localCurrencyCode';

        return Padding(
          padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(22),
              decoration: const BoxDecoration(
                color: AppColors.dialogSurface,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Row(
                        children: [
                          const Icon(Icons.account_balance_wallet_rounded, color: AppColors.gemCyan, size: 22),
                          const SizedBox(width: 8),
                          Text('Withdraw Cash (\$ USD)', style: AppTextStyles.titleBold.copyWith(color: AppColors.gemCyan)),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  // Total Account Balance & Withdrawable Balance Card
                  Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.35)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Total Account Balance:',
                              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '\$${totalUsd.toStringAsFixed(2)} USD',
                              style: const TextStyle(color: AppColors.goldCoin, fontWeight: FontWeight.w900, fontSize: 14),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Diamonds (Withdrawable):',
                              style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.w600),
                            ),
                            Text(
                              '\$${availableUsd.toStringAsFixed(2)} USD (${currentGems.toInt()} 💎)',
                              style: const TextStyle(color: AppColors.gemCyan, fontWeight: FontWeight.bold, fontSize: 13),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            const Text(
                              'Red Coins (Non-withdrawable):',
                              style: TextStyle(color: Colors.white54, fontSize: 11, fontWeight: FontWeight.w500),
                            ),
                            Text(
                              '${state.profile.formattedCoins} (~\$${coinsUsd.toStringAsFixed(2)})',
                              style: const TextStyle(color: AppColors.goldCoin, fontWeight: FontWeight.w600, fontSize: 11),
                            ),
                          ],
                        ),
                        const SizedBox(height: 6),
                        const Text(
                          'Red Coins are non-withdrawable directly. Cashouts use Withdrawable Diamonds earned from host gifts/calls or converted at 90 Red Coins = 1 💎.',
                          style: TextStyle(color: Colors.white54, fontSize: 10, height: 1.3),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Quick Action Bar: Convert Red Coins -> Diamonds & Payout History
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppColors.gemCyan,
                            side: const BorderSide(color: AppColors.gemCyan),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 6),
                          ),
                          icon: const Icon(Icons.currency_exchange_rounded, size: 16),
                          label: const Text(
                            'Convert Red Coins → Diamonds',
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold),
                            overflow: TextOverflow.ellipsis,
                          ),
                          onPressed: () {
                            Navigator.pop(context);
                            DiamondConversionSheet.show(context, initialTab: 0);
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          foregroundColor: AppColors.goldCoin,
                          side: const BorderSide(color: AppColors.goldCoin),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                          padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 10),
                        ),
                        icon: const Icon(Icons.history_rounded, size: 16),
                        label: const Text('History', style: TextStyle(fontSize: 11, fontWeight: FontWeight.bold)),
                        onPressed: () {
                          Navigator.pop(context);
                          Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => const WalletTransactionsPage(initialTabIndex: 2),
                            ),
                          );
                        },
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),

                  // Require Account Verification (Google / Email / Phone)
                  if (!isAccountVerified)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: const Color(0xFFF59E0B).withValues(alpha: 0.7),
                          width: 1.2,
                        ),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.verified_user_rounded,
                                  color: Color(0xFFF59E0B), size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Account Verification Required: Verify via Google, Email, or Phone before requesting a withdrawal.',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF59E0B),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.security_rounded, size: 18),
                            label: const Text(
                              'Verify Account Now (Google / Email / Phone)',
                              style: TextStyle(
                                  fontWeight: FontWeight.w900, fontSize: 12),
                            ),
                            onPressed: () async {
                              final ok =
                                  await AccountVerificationSheet.show(context);
                              if (ok && context.mounted) {
                                context
                                    .read<ProfileBloc>()
                                    .add(LoadUserProfileEvent());
                                setState(() {});
                              }
                            },
                          ),
                        ],
                      ),
                    ),

                  // Require Default Payout Method Notice
                  if (!hasDefaultMethod)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF59E0B).withValues(alpha: 0.14),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(color: const Color(0xFFF59E0B).withValues(alpha: 0.65), width: 1.2),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.account_balance_rounded, color: Color(0xFFF59E0B), size: 20),
                              SizedBox(width: 10),
                              Expanded(
                                child: Text(
                                  'Set a default payout method first before submitting a withdrawal request',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    height: 1.35,
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          ElevatedButton.icon(
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFF59E0B),
                              foregroundColor: Colors.black,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                            ),
                            icon: const Icon(Icons.add_card_rounded, size: 18),
                            label: const Text(
                              'Add & Set Default Method',
                              style: TextStyle(fontWeight: FontWeight.w900, fontSize: 13),
                            ),
                            onPressed: _openPayoutMethodsSheet,
                          ),
                        ],
                      ),
                    ),

                  // Under-minimum balance warning
                  if (!hasMinBalance)
                    Container(
                      margin: const EdgeInsets.only(bottom: 14),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.5)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.warning_amber_rounded, color: Colors.redAccent, size: 20),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Minimum payout is \$${CurrencyConstants.minWithdrawalUsd.toStringAsFixed(2)} USD (${CurrencyConstants.minWithdrawalDiamonds.toInt()} Diamonds = 4,500,000 Red Coins equiv.). Your withdrawable balance is \$${availableUsd.toStringAsFixed(2)} (${currentGems.toInt()} 💎). Earn Diamonds via host gifts/calls or convert Red Coins (90:1) first.',
                              style: const TextStyle(color: Colors.white, fontSize: 12, height: 1.3),
                            ),
                          ),
                        ],
                      ),
                    ),

                  // Unified Payment Method Dropdown (Official Logos, Saved & Default support)
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Payment Method', style: TextStyle(color: Colors.white70, fontSize: 12, fontWeight: FontWeight.bold)),
                      GestureDetector(
                        onTap: _openPayoutMethodsSheet,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                          decoration: BoxDecoration(
                            color: AppColors.gemEmerald.withValues(alpha: 0.18),
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: AppColors.gemEmerald.withValues(alpha: 0.5)),
                          ),
                          child: const Text(
                            'Manage / Set Default',
                            style: TextStyle(
                              color: AppColors.gemEmerald,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    value: PayoutMethodsService.allMethods.any((m) => m.name == _selectedGateway)
                        ? _selectedGateway
                        : 'bKash',
                    isExpanded: true,
                    dropdownColor: const Color(0xFF0A241D),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 14),
                    decoration: InputDecoration(
                      filled: true,
                      fillColor: Colors.black26,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white24),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: Colors.white24),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: const BorderSide(color: AppColors.gemEmerald, width: 1.5),
                      ),
                    ),
                    items: PayoutMethodsService.allMethods.map((m) {
                      final bound = _boundFor(m.name);
                      return DropdownMenuItem<String>(
                        value: m.name,
                        child: Row(
                          children: [
                            PaymentMethodLogo(methodName: m.name, size: 28),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                m.name,
                                style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 13),
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                            if (bound?.isDefault == true)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: AppColors.gemEmerald.withValues(alpha: 0.25),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'DEFAULT',
                                  style: TextStyle(color: AppColors.gemEmerald, fontSize: 9, fontWeight: FontWeight.w900),
                                ),
                              )
                            else if (bound != null)
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                                decoration: BoxDecoration(
                                  color: Colors.white12,
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: const Text(
                                  'SAVED',
                                  style: TextStyle(color: Colors.white70, fontSize: 9, fontWeight: FontWeight.bold),
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                    onChanged: (val) {
                      if (val != null) {
                        setState(() {
                          _selectedGateway = val;
                          _applyBoundAccountFields(_boundFor(val));
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),

                  if (spec.requiresBankName) ...[
                    TextField(
                      controller: _bankNameController,
                      style: const TextStyle(color: Colors.white),
                      decoration: InputDecoration(
                        labelText: 'Bank Name (PKR Bank Transfer)',
                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                        hintText: 'e.g. Meezan Bank, HBL, UBL, Bank Alfalah',
                        hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],

                  // Account / Wallet / UPI Input
                  TextField(
                    controller: _accountController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: spec.accountLabel,
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      hintText: spec.accountHint,
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 10),

                  // Account Holder Name
                  TextField(
                    controller: _nameController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      labelText: 'Account Holder Full Name',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      hintText: 'Enter name registered with $_selectedGateway',
                      hintStyle: const TextStyle(color: Colors.white24, fontSize: 12),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 6),

                  // Default & Save toggle
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    dense: true,
                    activeThumbColor: AppColors.gemEmerald,
                    title: Text(
                      'Save & Set $_selectedGateway as Default',
                      style: const TextStyle(color: Colors.white, fontSize: 12, fontWeight: FontWeight.bold),
                    ),
                    subtitle: const Text(
                      'Admin will pay to this saved account by default',
                      style: TextStyle(color: Colors.white54, fontSize: 10),
                    ),
                    value: _saveAsDefault,
                    onChanged: (v) => setState(() => _saveAsDefault = v),
                  ),
                  const SizedBox(height: 6),

                  // Withdrawal Amount ($ USD) Input + MAX button
                  TextField(
                    controller: _usdController,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                    onChanged: (_) => setState(() {}),
                    decoration: InputDecoration(
                      labelText: 'Withdrawal Amount (\$ USD • Min \$${CurrencyConstants.minWithdrawalUsd.toStringAsFixed(2)})',
                      labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                      prefixText: '\$ ',
                      prefixStyle: const TextStyle(color: AppColors.gemEmerald, fontWeight: FontWeight.bold, fontSize: 15),
                      suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                      suffixIcon: Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(8),
                          onTap: () {
                            setState(() {
                              _usdController.text = maxWithdrawableUsd.toStringAsFixed(2);
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.gemEmerald,
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: const Text(
                              'MAX',
                              style: TextStyle(
                                color: Colors.black,
                                fontWeight: FontWeight.w900,
                                fontSize: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                      helperText:
                          '${gemsToWithdraw.toInt()} 💎  ≈  $formattedLocal (1 USD = 10,000 💎 • ${spec.feeLabel})',
                      helperStyle: const TextStyle(color: Color(0xFF10B981), fontWeight: FontWeight.bold),
                      filled: true,
                      fillColor: Colors.black26,
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                  ),
                  const SizedBox(height: 8),

                  // Owner note info
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: Colors.black12,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: Text(
                      '📌 All withdrawals enter Pending / Under Review for manual Admin approval after IP/VPN, device & ledger audit. Admin will transfer $formattedLocal to your $_selectedGateway account (${spec.arrivalLabel}). Minimum threshold is strictly \$${CurrencyConstants.minWithdrawalUsd.toStringAsFixed(2)} USD (50,000 Diamonds).',
                      style: const TextStyle(color: Colors.white54, fontSize: 11),
                    ),
                  ),
                  if (_securityError != null) ...[
                    const SizedBox(height: 12),
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withValues(alpha: 0.16),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.redAccent.withValues(alpha: 0.7)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.gpp_bad_rounded, color: Colors.redAccent, size: 18),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              _securityError!,
                              style: const TextStyle(
                                color: Colors.redAccent,
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const SizedBox(height: 16),

                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: canSubmit ? AppColors.gemEmerald : Colors.white24,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    onPressed: !canSubmit
                        ? null
                        : () async {
                            final usd = double.tryParse(_usdController.text.trim()) ?? 0.0;
                            if (usd < CurrencyConstants.minWithdrawalUsd) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Minimum withdrawal is strictly \$5.00 USD (50,000 Diamonds)'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                              return;
                            }

                            final gems = CurrencyConstants.usdToDiamonds(usd).roundToDouble();

                            final validationErr = PayoutMethodsService.validateAccount(
                              methodName: _selectedGateway,
                              accountNumber: _accountController.text,
                              holderName: _nameController.text,
                              bankName: _bankNameController.text,
                            );
                            if (validationErr != null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(validationErr),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                              return;
                            }

                            if (currentGems < gems) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    'Insufficient diamond balance. Max withdrawable is \$${maxWithdrawableUsd.toStringAsFixed(2)} (${currentGems.toInt()} 💎).',
                                  ),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                              return;
                            }

                            setState(() {
                              _isSubmitting = true;
                              _securityError = null;
                            });

                            final secCheck = await SecurityGuardService.precheckAction(
                              action: 'withdrawal',
                              userId: state.profile.userId,
                            );
                            if (!context.mounted) return;

                            if (!secCheck.allowed) {
                              final errMsg = secCheck.reason ??
                                  'Withdrawal blocked by security policy.';
                              setState(() {
                                _isSubmitting = false;
                                _securityError = errMsg;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('⛔ $errMsg'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                              return;
                            }

                            final accountNum = _accountController.text.trim();
                            final holderName = _nameController.text.trim();
                            final bankName = _bankNameController.text.trim();

                            // Persist saved payout account & optional default flag
                            await PayoutMethodsService.saveBoundAccount(
                              BoundPayoutAccount(
                                methodName: _selectedGateway,
                                accountNumber: accountNum,
                                holderName: holderName,
                                bankName: bankName,
                                isDefault: _saveAsDefault,
                                updatedAt: DateTime.now(),
                              ),
                            );

                            if (!context.mounted) return;
                            final fullAccInfo = bankName.isNotEmpty
                                ? '$accountNum [Bank: $bankName]'
                                : accountNum;

                            context.read<ProfileBloc>().add(
                                  WithdrawGemsEvent(
                                    gems,
                                    gateway: _selectedGateway,
                                    accountNumber: fullAccInfo,
                                    accountName: holderName,
                                  ),
                                );

                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('Withdrawal request for \$${usd.toStringAsFixed(2)} USD via $_selectedGateway submitted!'),
                                backgroundColor: AppColors.gemEmerald,
                                action: SnackBarAction(
                                  label: 'Track Status',
                                  textColor: Colors.white,
                                  onPressed: () {
                                    Navigator.push(
                                      context,
                                      MaterialPageRoute(
                                        builder: (_) => const WalletTransactionsPage(initialTabIndex: 2),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            );
                          },
                    child: Text(
                      _isSubmitting
                          ? 'Running Security Check...'
                          : !isAccountVerified
                              ? 'Verify Google, Email or Phone First'
                              : !hasDefaultMethod
                                  ? 'Set Default Payout Method First'
                                  : !hasMinBalance
                                      ? 'Requires at least \$5.00 USD (50,000 💎)'
                                      : 'Submit Withdrawal Request (\$${usdAmount.toStringAsFixed(2)})',
                      style: TextStyle(
                        color: canSubmit ? Colors.black : Colors.white60,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
