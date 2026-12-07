import fs from 'fs';
import path from 'path';
import { supabase } from './supabase';

export const DISPOSABLE_EMAIL_DOMAINS: Set<string> = new Set([
  'mailinator.com',
  '10minutemail.com',
  'tempmail.com',
  'temp-mail.org',
  'guerrillamail.com',
  'guerrillamail.info',
  'yopmail.com',
  'yopmail.fr',
  'trashmail.com',
  'throwawaymail.com',
  'dispostable.com',
  'fakeinbox.com',
  'getnada.com',
  'maildrop.cc',
  'mohmal.com',
  'sharklasers.com',
  'grr.la',
  'burnermail.io',
  'mailnesia.com',
  'mintemail.com',
  'mytemp.email',
  'emailondeck.com',
  'mailcatch.com',
  'tempail.com',
  'moakt.com',
  'trash-mail.com',
  'dropmail.me',
  'incognitomail.org',
  'wegwerfemail.de',
  'spamgourmet.com',
  'harakirimail.com',
  'filzmail.com',
  'jetable.org',
  'koszmail.pl',
  'mailimate.com',
  'tempr.email',
  '0-mail.com',
  '10mail.org',
  'anonymbox.com',
  'binkmail.com',
  'crazymailing.com',
  'deadaddress.com',
  'discard.email',
  'dump-email.info',
  'emailtemporanea.com',
  'fakedemail.com',
  'fakemailgenerator.com',
  'getairmail.com',
  'inboxkitten.com',
  'instant-mail.de',
  'mail-temporaire.fr',
  'mailnull.com',
  'nowmymail.com',
  'oneoffemail.com',
  'proxymail.eu',
  'rcpt.at',
  'rhyta.com',
  'safetymail.info',
  'spam4.me',
  'spambox.us',
  'spambog.com',
  'spamfree24.org',
  'superrito.com',
  'teleworm.us',
  'tempinbox.com',
  'tempmailaddress.com',
  'tmail.ws',
  'trbvm.com',
  'yomail.info',
  'zippymail.info',
  'dayrep.com',
  'einrot.com',
  'fleckens.hu',
  'gustr.com',
  'jourrapide.com',
  'armyspy.com',
  'cuvox.de',
  'guerrillamail.net',
  'guerrillamail.org',
  'guerrillamail.biz',
  'guerrillamail.de',
  'guerrillamailblock.com',
  'pokemail.net',
  'temp-mail.io',
  'tempmailo.com',
  'tempmail.net',
  'tempmail.org',
  'yopmail.net',
  'throwawayemailaddress.com',
  'trashmail.net',
  'trashmail.org',
  'trashmail.me',
  'mailtemp.info',
  'mail-temp.com',
  'tempemail.net',
  'tempemails.net',
  'anonbox.net',
  'mailexpire.com',
  'mailmoat.com',
  'spamspot.com',
]);

export function isDisposableEmail(email: string): boolean {
  if (!email || typeof email !== 'string') return false;
  const trimmed = email.trim().toLowerCase();
  const atIndex = trimmed.lastIndexOf('@');
  if (atIndex <= 0 || atIndex === trimmed.length - 1) return false;

  const domain = trimmed.slice(atIndex + 1).replace(/\.+$/, '');
  if (!domain) return false;

  const parts = domain.split('.');
  for (let i = 0; i < parts.length - 1; i++) {
    const candidate = parts.slice(i).join('.');
    if (DISPOSABLE_EMAIL_DOMAINS.has(candidate)) {
      return true;
    }
  }
  return false;
}

export interface SecurityConfig {
  cpxAppId: string;
  cpxSecureHash: string;
  blockVpnProxy: boolean;
  blockRootedEmulator: boolean;
  dailyCooldownHours: number;
  hourlyRewardLimit: number;
  dailyRewardLimit: number;
  burstCooldownSeconds: number;
  updatedAt?: string;
}

const CONFIG_PATH = path.resolve(process.cwd(), 'security_config.json');

export const DEFAULT_SECURITY_CONFIG: SecurityConfig = {
  cpxAppId: process.env.CPX_APP_ID || '',
  cpxSecureHash: process.env.CPX_SECURE_HASH || 'royal_cpx_secret_2026',
  blockVpnProxy: true,
  blockRootedEmulator: true,
  dailyCooldownHours: 20,
  hourlyRewardLimit: 8,
  dailyRewardLimit: 25,
  burstCooldownSeconds: 15,
};

