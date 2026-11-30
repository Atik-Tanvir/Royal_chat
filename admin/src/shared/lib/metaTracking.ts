import crypto from 'crypto';
import fs from 'fs';
import path from 'path';

export interface MetaTrackedEventsConfig {
  PageView: boolean;
  CompleteRegistration: boolean;
  InitiateCheckout: boolean;
  Purchase: boolean;
  Contact: boolean;
  Subscribe: boolean;
}

export interface MetaTrackingConfig {
  pixelEnabled: boolean;
  capiEnabled: boolean;
  pixelId: string;
  capiAccessToken: string;
  testEventCode: string;
  apiVersion: string;
  deduplicationEnabled: boolean;
  events: MetaTrackedEventsConfig;
  updatedAt: string;
}

export interface MetaEventLogEntry {
  id: string;
  eventId: string;
  eventName: string;
  channel: string;
  actionSource: string;
  value?: number;
  currency?: string;
  status: 'sent' | 'dry_run' | 'error' | 'disabled';
  httpStatus?: number;
  eventsReceived?: number;
  fbtraceId?: string;
  message: string;
  createdAt: string;
}

const CONFIG_PATH = path.resolve(process.cwd(), 'meta_tracking_config.json');
const LOGS_PATH = path.resolve(process.cwd(), 'meta_tracking_logs.json');

export const DEFAULT_META_TRACKING_CONFIG: MetaTrackingConfig = {
  pixelEnabled: true,
  capiEnabled: true,
  pixelId: process.env.NEXT_PUBLIC_META_PIXEL_ID || '',
  capiAccessToken: process.env.META_CAPI_ACCESS_TOKEN || '',
  testEventCode: process.env.META_TEST_EVENT_CODE || '',
  apiVersion: process.env.META_GRAPH_API_VERSION || 'v21.0',
  deduplicationEnabled: true,
  events: {
    PageView: true,
    CompleteRegistration: true,
    InitiateCheckout: true,
    Purchase: true,
    Contact: true,
    Subscribe: true,
  },
  updatedAt: new Date().toISOString(),
};

export function loadMetaTrackingConfig(): MetaTrackingConfig {
  try {
    if (fs.existsSync(CONFIG_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(CONFIG_PATH, 'utf8'));
      return {
        ...DEFAULT_META_TRACKING_CONFIG,
        ...parsed,
        events: {
          ...DEFAULT_META_TRACKING_CONFIG.events,
          ...(parsed.events || {}),
        },
      };
    }
  } catch (err) {
    console.error('[MetaTracking] Failed to read config file:', err);
  }
  return { ...DEFAULT_META_TRACKING_CONFIG };
}

export function saveMetaTrackingConfig(next: MetaTrackingConfig): MetaTrackingConfig {
  const normalized: MetaTrackingConfig = {
    ...DEFAULT_META_TRACKING_CONFIG,
    ...next,
    pixelId: (next.pixelId || '').trim(),
    capiAccessToken: (next.capiAccessToken || '').trim(),
    testEventCode: (next.testEventCode || '').trim(),
    apiVersion: (next.apiVersion || 'v21.0').trim(),
    events: {
      ...DEFAULT_META_TRACKING_CONFIG.events,
      ...(next.events || {}),
    },
    updatedAt: new Date().toISOString(),
  };
  fs.writeFileSync(CONFIG_PATH, JSON.stringify(normalized, null, 2), 'utf8');
  return normalized;
}

export function loadMetaEventLogs(): MetaEventLogEntry[] {
  try {
    if (fs.existsSync(LOGS_PATH)) {
      const parsed = JSON.parse(fs.readFileSync(LOGS_PATH, 'utf8'));
      if (Array.isArray(parsed)) return parsed;
    }
  } catch (err) {
    console.error('[MetaTracking] Failed to read logs:', err);
  }
  return [];
}

export function appendMetaEventLog(entry: MetaEventLogEntry): MetaEventLogEntry[] {
  const logs = loadMetaEventLogs();
  const next = [entry, ...logs].slice(0, 100);
  try {
    fs.writeFileSync(LOGS_PATH, JSON.stringify(next, null, 2), 'utf8');
  } catch (err) {
    console.error('[MetaTracking] Failed to write logs:', err);
  }
  return next;
}

export function sha256Normalized(value?: string | null): string | undefined {
  if (!value) return undefined;
  const clean = value.trim().toLowerCase();
  if (!clean) return undefined;
  return crypto.createHash('sha256').update(clean).digest('hex');
}

export function sha256Phone(phone?: string | null): string | undefined {
  if (!phone) return undefined;
  const digits = phone.replace(/[^0-9]/g, '');
  if (!digits) return undefined;
  return crypto.createHash('sha256').update(digits).digest('hex');
}

export function maskSecretToken(token: string): string {
  if (!token) return '';
  if (token.length <= 10) return '••••••••••••';
  return `${token.slice(0, 6)}••••••••••••${token.slice(-4)}`;
}
