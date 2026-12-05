/// Global Economy & Currency Conversion Constants.
///
/// - Primary Currency (`Red Coins`): Non-withdrawable. Used for games, store,
///   1-on-1 calls, and room gifting.
/// - Reward/Payout Currency (`Diamonds / Gems`): Withdrawable to real cash.
///   Earned by hosts through gifts and calls.
/// - Conversion Formula & $5 Benchmark:
///   * 90 Red Coins = 1 Diamond
///   * 10,000 Diamonds = $1.00 USD (900,000 Red Coins)
///   * $5.00 USD Cashout Benchmark = 50,000 Diamonds (4,500,000 Red Coins)
class CurrencyConstants {
  CurrencyConstants._();

  static const double redCoinsPerDiamond = 90.0;
  static const double diamondsPerUsd = 10000.0;
  static const double redCoinsPerUsd = 900000.0;
  static const double minWithdrawalUsd = 5.0;
  static const double minWithdrawalDiamonds = 50000.0;
  static const double minWithdrawalRedCoinsEquivalent = 4500000.0;
  static const double hostRewardShare = 0.70;

  static double diamondsToUsd(double diamonds) => diamonds / diamondsPerUsd;

  static double redCoinsToUsd(double redCoins) => redCoins / redCoinsPerUsd;

  static double usdToDiamonds(double usd) => usd * diamondsPerUsd;

  static double redCoinsToDiamonds(double redCoins) =>
      redCoins / redCoinsPerDiamond;

  static double diamondsToRedCoins(double diamonds) =>
      diamonds * redCoinsPerDiamond;

  static double redCoinsToHostDiamonds(double redCoins) =>
      (redCoins / redCoinsPerDiamond) * hostRewardShare;
}