function normalizeSecurityConfig(raw: Partial<SecurityConfig>): SecurityConfig {
  const num = (val: unknown, fallback: number, min = 0): number => {
    const n = Number(val);
    return Number.isFinite(n) && n >= min ? n : fallback;
  };

  return {
    cpxAppId: typeof raw.cpxAppId === 'string' ? raw.cpxAppId.trim() : DEFAULT_SECURITY_CONFIG.cpxAppId,
    cpxSecureHash:
      typeof raw.cpxSecureHash === 'string' && raw.cpxSecureHash.trim().length > 0
        ? raw.cpxSecureHash.trim()
        : DEFAULT_SECURITY_CONFIG.cpxSecureHash,
    blockVpnProxy:
      raw.blockVpnProxy !== undefined ? Boolean(raw.blockVpnProxy) : DEFAULT_SECURITY_CONFIG.blockVpnProxy,
    blockRootedEmulator:
      raw.blockRootedEmulator !== undefined
        ? Boolean(raw.blockRootedEmulator)
        : DEFAULT_SECURITY_CONFIG.blockRootedEmulator,
    dailyCooldownHours: num(raw.dailyCooldownHours, DEFAULT_SECURITY_CONFIG.dailyCooldownHours, 1),
    hourlyRewardLimit: num(raw.hourlyRewardLimit, DEFAULT_SECURITY_CONFIG.hourlyRewardLimit, 1),
    dailyRewardLimit: num(raw.dailyRewardLimit, DEFAULT_SECURITY_CONFIG.dailyRewardLimit, 1),
    burstCooldownSeconds: num(raw.burstCooldownSeconds, DEFAULT_SECURITY_CONFIG.burstCooldownSeconds, 0),
    updatedAt: raw.updatedAt || new Date().toISOString(),
  };
}

