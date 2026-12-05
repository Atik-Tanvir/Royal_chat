import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../../core/constants/app_colors.dart';
import '../../../../core/constants/app_text_styles.dart';
import '../../../../core/constants/currency_constants.dart';
import '../../../../core/widgets/royal_coin_icon.dart';
import '../bloc/profile_bloc.dart';
import '../bloc/profile_event.dart';
import '../bloc/profile_state.dart';

class DiamondConversionSheet extends StatefulWidget {
  final int initialTab;

  const DiamondConversionSheet({super.key, this.initialTab = 0});

  static void show(BuildContext context, {int initialTab = 0}) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (_) => DiamondConversionSheet(initialTab: initialTab),
    );
  }

  @override
  State<DiamondConversionSheet> createState() => _DiamondConversionSheetState();
}

class _DiamondConversionSheetState extends State<DiamondConversionSheet> {
  final TextEditingController _customCoinsController = TextEditingController();
  final TextEditingController _customGemsController = TextEditingController();
  late int _activeTab; // 0 = Red Coins -> Diamonds, 1 = Diamonds -> Red Coins
  int _selectedCoinPresetIndex = 0;
  int _selectedGemPresetIndex = 0;

  // Red Coins -> Diamonds presets (90 Red Coins = 1 Diamond)
  final List<Map<String, dynamic>> _coinToGemPresets = const [
    {'coins': 9000.0, 'gems': 100.0, 'label': '9,000', 'gemLabel': '100', 'usd': ''},
    {'coins': 45000.0, 'gems': 500.0, 'label': '45,000', 'gemLabel': '500', 'usd': ''},
    {'coins': 90000.0, 'gems': 1000.0, 'label': '90,000', 'gemLabel': '1,000', 'usd': ''},
    {'coins': 450000.0, 'gems': 5000.0, 'label': '450,000', 'gemLabel': '5,000', 'usd': ''},
    {'coins': 900000.0, 'gems': 10000.0, 'label': '900,000', 'gemLabel': '10,000', 'usd': '\$1.00'},
    {'coins': 4500000.0, 'gems': 50000.0, 'label': '4,500,000', 'gemLabel': '50,000', 'usd': '\$5.00'},
  ];

  // Diamonds -> Red Coins presets (1 Diamond = 90 Red Coins)
  final List<Map<String, dynamic>> _gemToCoinPresets = const [
    {'gems': 500.0, 'coins': 45000.0, 'label': '500', 'coinLabel': '45,000', 'usd': ''},
    {'gems': 1000.0, 'coins': 90000.0, 'label': '1,000', 'coinLabel': '90,000', 'usd': ''},
    {'gems': 5000.0, 'coins': 450000.0, 'label': '5,000', 'coinLabel': '450,000', 'usd': ''},
    {'gems': 10000.0, 'coins': 900000.0, 'label': '10,000', 'coinLabel': '900,000', 'usd': '\$1.00'},
    {'gems': 50000.0, 'coins': 4500000.0, 'label': '50,000', 'coinLabel': '4,500,000', 'usd': '\$5.00'},
  ];

  @override
  void initState() {
    super.initState();
    _activeTab = widget.initialTab.clamp(0, 1);
  }

