'use client';

import React, { useEffect, useState, useCallback } from 'react';
import { Badge } from '../../shared/components/ui/Badge';
import { Switch } from '../../shared/components/ui/Switch';
import { trackMetaDualEvent } from '../../shared/components/MetaPixelProvider';
import {
  Activity,
  ShieldCheck,
  Server,
  Globe,
  Save,
  Send,
  RefreshCw,
  Eye,
  EyeOff,
  CheckCircle2,
  AlertTriangle,
  Copy,
  Check,
  Code2,
  Sparkles,
  Lock,
} from 'lucide-react';

interface EventLog {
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

interface TrackedEvents {
  PageView: boolean;
  CompleteRegistration: boolean;
  InitiateCheckout: boolean;
  Purchase: boolean;
  Contact: boolean;
  Subscribe: boolean;
}

export default function PixelAndCapiPage() {
  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);
  const [testingEvent, setTestingEvent] = useState<string | null>(null);
  const [showToken, setShowToken] = useState(false);
  const [saveBanner, setSaveBanner] = useState<{ type: 'ok' | 'err'; text: string } | null>(null);
  const [copiedKey, setCopiedKey] = useState<string | null>(null);

  const [pixelEnabled, setPixelEnabled] = useState(true);
  const [capiEnabled, setCapiEnabled] = useState(true);
  const [deduplicationEnabled, setDeduplicationEnabled] = useState(true);
  const [pixelId, setPixelId] = useState('');
  const [capiAccessToken, setCapiAccessToken] = useState('');
  const [hasAccessToken, setHasAccessToken] = useState(false);
  const [testEventCode, setTestEventCode] = useState('');
  const [apiVersion, setApiVersion] = useState('v21.0');
  const [events, setEvents] = useState<TrackedEvents>({
    PageView: true,
    CompleteRegistration: true,
    InitiateCheckout: true,
    Purchase: true,
    Contact: true,
    Subscribe: true,
  });

  const [logs, setLogs] = useState<EventLog[]>([]);
  const [lastTestPayload, setLastTestPayload] = useState<any>(null);

  const loadConfig = useCallback(async () => {
    try {
      setLoading(true);
      const res = await fetch('/api/tracking/config');
      const data = await res.json();
      setPixelEnabled(Boolean(data.pixelEnabled));
      setCapiEnabled(Boolean(data.capiEnabled));
      setDeduplicationEnabled(data.deduplicationEnabled !== false);
      setPixelId(data.pixelId || '');
      setCapiAccessToken(data.capiAccessTokenMasked || '');
      setHasAccessToken(Boolean(data.hasAccessToken));
      setTestEventCode(data.testEventCode || '');
      setApiVersion(data.apiVersion || 'v21.0');
      if (data.events) setEvents(data.events);
      if (Array.isArray(data.logs)) setLogs(data.logs);
    } catch (err) {
      console.error('Failed to load tracking config:', err);
    } finally {
      setLoading(false);
    }
  }, []);

  useEffect(() => {
    loadConfig();
  }, [loadConfig]);