export async function loadSecurityConfig(): Promise<SecurityConfig> {
  let localConfig: SecurityConfig | null = null;
  try {
    if (fs.existsSync(CONFIG_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf8'));
      localConfig = normalizeSecurityConfig(parsed);
    }
  } catch (err) {
    console.warn('[Security] Failed to read local security_config.json:', err);
  }

  try {
    const { data } = await supabase
      .from('system_messages')
      .select('content, created_at')
      .eq('type', 'security_config')
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle();

    if (data?.content) {
      const remoteParsed = JSON.parse(data.content) as Partial<SecurityConfig>;
      const remoteTime = remoteParsed.updatedAt ? new Date(remoteParsed.updatedAt).getTime() : 0;
      const localTime = localConfig?.updatedAt ? new Date(localConfig.updatedAt).getTime() : 0;

      if (!localConfig || (remoteTime > 0 && remoteTime > localTime)) {
        const merged = normalizeSecurityConfig({
          ...remoteParsed,
          cpxSecureHash: remoteParsed.cpxSecureHash || localConfig?.cpxSecureHash,
        });
        try {
          fs.writeFileSync(CONFIG_PATH, JSON.stringify(merged, null, 2), 'utf8');
        } catch {
          // ignore read-only fs in serverless
        }
        return merged;
      }
    }
  } catch (err) {
    console.warn('[Security] Supabase security_config sync skipped:', err);
  }

  return localConfig || normalizeSecurityConfig({});
}

export async function saveSecurityConfig(next: Partial<SecurityConfig>): Promise<SecurityConfig> {
  const current = await loadSecurityConfig();
  const incomingHash = typeof next.cpxSecureHash === 'string' ? next.cpxSecureHash.trim() : '';
  const keepExistingHash = !incomingHash || incomingHash.includes('••••');

  const normalized = normalizeSecurityConfig({
    ...current,
    ...next,
    cpxSecureHash: keepExistingHash ? current.cpxSecureHash : incomingHash,
    updatedAt: new Date().toISOString(),
  });

  try {
    fs.writeFileSync(CONFIG_PATH, JSON.stringify(normalized, null, 2), 'utf8');
  } catch (err) {
    console.error('[Security] Failed to write security_config.json:', err);
  }

  try {
    const { cpxSecureHash, ...publicSafeConfig } = normalized;
    await supabase.from('system_messages').insert({
      title: 'Security Config Updated',
      type: 'security_config',
      content: JSON.stringify({
        ...publicSafeConfig,
        hasSecureHash: Boolean(cpxSecureHash),
      }),
      is_read: true,
    });
  } catch (err) {
    console.warn('[Security] Failed to sync security_config to Supabase:', err);
  }

  return normalized;
}

export function maskSecretValue(value: string): string {
  if (!value) return '';
  if (value.length <= 8) return '••••••••••••';
  return `${value.slice(0, 4)}••••••••••••${value.slice(-4)}`;
}

export function extractClientIp(req: Request): string {
  const cfIp = req.headers.get('cf-connecting-ip');
  if (cfIp && cfIp.trim()) return cfIp.trim();

  const forwardedFor = req.headers.get('x-forwarded-for');
  if (forwardedFor) {
    const first = forwardedFor.split(',')[0]?.trim();
    if (first) return first;
  }

  const realIp = req.headers.get('x-real-ip');
  if (realIp && realIp.trim()) return realIp.trim();

  return '127.0.0.1';
}

export interface IpInspectionResult {
  ip: string;
  country: string;
  isp: string;
  isVpnOrProxy: boolean;
  isDatacenter: boolean;
  isLocalDev: boolean;
  isBlocked: boolean;
  reason?: string;
}

const VPN_ISP_KEYWORDS = [
  'mullvad',
  'nordvpn',
  'expressvpn',
  'protonvpn',
  'surfshark',
  'warp',
  'tor',
];

const DATACENTER_ISP_KEYWORDS = [
  'digitalocean',
  'hetzner',
  'ovh',
  'linode',
  'vultr',
  'aws',
  'amazon',
  'google cloud',
  'azure',
];

function containsKeyword(haystack: string, keywords: string[]): string | undefined {
  const lower = haystack.toLowerCase();
  for (const kw of keywords) {
    const escaped = kw.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(`\\b${escaped}\\b`, 'i');
    if (regex.test(lower)) return kw;
  }
  return undefined;
}

function isPrivateOrLoopbackIp(ip: string): boolean {
  const clean = ip.trim().toLowerCase();
  if (
    !clean ||
    clean === '127.0.0.1' ||
    clean === '::1' ||
    clean === 'localhost' ||
    clean === '::ffff:127.0.0.1' ||
    clean.startsWith('10.') ||
    clean.startsWith('192.168.') ||
    clean.startsWith('::ffff:10.') ||
    clean.startsWith('::ffff:192.168.')
  ) {
    return true;
  }

  const stripped = clean.startsWith('::ffff:') ? clean.slice(7) : clean;
  if (stripped.startsWith('172.')) {
    const secondOctet = Number(stripped.split('.')[1]);
    if (secondOctet >= 16 && secondOctet <= 31) return true;
  }
  return false;
}

export async function inspectClientIp(ip: string): Promise<IpInspectionResult> {
  const cleanIp = (ip || '127.0.0.1').trim();
  if (isPrivateOrLoopbackIp(cleanIp)) {
    return {
      ip: cleanIp,
      country: 'LOCAL',
      isp: 'Localhost / Private Network',
      isVpnOrProxy: false,
      isDatacenter: false,
      isLocalDev: true,
      isBlocked: false,
    };
  }

  const queryIp = cleanIp.startsWith('::ffff:') ? cleanIp.slice(7) : cleanIp;
  const controller = new AbortController();
  const timeout = setTimeout(() => controller.abort(), 2500);

  try {
    const url = `http://ip-api.com/json/${encodeURIComponent(
      queryIp
    )}?fields=status,country,countryCode,isp,org,as,mobile,proxy,hosting,query`;
    const res = await fetch(url, { signal: controller.signal, cache: 'no-store' });
    if (!res.ok) {
      throw new Error(`ip-api HTTP ${res.status}`);
    }
    const data = (await res.json()) as {
      status?: string;
      country?: string;
      isp?: string;
      org?: string;
      as?: string;
      proxy?: boolean;
      hosting?: boolean;
      query?: string;
    };

    if (data.status !== 'success') {
      return {
        ip: queryIp,
        country: 'UNKNOWN',
        isp: 'Unknown',
        isVpnOrProxy: false,
        isDatacenter: false,
        isLocalDev: false,
        isBlocked: false,
      };
    }

    const ispLabel = [data.isp, data.org].filter(Boolean).join(' / ') || 'Unknown ISP';
    const networkSignature = [data.isp, data.org, data.as].filter(Boolean).join(' ');

    const matchedVpnKw = containsKeyword(networkSignature, VPN_ISP_KEYWORDS);
    const matchedDcKw = containsKeyword(networkSignature, DATACENTER_ISP_KEYWORDS);

    const isVpnOrProxy = Boolean(data.proxy === true || matchedVpnKw);
    const isDatacenter = Boolean(data.hosting === true || matchedDcKw);
    const isBlocked = isVpnOrProxy || isDatacenter;

    let reason: string | undefined;
    if (isVpnOrProxy) {
      reason = `VPN/Proxy/Tor network detected (${ispLabel})`;
    } else if (isDatacenter) {
      reason = `Datacenter/Hosting IP detected (${ispLabel})`;
    }

    return {
      ip: data.query || queryIp,
      country: data.country || 'UNKNOWN',
      isp: ispLabel,
      isVpnOrProxy,
      isDatacenter,
      isLocalDev: false,
      isBlocked,
      reason,
    };
  } catch (err) {
    console.warn('[Security] IP inspection lookup failed/timed out:', err);
    return {
      ip: queryIp,
      country: 'UNKNOWN',
      isp: 'Unknown',
      isVpnOrProxy: false,
      isDatacenter: false,
      isLocalDev: false,
      isBlocked: false,
    };
  } finally {
    clearTimeout(timeout);
  }
}

export async function logSecurityEvent({
  type,
  title,
  payload,
}: {
  type: string;
  title: string;
  payload: Record<string, unknown> | string;
}): Promise<void> {
  try {
    await supabase.from('system_messages').insert({
      type,
      title,
      content: typeof payload === 'string' ? payload : JSON.stringify(payload),
      is_read: true,
    });
  } catch (err) {
    console.warn(`[Security] Failed to log event (${type}):`, err);
  }
}

interface RewardRateEntry {
  actionType: string;
  userId: string;
  deviceId?: string;
  ip?: string;
  timestamp: number;
}

const MEMORY_RATE_EVENTS: RewardRateEntry[] = [];
const ONE_DAY_MS = 24 * 3600 * 1000;
const ONE_HOUR_MS = 3600 * 1000;

function normalizeRewardBucket(actionType: string): 'daily_checkin' | 'task_chest' | 'standard_reward' {
  const t = actionType.trim().toLowerCase();
  if (t === 'daily_checkin') return 'daily_checkin';
  if (t === 'task_chest') return 'task_chest';
  return 'standard_reward';
}

function pruneOldMemoryEvents(now: number) {
  const cutoff = now - ONE_DAY_MS * 2;
  while (MEMORY_RATE_EVENTS.length > 0 && MEMORY_RATE_EVENTS[0].timestamp < cutoff) {
    MEMORY_RATE_EVENTS.shift();
  }
}

async function fetchRecentRateEvents(now: number, maxLookbackMs: number): Promise<RewardRateEntry[]> {
  pruneOldMemoryEvents(now);
  const cutoff = now - maxLookbackMs;
  const combined: RewardRateEntry[] = MEMORY_RATE_EVENTS.filter((e) => e.timestamp >= cutoff);

  try {
    const sinceIso = new Date(cutoff).toISOString();
    const { data } = await supabase
      .from('system_messages')
      .select('content, created_at')
      .eq('type', 'reward_rate_log')
      .gte('created_at', sinceIso)
      .order('created_at', { ascending: false })
      .limit(500);

    if (data && Array.isArray(data)) {
      const seenKeys = new Set(
        combined.map((e) => `${e.actionType}|${e.userId}|${Math.floor(e.timestamp / 1000)}`)
      );
      for (const row of data) {
        try {
          const parsed = JSON.parse(row.content) as Partial<RewardRateEntry>;
          const ts =
            typeof parsed.timestamp === 'number'
              ? parsed.timestamp
              : new Date(row.created_at).getTime();
          if (!Number.isFinite(ts) || ts < cutoff) continue;
          const entry: RewardRateEntry = {
            actionType: String(parsed.actionType || 'task_reward'),
            userId: String(parsed.userId || ''),
            deviceId: parsed.deviceId ? String(parsed.deviceId) : undefined,
            ip: parsed.ip ? String(parsed.ip) : undefined,
            timestamp: ts,
          };
          const dedupKey = `${entry.actionType}|${entry.userId}|${Math.floor(entry.timestamp / 1000)}`;
          if (!seenKeys.has(dedupKey)) {
            seenKeys.add(dedupKey);
            combined.push(entry);
          }
        } catch {
          // ignore malformed log entries
        }
      }
    }
  } catch (err) {
    console.warn('[Security] Failed to fetch reward_rate_log from Supabase:', err);
  }

  return combined;
}

function checkWindowLimit(
  events: RewardRateEntry[],
  windowMs: number,
  maxCount: number,
  now: number,
  label: string
): { allowed: true } | { allowed: false; reason: string; retryAfterSeconds: number } {
  const cutoff = now - windowMs;
  const inWindow = events.filter((e) => e.timestamp >= cutoff).sort((a, b) => a.timestamp - b.timestamp);
  if (inWindow.length >= maxCount) {
    const oldest = inWindow[0];
    const retryAfterSeconds = Math.max(1, Math.ceil((oldest.timestamp + windowMs - now) / 1000));
    return {
      allowed: false,
      reason: `${label} limit reached (${maxCount})`,
      retryAfterSeconds,
    };
  }
  return { allowed: true };
}

function checkBurstCooldown(
  events: RewardRateEntry[],
  cooldownSeconds: number,
  now: number,
  label: string
): { allowed: true } | { allowed: false; reason: string; retryAfterSeconds: number } {
  if (cooldownSeconds <= 0 || events.length === 0) return { allowed: true };
  const latest = events.reduce((max, e) => (e.timestamp > max ? e.timestamp : max), 0);
  const elapsedMs = now - latest;
  const cooldownMs = cooldownSeconds * 1000;
  if (elapsedMs < cooldownMs) {
    return {
      allowed: false,
      reason: `${label} cooldown active (${cooldownSeconds}s)`,
      retryAfterSeconds: Math.max(1, Math.ceil((cooldownMs - elapsedMs) / 1000)),
    };
  }
  return { allowed: true };
}

export async function checkAndRecordRewardRateLimit({
  actionType,
  userId,
  deviceId,
  ip,
  config,
}: {
  actionType: string;
  userId: string;
  deviceId?: string;
  ip?: string;
  config: SecurityConfig;
}): Promise<{ allowed: boolean; reason?: string; retryAfterSeconds?: number }> {
  const now = Date.now();
  const bucket = normalizeRewardBucket(actionType);
  const dailyCooldownMs = Math.max(1, config.dailyCooldownHours) * 3600 * 1000;
  const maxLookbackMs = Math.max(ONE_DAY_MS, dailyCooldownMs);

  const allEvents = await fetchRecentRateEvents(now, maxLookbackMs);
  const bucketEvents = allEvents.filter((e) => normalizeRewardBucket(e.actionType) === bucket);

  const cleanDeviceId = deviceId?.trim() || '';
  const cleanIp = ip?.trim() || '';

  const byUser = bucketEvents.filter((e) => e.userId === userId);
  const byDevice = cleanDeviceId ? bucketEvents.filter((e) => e.deviceId === cleanDeviceId) : [];
  const byIp = cleanIp ? bucketEvents.filter((e) => e.ip === cleanIp) : [];

  if (bucket === 'daily_checkin') {
    const userCooldown = checkBurstCooldown(
      byUser,
      config.dailyCooldownHours * 3600,
      now,
      'Daily check-in'
    );
    if (!userCooldown.allowed) return userCooldown;

    if (cleanDeviceId) {
      const devDaily = checkWindowLimit(byDevice, ONE_DAY_MS, 2, now, 'Daily check-in per device (24h)');
      if (!devDaily.allowed) return devDaily;
    }
    if (cleanIp) {
      const ipDaily = checkWindowLimit(byIp, ONE_DAY_MS, 2, now, 'Daily check-in per IP (24h)');
      if (!ipDaily.allowed) return ipDaily;
    }
  } else if (bucket === 'task_chest') {
    for (const [label, list] of [
      ['Task chest (user)', byUser],
      ['Task chest (device)', byDevice],
      ['Task chest (IP)', byIp],
    ] as const) {
      const burst = checkBurstCooldown(list, 20, now, label);
      if (!burst.allowed) return burst;

      const daily = checkWindowLimit(list, ONE_DAY_MS, 5, now, `${label} 24h`);
      if (!daily.allowed) return daily;
    }
  } else {
    // task_reward / ad_reward
    for (const [label, list] of [
      ['Reward (user)', byUser],
      ['Reward (device)', byDevice],
      ['Reward (IP)', byIp],
    ] as const) {
      const burst = checkBurstCooldown(list, config.burstCooldownSeconds, now, label);
      if (!burst.allowed) return burst;

      const hourly = checkWindowLimit(list, ONE_HOUR_MS, config.hourlyRewardLimit, now, `${label} hourly`);
      if (!hourly.allowed) return hourly;

      const daily = checkWindowLimit(list, ONE_DAY_MS, config.dailyRewardLimit, now, `${label} daily`);
      if (!daily.allowed) return daily;
    }
  }

  const newEntry: RewardRateEntry = {
    actionType,
    userId,
    ...(cleanDeviceId ? { deviceId: cleanDeviceId } : {}),
    ...(cleanIp ? { ip: cleanIp } : {}),
    timestamp: now,
  };
  MEMORY_RATE_EVENTS.push(newEntry);

  await logSecurityEvent({
    type: 'reward_rate_log',
    title: `${actionType}:${userId}`,
    payload: {
      actionType,
      userId,
      deviceId: cleanDeviceId || null,
      ip: cleanIp || null,
      timestamp: now,
    },
  });

  return { allowed: true };
}
