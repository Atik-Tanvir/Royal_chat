import type { ProfileRecord, WithdrawalRecord } from './supabase';
import { DIAMONDS_PER_USD } from './currency';

export interface FraudAnalysis {
  riskLevel: 'LOW' | 'MEDIUM' | 'HIGH';
  score: number;
  flags: string[];
  cleanNumber: string;
  isDuplicate: boolean;
  duplicateUsers: string[];
  isUnderThreshold: boolean;
  isInvalidFormat: boolean;
  isVelocityAlert: boolean;
  isBannedUser: boolean;
  isDeviceFarm: boolean;
  isUnverified?: boolean;
  hasSecurityFlags?: boolean;
}

export interface DeviceRegRecord {
  deviceId: string;
  userId: string;
  method?: string;
  hint?: string;
}

export function extractTargetNumber(rawAccount?: string, rawGateway?: string): string {
  const text = (rawAccount || rawGateway || '').trim();
  const bracketIndex = text.indexOf('[');
  let target = bracketIndex > 0 ? text.substring(0, bracketIndex).trim() : text;
  target = target.replace(/^[a-zA-Z\s]+:/, '').trim();
  return target;
}

export function analyzeWithdrawalsFraud({
  withdrawals,
  profilesById = {},
  deviceRegistrations = [],
  minUsdThreshold = 5.0,
  securityFlagsByUser,
  verifiedUsers,
}: {
  withdrawals: WithdrawalRecord[];
  profilesById?: Record<string, ProfileRecord>;
  deviceRegistrations?: DeviceRegRecord[];
  minUsdThreshold?: number;
  securityFlagsByUser?: Record<string, string[]>;
  verifiedUsers?: Set<string>;
}): Record<string, FraudAnalysis> {
  const reports: Record<string, FraudAnalysis> = {};

  // 1. Map normalized destination phone/UPI -> unique user IDs
  const destToUsers: Record<string, Set<string>> = {};
  withdrawals.forEach((w) => {
    const dest = extractTargetNumber(w.account_number, w.gateway).toLowerCase();
    if (dest && dest.length >= 6) {
      if (!destToUsers[dest]) destToUsers[dest] = new Set();
      destToUsers[dest].add(w.user_id);
    }
  });

  // 2. Map user ID -> device IDs & device ID -> user IDs (multi-account farm detection)
  const deviceToUsers: Record<string, Set<string>> = {};
  const userToDevices: Record<string, Set<string>> = {};
  deviceRegistrations.forEach((rec) => {
    if (!rec.deviceId || !rec.userId) return;
    if (!deviceToUsers[rec.deviceId]) deviceToUsers[rec.deviceId] = new Set();
    deviceToUsers[rec.deviceId].add(rec.userId);
    if (!userToDevices[rec.userId]) userToDevices[rec.userId] = new Set();
    userToDevices[rec.userId].add(rec.deviceId);
  });

  // 3. Velocity map: user_id -> requests in last 24h
  const userVelocity: Record<string, number> = {};
  const oneDayAgo = Date.now() - 86400000;
  withdrawals.forEach((w) => {
    const t = new Date(w.created_at).getTime();
    if (!Number.isNaN(t) && t > oneDayAgo) {
      userVelocity[w.user_id] = (userVelocity[w.user_id] || 0) + 1;
    }
  });

  // 4. Evaluate every withdrawal
  withdrawals.forEach((w) => {
    const cleanDest = extractTargetNumber(w.account_number, w.gateway);
    const flags: string[] = [];
    let score = 0;

    // Rule A: Duplicate payout destination across multiple accounts (+50)
    const associatedUsers = destToUsers[cleanDest.toLowerCase()]
      ? Array.from(destToUsers[cleanDest.toLowerCase()])
      : [];
    const isDuplicate = associatedUsers.length > 1;
    if (isDuplicate) {
      score += 50;
      flags.push(
        `🚨 Multi-Account Payout Ring: Same number/UPI used by ${associatedUsers.length} accounts (${associatedUsers.join(', ')})`
      );
    }

    // Rule B: Banned user attempting withdrawal (+80)
    const userProfile = profilesById[w.user_id];
    const isBannedUser = Boolean(userProfile?.is_banned);
    if (isBannedUser) {
      score += 80;
      flags.push('⛔ Banned Account: User is currently banned in Profiles database');
    }

    // Rule C: Multi-account device farming check (+45)
    const userDevs = userToDevices[w.user_id] ? Array.from(userToDevices[w.user_id]) : [];
    const sharedDeviceUsers = new Set<string>();
    userDevs.forEach((dId) => {
      (deviceToUsers[dId] || new Set()).forEach((uid) => {
        if (uid !== w.user_id) sharedDeviceUsers.add(uid);
      });
    });
    const isDeviceFarm = sharedDeviceUsers.size > 0;
    if (isDeviceFarm) {
      score += 45;
      flags.push(
        `📱 Device Farm Alert: Device shared with ${Array.from(sharedDeviceUsers).join(', ')}`
      );
    }

    // Rule D: Amount vs Diamonds consistency (10,000 Diamonds = $1.00 USD) (+40)
    const expectedUsd = Number((w.gems / DIAMONDS_PER_USD).toFixed(2));
    if (w.gems > 0 && Math.abs(expectedUsd - w.amount) > 0.5) {
      score += 40;
      flags.push(
        `⚖️ Ledger Mismatch: ${w.gems.toLocaleString()} gems should equal $${expectedUsd}, requested $${w.amount}`
      );
    }

    // Rule E: Minimum withdrawal threshold check ($5.00 = 50,000 Diamonds) (+40)
    const minGems = Math.round(minUsdThreshold * DIAMONDS_PER_USD);
    const isUnderThreshold = w.amount < minUsdThreshold || w.gems < minGems;
    if (isUnderThreshold) {
      score += 40;
      flags.push(
        `⚠️ Under-Threshold: Requested $${w.amount} (Minimum is $${minUsdThreshold.toFixed(2)} USD / ${minGems.toLocaleString()} gems)`
      );
    }

    // Rule F: Gateway format validation (all 10 official methods) (+35)
    let isInvalidFormat = false;
    const gw = (w.gateway || '').toLowerCase();
    const isBd11 = gw.includes('bkash') || gw.includes('nagad');
    if (isBd11) {
      const mobileRegex = /^01[3-9]\d{8}$/;
      const pureDigits = cleanDest.replace(/\D/g, '');
      if (!mobileRegex.test(pureDigits)) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid Mobile Wallet: Must be 11 digits starting with 013-019');
      }
    } else if (gw.includes('rocket')) {
      const pureDigits = cleanDest.replace(/\D/g, '');
      if (!/^01[3-9]\d{8,9}$/.test(pureDigits)) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid Rocket Number: Must be 11 or 12 digits starting with 01');
      }
    } else if (gw.includes('easypaisa')) {
      const pureDigits = cleanDest.replace(/\D/g, '');
      if (!/^(?:03|923)\d{9}$/.test(pureDigits)) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid Easypaisa Number: Expected 11 digits starting with 03');
      }
    } else if (gw.includes('binance')) {
      const isBep20 = /^0x[a-fA-F0-9]{40}$/.test(cleanDest);
      const isPayId = /^\d{6,16}$/.test(cleanDest);
      if (!isBep20 && !isPayId) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid Binance BEP20 Address / Pay ID');
      }
    } else if (gw.includes('epay')) {
      const validEpay = (cleanDest.includes('@') && cleanDest.length >= 6) || /^[a-zA-Z0-9._-]{5,}$/.test(cleanDest);
      if (!validEpay) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid Epay Email / Account ID');
      }
    } else if (gw.includes('pkr') || gw.includes('bank')) {
      if (cleanDest.replace(/\s+/g, '').length < 8) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid PKR Bank Account / IBAN (too short)');
      }
    } else {
      const hasAt = cleanDest.includes('@') && cleanDest.length >= 5;
      const pureDigits = cleanDest.replace(/\D/g, '');
      const is10to11Digit = pureDigits.length === 10 || pureDigits.length === 11;
      if (!hasAt && !is10to11Digit) {
        isInvalidFormat = true;
        score += 35;
        flags.push('❌ Invalid UPI / Phone: Expected 10-11 digit phone or valid UPI ID');
      }
    }

    // Rule G: Unverified Account (+35)
    const isUnverified = Boolean(verifiedUsers && !verifiedUsers.has(w.user_id));
    if (isUnverified) {
      score += 35;
      flags.push('🔓 Unverified Account: User has not completed account verification');
    }

    // Rule H: Backend Security Flags (+55) (VPN/Proxy, Rooted/Emulator, Rate-Limit/S2S Abuse)
    const userSecurityFlags = securityFlagsByUser?.[w.user_id] || [];
    const hasSecurityFlags = userSecurityFlags.length > 0;
    if (hasSecurityFlags) {
      score += 55;
      flags.push(`🛡️ Security Flag Alert: ${userSecurityFlags.join(', ')}`);
    }

    // Rule I: 24-hour velocity burst (+25)
    const velocity = userVelocity[w.user_id] || 0;
    const isVelocityAlert = velocity >= 3;
    if (isVelocityAlert) {
      score += 25;
      flags.push(`⚡ High Velocity: ${velocity} requests created in the last 24 hours`);
    }

    let riskLevel: 'LOW' | 'MEDIUM' | 'HIGH' = 'LOW';
    if (
      score >= 40 ||
      isDuplicate ||
      isBannedUser ||
      isDeviceFarm ||
      isUnderThreshold ||
      isInvalidFormat ||
      hasSecurityFlags
    ) {
      riskLevel = 'HIGH';
    } else if (score >= 20 || isVelocityAlert || isUnverified) {
      riskLevel = 'MEDIUM';
    }

    reports[w.id] = {
      riskLevel,
      score: Math.min(100, score),
      flags,
      cleanNumber: cleanDest,
      isDuplicate,
      duplicateUsers: associatedUsers,
      isUnderThreshold,
      isInvalidFormat,
      isVelocityAlert,
      isBannedUser,
      isDeviceFarm,
      isUnverified,
      hasSecurityFlags,
    };
  });

  return reports;
}