  @override
  void dispose() {
    _customCoinsController.dispose();
    _customGemsController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return BlocBuilder<ProfileBloc, ProfileState>(
      builder: (context, state) {
        final currentCoins = state.profile.coinBalance;
        final currentGems = state.profile.gemBalance;
        final isCoinsToDiamonds = _activeTab == 0;

        // Tab 0 calculation (90 Red Coins = 1 Diamond)
        final selectedCoinPreset = _coinToGemPresets[_selectedCoinPresetIndex];
        final coinsToConvert = _customCoinsController.text.trim().isNotEmpty
            ? (double.tryParse(_customCoinsController.text.trim()) ?? 0.0)
            : selectedCoinPreset['coins'] as double;
        final gemsToReceive = _customCoinsController.text.trim().isNotEmpty
            ? CurrencyConstants.redCoinsToDiamonds(coinsToConvert).floorToDouble()
            : selectedCoinPreset['gems'] as double;
        final canConvertCoins = currentCoins >= coinsToConvert &&
            coinsToConvert >= CurrencyConstants.redCoinsPerDiamond &&
            gemsToReceive > 0;

        // Tab 1 calculation (1 Diamond = 90 Red Coins)
        final selectedGemPreset = _gemToCoinPresets[_selectedGemPresetIndex];
        final gemsToConvert = _customGemsController.text.trim().isNotEmpty
            ? (double.tryParse(_customGemsController.text.trim()) ?? 0.0)
            : selectedGemPreset['gems'] as double;
        final coinsToReceive = _customGemsController.text.trim().isNotEmpty
            ? CurrencyConstants.diamondsToRedCoins(gemsToConvert)
            : selectedGemPreset['coins'] as double;
        final canConvertGems = currentGems >= gemsToConvert && gemsToConvert > 0;

        return Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          child: SingleChildScrollView(
            child: Container(
              padding: const EdgeInsets.all(24),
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
                          const Icon(
                            Icons.currency_exchange_rounded,
                            color: AppColors.gemCyan,
                            size: 24,
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Currency Converter',
                            style: AppTextStyles.titleBold.copyWith(
                              color: Colors.white,
                              fontSize: 17,
                            ),
                          ),
                        ],
                      ),
                      IconButton(
                        icon: const Icon(Icons.close, color: Colors.white60, size: 20),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),

                  // 2-Tab Pill Toggle
                  Container(
                    padding: const EdgeInsets.all(4),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(14),
                      border: Border.all(color: Colors.white12),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: _buildTabPill(
                            label: 'Red Coins → Diamonds',
                            isSelected: isCoinsToDiamonds,
                            activeColor: AppColors.gemEmerald,
                            onTap: () => setState(() => _activeTab = 0),
                          ),
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: _buildTabPill(
                            label: 'Diamonds → Red Coins',
                            isSelected: !isCoinsToDiamonds,
                            activeColor: AppColors.goldCoin,
                            onTap: () => setState(() => _activeTab = 1),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 10),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                    decoration: BoxDecoration(
                      color: Colors.black26,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.white10),
                    ),
                    child: const Text(
                      '90 Red Coins = 1 💎 • Non-withdrawable Coins to Withdrawable Diamonds\n10,000 💎 = \$1.00 USD (900K Red Coins) • \$5.00 = 50,000 💎 (4.5M Red Coins)',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10.5,
                        height: 1.35,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),

                  if (isCoinsToDiamonds) ...[
                    Row(
                      children: [
                        const RoyalCoinIcon(size: 16),
                        const SizedBox(width: 6),
                        Text(
                          'Red Coins: ${currentCoins.toInt()}',
                          style: const TextStyle(
                            color: AppColors.goldCoin,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          '90 Red Coins = 1 💎',
                          style: TextStyle(
                            color: AppColors.gemCyan,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Red Coins -> Diamonds Presets Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _coinToGemPresets.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.15,
                      ),
                      itemBuilder: (context, index) {
                        final item = _coinToGemPresets[index];
                        final isSel = _selectedCoinPresetIndex == index &&
                            _customCoinsController.text.trim().isEmpty;
                        final coinLabel = item['label'] as String;
                        final gemLabel = item['gemLabel'] as String;
                        final usdLabel = item['usd'] as String;

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedCoinPresetIndex = index;
                              _customCoinsController.clear();
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? AppColors.gemEmerald.withValues(alpha: 0.25)
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSel ? AppColors.gemCyan : Colors.white24,
                                width: isSel ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const RoyalCoinIcon(size: 12),
                                    const SizedBox(width: 3),
                                    Flexible(
                                      child: Text(
                                        coinLabel,
                                        style: const TextStyle(
                                          color: AppColors.goldCoin,
                                          fontWeight: FontWeight.bold,
                                          fontSize: 11,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '⬇',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.4),
                                    fontSize: 10,
                                  ),
                                ),
                                Text(
                                  '$gemLabel 💎',
                                  style: const TextStyle(
                                    color: AppColors.gemCyan,
                                    fontWeight: FontWeight.w900,
                                    fontSize: 12,
                                  ),
                                ),
                                if (usdLabel.isNotEmpty)
                                  Text(
                                    usdLabel,
                                    style: const TextStyle(
                                      color: AppColors.gemEmerald,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Custom Red Coins Input + MAX button
                    TextField(
                      controller: _customCoinsController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Or enter custom Red Coins amount (Min 90)',
                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                        hintText: 'e.g. 9000',
                        hintStyle: const TextStyle(color: Colors.white24),
                        prefixIcon: const Padding(
                          padding: EdgeInsets.all(12),
                          child: RoyalCoinIcon(size: 18),
                        ),
                        suffixIconConstraints: const BoxConstraints(minWidth: 0, minHeight: 0),
                        suffixIcon: Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: InkWell(
                            borderRadius: BorderRadius.circular(8),
                            onTap: () {
                              final maxCoins = currentCoins >= 90
                                  ? (currentCoins ~/ 90) * 90
                                  : currentCoins.toInt();
                              setState(() {
                                _customCoinsController.text = maxCoins.toString();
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
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Summary Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Red Coins Deducted:',
                                style: TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                              const SizedBox(height: 2),
                              Row(
                                children: [
                                  const RoyalCoinIcon(size: 15),
                                  const SizedBox(width: 5),
                                  Text(
                                    '${coinsToConvert.toInt()}',
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.bold,
                                      fontSize: 15,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const Icon(Icons.arrow_forward_rounded, color: AppColors.gemCyan, size: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Diamonds Received:',
                                style: TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                '+${gemsToReceive.toInt()} 💎',
                                style: const TextStyle(
                                  color: AppColors.gemCyan,
                                  fontWeight: FontWeight.w900,
                                  fontSize: 16,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canConvertCoins ? AppColors.gemEmerald : Colors.grey.shade800,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: !canConvertCoins
                          ? () {
                              final msg = coinsToConvert < CurrencyConstants.redCoinsPerDiamond
                                  ? 'Minimum conversion is 90 Red Coins (1 Diamond).'
                                  : 'Insufficient Red Coins. Top up or earn more Red Coins to exchange!';
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(msg),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          : () {
                              context.read<ProfileBloc>().add(
                                    ConvertCoinsToGemsEvent(
                                      coins: coinsToConvert,
                                      gems: gemsToReceive,
                                    ),
                                  );
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '✨ Successfully converted ${coinsToConvert.toInt()} Red Coins to ${gemsToReceive.toInt()} 💎!',
                                  ),
                                  backgroundColor: AppColors.gemEmerald,
                                ),
                              );
                            },
                      child: Text(
                        canConvertCoins ? 'Confirm Exchange' : 'Insufficient Red Coins',
                        style: TextStyle(
                          color: canConvertCoins ? Colors.black : Colors.white54,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ] else ...[
                    Row(
                      children: [
                        Text(
                          'Diamonds: ${currentGems.toInt()} 💎',
                          style: const TextStyle(
                            color: AppColors.gemCyan,
                            fontWeight: FontWeight.bold,
                            fontSize: 13,
                          ),
                        ),
                        const Spacer(),
                        const Text(
                          '1 💎 = 90 Red Coins',
                          style: TextStyle(
                            color: AppColors.goldCoin,
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),

                    // Diamonds -> Red Coins Presets Grid
                    GridView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: _gemToCoinPresets.length,
                      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        crossAxisSpacing: 10,
                        mainAxisSpacing: 10,
                        childAspectRatio: 1.15,
                      ),
                      itemBuilder: (context, index) {
                        final item = _gemToCoinPresets[index];
                        final isSel = _selectedGemPresetIndex == index &&
                            _customGemsController.text.trim().isEmpty;
                        final gemLabel = item['label'] as String;
                        final coinLabel = item['coinLabel'] as String;
                        final usdLabel = item['usd'] as String;

                        return GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedGemPresetIndex = index;
                              _customGemsController.clear();
                            });
                          },
                          child: Container(
                            padding: const EdgeInsets.all(6),
                            decoration: BoxDecoration(
                              color: isSel
                                  ? AppColors.gemEmerald.withValues(alpha: 0.25)
                                  : Colors.white.withValues(alpha: 0.05),
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(
                                color: isSel ? AppColors.gemCyan : Colors.white24,
                                width: isSel ? 2 : 1,
                              ),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Text(
                                  '$gemLabel 💎',
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.bold,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '⬇',
                                  style: TextStyle(
                                    color: Colors.white.withValues(alpha: 0.4),
                                    fontSize: 10,
                                  ),
                                ),
                                Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Flexible(
                                      child: Text(
                                        coinLabel,
                                        style: const TextStyle(
                                          color: AppColors.goldCoin,
                                          fontWeight: FontWeight.w900,
                                          fontSize: 11,
                                        ),
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 3),
                                    const RoyalCoinIcon(size: 12),
                                  ],
                                ),
                                if (usdLabel.isNotEmpty)
                                  Text(
                                    usdLabel,
                                    style: const TextStyle(
                                      color: AppColors.gemEmerald,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                    const SizedBox(height: 16),

                    // Custom Gems Input
                    TextField(
                      controller: _customGemsController,
                      keyboardType: TextInputType.number,
                      style: const TextStyle(color: Colors.white),
                      onChanged: (_) => setState(() {}),
                      decoration: InputDecoration(
                        labelText: 'Or enter custom Diamonds amount',
                        labelStyle: const TextStyle(color: Colors.white60, fontSize: 13),
                        hintText: 'e.g. 500',
                        hintStyle: const TextStyle(color: Colors.white24),
                        suffixText: '💎',
                        suffixStyle: const TextStyle(fontSize: 16),
                        filled: true,
                        fillColor: Colors.black26,
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Conversion Summary Card
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.05),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.white12),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Diamonds Deducted:',
                                style: TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                              Text(
                                '${gemsToConvert.toInt()} 💎',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 15,
                                ),
                              ),
                            ],
                          ),
                          const Icon(Icons.arrow_forward_rounded, color: AppColors.goldCoin, size: 20),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              const Text(
                                'Red Coins Received:',
                                style: TextStyle(color: Colors.white60, fontSize: 12),
                              ),
                              Row(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    '+${coinsToReceive.toInt()}',
                                    style: const TextStyle(
                                      color: AppColors.goldCoin,
                                      fontWeight: FontWeight.w900,
                                      fontSize: 16,
                                    ),
                                  ),
                                  const SizedBox(width: 5),
                                  const RoyalCoinIcon(size: 16),
                                ],
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    ElevatedButton(
                      style: ElevatedButton.styleFrom(
                        backgroundColor: canConvertGems ? AppColors.goldCoin : Colors.grey.shade800,
                        foregroundColor: Colors.black,
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                      ),
                      onPressed: !canConvertGems
                          ? () {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text('Insufficient Diamonds. Earn Diamonds by hosting live voice rooms!'),
                                  backgroundColor: Colors.redAccent,
                                ),
                              );
                            }
                          : () {
                              context.read<ProfileBloc>().add(
                                    ConvertGemsToCoinsEvent(
                                      gems: gemsToConvert,
                                      coins: coinsToReceive,
                                    ),
                                  );
                              Navigator.pop(context);
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text(
                                    '✨ Successfully converted ${gemsToConvert.toInt()} 💎 to ${coinsToReceive.toInt()} Red Coins! Saved in Supabase.',
                                  ),
                                  backgroundColor: AppColors.gemEmerald,
                                ),
                              );
                            },
                      child: Text(
                        canConvertGems ? 'Confirm Exchange' : 'Insufficient Diamonds',
                        style: TextStyle(
                          color: canConvertGems ? Colors.black : Colors.white54,
                          fontWeight: FontWeight.bold,
                          fontSize: 15,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTabPill({
    required String label,
    required bool isSelected,
    required Color activeColor,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: isSelected ? activeColor : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        alignment: Alignment.center,
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white70,
            fontWeight: FontWeight.w800,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}