  const handleSave = async (e: React.FormEvent) => {
    e.preventDefault();
    setSaving(true);
    setSaveBanner(null);
    try {
      const res = await fetch('/api/tracking/config', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          pixelEnabled,
          capiEnabled,
          deduplicationEnabled,
          pixelId: pixelId.trim(),
          capiAccessToken: capiAccessToken.trim(),
          testEventCode: testEventCode.trim(),
          apiVersion,
          events,
        }),
      });
      const data = await res.json();
      if (data.success) {
        setHasAccessToken(Boolean(data.hasAccessToken));
        setCapiAccessToken(data.capiAccessTokenMasked || '');
        setSaveBanner({
          type: 'ok',
          text: 'Meta Pixel & Conversions API (CAPI) settings saved & synced to server and Flutter Web!',
        });
      } else {
        setSaveBanner({ type: 'err', text: data.error || 'Failed to save configuration.' });
      }
    } catch (err: any) {
      setSaveBanner({ type: 'err', text: err?.message || 'Network error saving configuration.' });
    } finally {
      setSaving(false);
    }
  };

  const handleFireTestEvent = async (
    eventName: 'PageView' | 'CompleteRegistration' | 'InitiateCheckout' | 'Purchase'
  ) => {
    setTestingEvent(eventName);
    try {
      const customDataMap: Record<string, any> = {
        PageView: { contentName: 'Royal Chat Live Admin Test' },
        CompleteRegistration: {
          contentName: 'New Account 2,000 Coins Bonus',
          status: 'registered',
          value: 0,
          currency: 'USD',
        },
        InitiateCheckout: {
          contentName: '5,000 Gold Coins Pack',
          contentIds: ['pack_5000_coins'],
          contentType: 'product',
          numItems: 1,
          value: 9.99,
          currency: 'USD',
        },
        Purchase: {
          contentName: '5,000 Gold Coins Recharge',
          contentIds: ['pack_5000_coins'],
          contentType: 'product',
          numItems: 1,
          value: 9.99,
          currency: 'USD',
        },
      };

      const result = await trackMetaDualEvent({
        eventName,
        pixelId: pixelId.trim(),
        pixelEnabled,
        capiEnabled,
        testEventCode: testEventCode.trim() || undefined,
        userData: {
          externalId: 'admin_test_user_001',
          email: 'test@royalchatlive.app',
          phone: '+8801700000000',
          country: 'bd',
        },
        customData: customDataMap[eventName],
      });

      setLastTestPayload(result);
      await loadConfig();
    } catch (err) {
      console.error('Test event error:', err);
    } finally {
      setTestingEvent(null);
    }
  };

  const copyText = (key: string, text: string) => {
    navigator.clipboard?.writeText(text);
    setCopiedKey(key);
    setTimeout(() => setCopiedKey(null), 1800);
  };

  const isPixelReady = Boolean(pixelEnabled && pixelId.trim());
  const isCapiReady = Boolean(capiEnabled && pixelId.trim() && hasAccessToken);
  const sentCount = logs.filter((l) => l.status === 'sent').length;

  const eventOptions: { key: keyof TrackedEvents; label: string; desc: string }[] = [
    { key: 'PageView', label: 'PageView', desc: 'Fires on every Web / Admin route load' },
    {
      key: 'CompleteRegistration',
      label: 'CompleteRegistration',
      desc: 'New user signup (with 2,000 coins welcome bonus)',
    },
    {
      key: 'InitiateCheckout',
      label: 'InitiateCheckout',
      desc: 'When user opens Coin Top-Up payment sheet',
    },
    {
      key: 'Purchase',
      label: 'Purchase',
      desc: 'Completed Coin Recharge with value & currency',
    },
    {
      key: 'Contact',
      label: 'Contact',
      desc: '1v1 Paid Voice/Video Call (10/100 🪙/sec) & Paid Chat',
    },
    {
      key: 'Subscribe',
      label: 'Subscribe',
      desc: 'VIP Upgrade & High-Value Royal Gift Sent',
    },
  ];

  return (
    <div className="space-y-6">
      {/* Header Banner */}
      <div className="rounded-2xl p-5 bg-gradient-to-r from-[#0C4638] via-[#105E4C] to-[#0A2E24] border border-[#1C3830] flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div className="flex items-start gap-3.5">
          <div className="w-12 h-12 rounded-2xl bg-cyan-500/20 border border-cyan-400/40 flex items-center justify-center shrink-0">
            <Activity className="w-6 h-6 text-cyan-300" />
          </div>
          <div>
            <div className="flex items-center gap-2 flex-wrap">
              <h1 className="text-xl font-black text-white">Meta Pixel & Conversions API (CAPI)</h1>
              <Badge variant={isPixelReady ? 'emerald' : 'amber'}>
                {isPixelReady ? 'Pixel Ready' : 'Pixel Needs ID'}
              </Badge>
              <Badge variant={isCapiReady ? 'cyan' : 'amber'}>
                {isCapiReady ? 'Server CAPI Connected' : 'CAPI Needs Token'}
              </Badge>
            </div>
            <p className="text-xs text-emerald-100/80 mt-1">
              Dual-channel Browser Pixel + Server-Side Meta CAPI with SHA-256 PII hashing & automatic{' '}
              <code className="text-amber-300">event_id</code> deduplication across Web & Flutter App.
            </p>
          </div>
        </div>

        <button
          type="button"
          onClick={loadConfig}
          className="px-3.5 py-2 rounded-xl bg-white/10 hover:bg-white/15 border border-white/15 text-xs font-bold text-white flex items-center gap-2 self-start lg:self-center"
        >
          <RefreshCw className={`w-3.5 h-3.5 ${loading ? 'animate-spin' : ''}`} />
          Refresh Status
        </button>
      </div>

      {/* KPI Status Cards */}
      <div className="grid grid-cols-2 lg:grid-cols-5 gap-3">
        <div className="rounded-xl p-3.5 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Globe className="w-3.5 h-3.5 text-emerald-400" /> Browser Pixel
          </div>
          <div className="text-sm font-black text-white mt-1.5">
            {isPixelReady ? `ID: ${pixelId}` : 'Awaiting Pixel ID'}
          </div>
        </div>
        <div className="rounded-xl p-3.5 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Server className="w-3.5 h-3.5 text-cyan-400" /> Server-Side CAPI
          </div>
          <div className="text-sm font-black text-cyan-300 mt-1.5">
            {isCapiReady ? 'Active (SHA-256)' : 'Awaiting Token'}
          </div>
        </div>
        <div className="rounded-xl p-3.5 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <ShieldCheck className="w-3.5 h-3.5 text-amber-400" /> Deduplication
          </div>
          <div className="text-sm font-black text-amber-300 mt-1.5">
            {deduplicationEnabled ? 'event_id Matched' : 'Disabled'}
          </div>
        </div>
        <div className="rounded-xl p-3.5 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Sparkles className="w-3.5 h-3.5 text-purple-400" /> Graph API Version
          </div>
          <div className="text-sm font-black text-purple-300 mt-1.5 font-mono">{apiVersion}</div>
        </div>
        <div className="rounded-xl p-3.5 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Send className="w-3.5 h-3.5 text-emerald-400" /> Events Logged
          </div>
          <div className="text-sm font-black text-emerald-300 mt-1.5">
            {logs.length} total ({sentCount} live)
          </div>
        </div>
      </div>

      {saveBanner && (
        <div
          className={`p-3.5 rounded-xl border text-xs font-bold flex items-center gap-2 ${
            saveBanner.type === 'ok'
              ? 'bg-emerald-500/15 border-emerald-500/40 text-emerald-200'
              : 'bg-rose-500/15 border-rose-500/40 text-rose-200'
          }`}
        >
          {saveBanner.type === 'ok' ? (
            <CheckCircle2 className="w-4 h-4 shrink-0" />
          ) : (
            <AlertTriangle className="w-4 h-4 shrink-0" />
          )}
          <span>{saveBanner.text}</span>
        </div>
      )}

      {/* Main 2-Column Layout */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-6 items-start">
        {/* LEFT: Credentials & Event Toggles Form */}
        <form
          onSubmit={handleSave}
          className="xl:col-span-7 rounded-2xl p-5 bg-[#0C1F1A] border border-[#1C3830] space-y-5"
        >
          <div className="flex items-center justify-between border-b border-[#1C3830] pb-3">
            <div>
              <h2 className="text-sm font-black text-white">Pixel & CAPI Credentials</h2>
              <p className="text-[11px] text-slate-400">
                Access Token stays strictly server-side inside Next.js API routes.
              </p>
            </div>
            <Badge variant="emerald">
              <Lock className="w-3 h-3 inline mr-1" /> Server-Safe
            </Badge>
          </div>

          {/* Master Toggles */}
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
            <div className="p-3 rounded-xl bg-white/5 border border-white/10 flex items-center justify-between gap-2">
              <div>
                <div className="text-xs font-bold text-white">Browser Pixel</div>
                <div className="text-[10px] text-slate-400">Load fbevents.js</div>
              </div>
              <Switch checked={pixelEnabled} onChange={setPixelEnabled} />
            </div>
            <div className="p-3 rounded-xl bg-white/5 border border-white/10 flex items-center justify-between gap-2">
              <div>
                <div className="text-xs font-bold text-white">Server CAPI</div>
                <div className="text-[10px] text-slate-400">Graph API POST</div>
              </div>
              <Switch checked={capiEnabled} onChange={setCapiEnabled} />
            </div>
            <div className="p-3 rounded-xl bg-white/5 border border-white/10 flex items-center justify-between gap-2">
              <div>
                <div className="text-xs font-bold text-white">Deduplication</div>
                <div className="text-[10px] text-slate-400">Shared event_id</div>
              </div>
              <Switch checked={deduplicationEnabled} onChange={setDeduplicationEnabled} />
            </div>
          </div>

          {/* Inputs */}
          <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
            <div>
              <label className="block text-xs font-bold text-emerald-300 mb-1.5">
                Meta Pixel / Dataset ID *
              </label>
              <input
                type="text"
                value={pixelId}
                onChange={(e) => setPixelId(e.target.value)}
                placeholder="e.g. 1234567890123456"
                className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-white/15 text-xs font-mono text-white focus:outline-none focus:border-emerald-400"
              />
              <p className="text-[10px] text-slate-400 mt-1">
                Meta Events Manager → Data Sources → Settings → Dataset ID
              </p>
            </div>

            <div>
              <label className="block text-xs font-bold text-amber-300 mb-1.5">
                Test Event Code (Optional)
              </label>
              <input
                type="text"
                value={testEventCode}
                onChange={(e) => setTestEventCode(e.target.value)}
                placeholder="e.g. TEST48291"
                className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-white/15 text-xs font-mono text-white focus:outline-none focus:border-amber-400"
              />
              <p className="text-[10px] text-slate-400 mt-1">
                Paste from Events Manager → Test Events (clear for production)
              </p>
            </div>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <div className="sm:col-span-2">
              <label className="block text-xs font-bold text-cyan-300 mb-1.5">
                Conversions API Access Token *
              </label>
              <div className="relative">
                <input
                  type={showToken ? 'text' : 'password'}
                  value={capiAccessToken}
                  onChange={(e) => setCapiAccessToken(e.target.value)}
                  placeholder="EAAxxxxxxxx... (Generate in Events Manager -> Settings)"
                  className="w-full pl-3.5 pr-10 py-2.5 rounded-xl bg-black/40 border border-white/15 text-xs font-mono text-white focus:outline-none focus:border-cyan-400"
                />
                <button
                  type="button"
                  onClick={() => setShowToken((v) => !v)}
                  className="absolute right-3 top-1/2 -translate-y-1/2 text-slate-400 hover:text-white"
                >
                  {showToken ? <EyeOff className="w-4 h-4" /> : <Eye className="w-4 h-4" />}
                </button>
              </div>
            </div>

            <div>
              <label className="block text-xs font-bold text-purple-300 mb-1.5">
                Graph API Version
              </label>
              <select
                value={apiVersion}
                onChange={(e) => setApiVersion(e.target.value)}
                className="w-full px-3 py-2.5 rounded-xl bg-black/40 border border-white/15 text-xs font-mono text-white focus:outline-none focus:border-purple-400"
              >
                <option value="v21.0">v21.0 (Latest)</option>
                <option value="v20.0">v20.0</option>
                <option value="v19.0">v19.0</option>
              </select>
            </div>
          </div>

          {/* Standard & App Events Selection */}
          <div>
            <h3 className="text-xs font-black text-white uppercase tracking-wider mb-2.5">
              Tracked Events (Browser Pixel + Server CAPI)
            </h3>
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-2.5">
              {eventOptions.map((ev) => (
                <div
                  key={ev.key}
                  className="p-3 rounded-xl bg-white/5 border border-white/10 flex items-center justify-between gap-2"
                >
                  <div className="min-w-0">
                    <div className="text-xs font-bold text-emerald-300 font-mono">{ev.label}</div>
                    <div className="text-[10px] text-slate-400 truncate">{ev.desc}</div>
                  </div>
                  <Switch
                    checked={events[ev.key]}
                    onChange={(val) => setEvents((prev) => ({ ...prev, [ev.key]: val }))}
                  />
                </div>
              ))}
            </div>
          </div>

          <div className="flex items-center justify-between pt-2">
            <div className="text-[11px] text-slate-400">
              CAPI Endpoint:{' '}
              <code className="text-emerald-300">/api/tracking/capi</code>
            </div>
            <button
              type="submit"
              disabled={saving}
              className="px-5 py-2.5 rounded-xl bg-gradient-to-r from-emerald-500 to-teal-400 hover:from-emerald-400 hover:to-teal-300 text-slate-950 font-black text-xs flex items-center gap-2 shadow-lg shadow-emerald-500/20 disabled:opacity-60"
            >
              <Save className="w-4 h-4" />
              <span>{saving ? 'Saving...' : 'Save Pixel & CAPI Setup'}</span>
            </button>
          </div>
        </form>

        {/* RIGHT: Live Test Event Console + Setup Guide */}
        <div className="xl:col-span-5 space-y-5">
          {/* Test Event Firing Console */}
          <div className="rounded-2xl p-5 bg-[#0C1F1A] border border-[#1C3830] space-y-4">
            <div className="flex items-center justify-between">
              <div>
                <h2 className="text-sm font-black text-white flex items-center gap-2">
                  <Send className="w-4 h-4 text-amber-400" />
                  <span>Live Event Tester (Pixel + CAPI)</span>
                </h2>
                <p className="text-[11px] text-slate-400 mt-0.5">
                  Fires Browser <code className="text-emerald-300">fbq</code> + Server CAPI with matching{' '}
                  <code className="text-amber-300">event_id</code> & SHA-256 PII hashing.
                </p>
              </div>
            </div>

            <div className="grid grid-cols-2 gap-2.5">
              {(
                [
                  { name: 'PageView', label: 'Test PageView', badge: 'Web' },
                  { name: 'CompleteRegistration', label: 'Test Signup (2K)', badge: 'Auth' },
                  { name: 'InitiateCheckout', label: 'Test Checkout', badge: '$9.99' },
                  { name: 'Purchase', label: 'Test Purchase', badge: '$9.99' },
                ] as const
              ).map((btn) => (
                <button
                  key={btn.name}
                  type="button"
                  disabled={testingEvent !== null}
                  onClick={() => handleFireTestEvent(btn.name)}
                  className="p-3 rounded-xl bg-white/5 hover:bg-emerald-500/15 border border-white/10 hover:border-emerald-400/50 text-left transition-all disabled:opacity-50"
                >
                  <div className="flex items-center justify-between">
                    <span className="text-xs font-bold text-white">{btn.label}</span>
                    <span className="text-[9px] font-mono px-1.5 py-0.5 rounded bg-amber-500/20 text-amber-300">
                      {btn.badge}
                    </span>
                  </div>
                  <div className="text-[10px] font-mono text-emerald-400 mt-1">
                    {testingEvent === btn.name ? 'Dispatching...' : `Fire ${btn.name}`}
                  </div>
                </button>
              ))}
            </div>

            {lastTestPayload && (
              <div className="rounded-xl bg-black/50 border border-white/10 p-3 space-y-2">
                <div className="flex items-center justify-between">
                  <span className="text-[11px] font-bold text-cyan-300 flex items-center gap-1.5">
                    <Code2 className="w-3.5 h-3.5" /> Last Dispatched CAPI Payload & Response
                  </span>
                  <button
                    type="button"
                    onClick={() => copyText('payload', JSON.stringify(lastTestPayload, null, 2))}
                    className="text-[10px] text-slate-300 hover:text-white flex items-center gap-1"
                  >
                    {copiedKey === 'payload' ? (
                      <>
                        <Check className="w-3 h-3 text-emerald-400" /> Copied
                      </>
                    ) : (
                      <>
                        <Copy className="w-3 h-3" /> Copy JSON
                      </>
                    )}
                  </button>
                </div>
                <pre className="text-[10px] font-mono text-emerald-200/90 overflow-x-auto max-h-48 leading-relaxed">
                  {JSON.stringify(
                    {
                      eventId: lastTestPayload.eventId,
                      browserPixelFired: lastTestPayload.browserFired,
                      capiStatus: lastTestPayload.capiResult?.status,
                      message: lastTestPayload.capiResult?.message || lastTestPayload.capiResult?.error,
                      hashedUserData: lastTestPayload.capiResult?.payload?.data?.[0]?.user_data,
                      customData: lastTestPayload.capiResult?.payload?.data?.[0]?.custom_data,
                    },
                    null,
                    2
                  )}
                </pre>
              </div>
            )}
          </div>

          {/* Quick Setup Instructions */}
          <div className="rounded-2xl p-5 bg-[#0C1F1A] border border-[#1C3830] space-y-3">
            <h3 className="text-xs font-black text-amber-300 uppercase tracking-wider">
              Meta Events Manager Quick Setup (3 Steps)
            </h3>
            <ol className="text-xs text-slate-300 space-y-2 list-decimal list-inside">
              <li>
                Open <strong>Meta Business Suite → Events Manager → Data Sources</strong> and copy your{' '}
                <strong className="text-white">Dataset / Pixel ID</strong>.
              </li>
              <li>
                Go to <strong>Settings → Conversions API → Generate access token</strong> and paste it above.
              </li>
              <li>
                Open <strong>Test Events</strong> tab, copy your <code className="text-amber-300">TESTxxxxx</code>{' '}
                code, save here, and click <strong>Test Purchase</strong> to verify deduplicated delivery!
              </li>
            </ol>
          </div>
        </div>
      </div>

      {/* Live Event Delivery & Deduplication Log Table */}
      <div className="rounded-2xl p-5 bg-[#0C1F1A] border border-[#1C3830]">
        <div className="flex items-center justify-between mb-4">
          <div>
            <h2 className="text-sm font-black text-white">Recent Pixel & CAPI Delivery Logs</h2>
            <p className="text-[11px] text-slate-400">
              Tracks every event fired from Flutter App, Web Preview, and Admin Console.
            </p>
          </div>
          <Badge variant="cyan">{logs.length} Events</Badge>
        </div>

        {logs.length === 0 ? (
          <div className="text-center py-8 text-xs text-slate-400 border border-dashed border-white/10 rounded-xl">
            No events dispatched yet. Click any <strong>Test Event</strong> button above to verify your CAPI pipeline!
          </div>
        ) : (
          <div className="overflow-x-auto">
            <table className="w-full text-left text-xs">
              <thead>
                <tr className="border-b border-[#1C3830] text-[11px] text-slate-400 uppercase">
                  <th className="py-2.5 pr-3">Event</th>
                  <th className="py-2.5 pr-3">Deduplication event_id</th>
                  <th className="py-2.5 pr-3">Channel</th>
                  <th className="py-2.5 pr-3">Value</th>
                  <th className="py-2.5 pr-3">Status</th>
                  <th className="py-2.5">Meta Graph API / Details</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-white/5">
                {logs.slice(0, 20).map((log) => (
                  <tr key={log.id} className="hover:bg-white/5">
                    <td className="py-2.5 pr-3 font-bold text-white font-mono">{log.eventName}</td>
                    <td className="py-2.5 pr-3 font-mono text-[11px] text-amber-300">{log.eventId}</td>
                    <td className="py-2.5 pr-3 text-slate-300">{log.channel}</td>
                    <td className="py-2.5 pr-3 font-mono text-emerald-300">
                      {log.value !== undefined ? `${log.value} ${log.currency || 'USD'}` : '—'}
                    </td>
                    <td className="py-2.5 pr-3">
                      <Badge
                        variant={
                          log.status === 'sent'
                            ? 'emerald'
                            : log.status === 'dry_run'
                            ? 'amber'
                            : log.status === 'error'
                            ? 'rose'
                            : 'slate'
                        }
                      >
                        {log.status.toUpperCase()}
                      </Badge>
                    </td>
                    <td className="py-2.5 text-[11px] text-slate-300 max-w-md truncate" title={log.message}>
                      {log.fbtraceId ? `[${log.fbtraceId}] ` : ''}
                      {log.message}
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </div>
    </div>
  );
}
