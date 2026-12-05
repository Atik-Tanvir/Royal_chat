/**
 * Global Economy Specification:
 * - Primary Currency (Red Coins): Non-withdrawable. Used for games, store, 1-on-1 calls, and room gifting.
 * - Reward/Payout Currency (Diamonds / Gems): Withdrawable to real cash. Earned by hosts through gifts and calls.
 * - Conversion Formula & $5 Benchmark:
 *   * 90 Red Coins = 1 Diamond
 *   * 10,000 Diamonds = $1 USD (900,000 Red Coins)
 *   * $5 USD Cashout Benchmark = 50,000 Diamonds (4,500,000 Red Coins)
 */

export const RED_COINS_PER_DIAMOND = 90;
export const DIAMONDS_PER_USD = 10_000;
export const RED_COINS_PER_USD = 900_000;
export const MIN_WITHDRAWAL_USD = 5;
export const MIN_WITHDRAWAL_DIAMONDS = 50_000;
export const MIN_WITHDRAWAL_RED_COINS = 4_500_000;
export const HOST_REWARD_SHARE = 0.7;

/** Convert withdrawable Diamonds (gems) to USD. */
export function diamondsToUsd(gems: number): number {
  return gems / DIAMONDS_PER_USD;
}

/** Convert non-withdrawable Red Coins to USD equivalent. */
export function redCoinsToUsd(coins: number): number {
  return coins / RED_COINS_PER_USD;
}

/** Convert Red Coins gifted to host Diamonds earned using the host reward share. */
export function redCoinsToHostDiamonds(
  coins: number,
  share: number = HOST_REWARD_SHARE
): number {
  return Math.round((coins / RED_COINS_PER_DIAMOND) * share);
}
