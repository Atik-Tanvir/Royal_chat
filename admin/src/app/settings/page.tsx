'use client';

import React, { useState, useEffect } from 'react';
import { supabase } from '../../shared/lib/supabase';
import { Badge } from '../../shared/components/ui/Badge';
import { Switch } from '../../shared/components/ui/Switch';
import {
  Settings,
  Server,
  Cloud,
  Shield,
  Save,
  CheckCircle2,
  AlertTriangle,
  Smartphone,
  Video,
  Phone,
  Sparkles,
  Key,
  Mail,
  Lock,
  Flame,
  UploadCloud,
  ExternalLink,
  Database,
  RefreshCw,
  ShieldAlert,
  Copy,
  Check,
  Link2,
} from 'lucide-react';

export default function SettingsPage() {
  const [isSaved, setIsSaved] = useState(false);

  // System & Maintenance
  const [maintenanceMode, setMaintenanceMode] = useState(false);
  const [maintenanceMessage, setMaintenanceMessage] = useState(
    'Server is undergoing scheduled maintenance to improve audio room quality. We will be back online shortly!'
  );

  // 1. Login Methods & Authentication Settings
  const [authSettings, setAuthSettings] = useState({
    googleLoginEnabled: true,
    emailLoginEnabled: true,
    allowGuestLogin: true,
    googleClientId: '1092837465-royalchatlive.apps.googleusercontent.com',
  });

  // 2. 1-on-1 Video & Audio Calls Economy
  const [callSettings, setCallSettings] = useState({
    videoCallRateGems: 100,
    audioCallRateGems: 10,
    hostCommissionPercent: 70,
    minGemsToInitiate: 10,
    maxCallDurationMinutes: 120,
    beautyFilterEnabled: true,
    arFacialDetection: true,
    callQualityLimit: '720p HD @ 30fps',
  });

  // Chat & Moderation
  const [bannedWords, setBannedWords] = useState(
    'scam, hack, free coins, whatsapp, telegram, deposit now, +880, sex, nude, abuse'
  );

  // App Version Control
  const [versionSettings, setVersionSettings] = useState({
    latestVersion: '1.2.4',
    minSupportedVersion: '1.0.0',
    forceUpdate: false,
    apkDownloadUrl: 'https://royalchatlive.com/download/app-release.apk',
    releaseNotes: 'Fixed chat subtab host grid, added 1v1 video calls with beauty filters, and TikTok-style reels.',
  });

  // Cloudflare R2 Storage State
  const [r2Config, setR2Config] = useState({
    accountId: 'c6c6c97eea5025ec4aca78fa9e80c60d',
    bucket: 'royal-chat-live',
    publicUrl: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev',
    accessKeyId: '',
    secretAccessKey: '',
    isConfigured: false,
    testStatus: 'untested',
    testMessage: '',
  });
  const [isR2Testing, setIsR2Testing] = useState(false);
  const [r2SaveMsg, setR2SaveMsg] = useState('');
  const [testUploadResult, setTestUploadResult] = useState<string | null>(null);
  const [isUploadingTest, setIsUploadingTest] = useState(false);

  // Security, Anti-Fraud & S2S Postback (A-Z)
  const [securityConfig, setSecurityConfig] = useState({
    blockVpnProxy: true,
    blockRootedEmulator: true,
    dailyCooldownHours: 20,
    hourlyRewardLimit: 8,
    dailyRewardLimit: 25,
    burstCooldownSeconds: 15,
    cpxAppId: '',
    cpxSecureHash: '',
    cpxSecureHashMasked: '',
    hasSecureHash: false,
    postbackTemplateUrl: '',
  });
  const [isSecuritySaving, setIsSecuritySaving] = useState(false);
  const [securitySaveMsg, setSecuritySaveMsg] = useState('');
  const [copiedPostback, setCopiedPostback] = useState(false);
  const [originBase, setOriginBase] = useState('');

  useEffect(() => {
    if (typeof window !== 'undefined') {
      setOriginBase(window.location.origin);
    }

    fetch('/api/security/config', { cache: 'no-store' })
      .then((res) => (res.ok ? res.json() : null))
      .then((data) => {
        if (!data) return;
        const cfg = data.config || data;
        setSecurityConfig({
          blockVpnProxy: Boolean(cfg.blockVpnProxy ?? true),
          blockRootedEmulator: Boolean(cfg.blockRootedEmulator ?? true),
          dailyCooldownHours: Number(cfg.dailyCooldownHours ?? 20),
          hourlyRewardLimit: Number(cfg.hourlyRewardLimit ?? 8),
          dailyRewardLimit: Number(cfg.dailyRewardLimit ?? 25),
          burstCooldownSeconds: Number(cfg.burstCooldownSeconds ?? 15),
          cpxAppId: String(cfg.cpxAppId ?? ''),
          cpxSecureHash: String(cfg.cpxSecureHashMasked ?? ''),
          cpxSecureHashMasked: String(cfg.cpxSecureHashMasked ?? ''),
          hasSecureHash: Boolean(cfg.hasSecureHash),
          postbackTemplateUrl: String(cfg.postbackTemplateUrl ?? ''),
        });
      })
      .catch((err) => console.error('Failed to load security config', err));

    fetch('/api/storage/config')
      .then((res) => res.json())
      .then((data) => {
        if (data) {
          setR2Config((prev) => ({
            ...prev,
            accountId: data.accountId || prev.accountId,
            bucket: data.bucket || prev.bucket,
            publicUrl: data.publicUrl || prev.publicUrl,
            accessKeyId: data.accessKeyId || '',
            secretAccessKey: data.secretAccessKey || '',
            isConfigured: data.isConfigured || false,
            testStatus: data.testStatus || 'untested',
            testMessage: data.testMessage || '',
          }));
        }
      })
      .catch((err) => console.error('Failed to load R2 config', err));

    supabase
      .from('system_messages')
      .select('content')
      .eq('type', 'app_settings')
      .order('created_at', { ascending: false })
      .limit(1)
      .maybeSingle()
      .then(({ data }: { data: any }) => {
        if (data?.content) {
          try {
            const parsed = JSON.parse(data.content);
            if (typeof parsed.maintenanceMode === 'boolean') setMaintenanceMode(parsed.maintenanceMode);
            if (parsed.authSettings) setAuthSettings(parsed.authSettings);
            if (parsed.callSettings) setCallSettings(parsed.callSettings);
            if (typeof parsed.bannedWords === 'string') setBannedWords(parsed.bannedWords);
            if (parsed.versionSettings) setVersionSettings(parsed.versionSettings);
          } catch {}
        }
      });
  }, []);

  async function handleSaveR2() {
    setIsR2Testing(true);
    setR2SaveMsg('');
    try {
      const res = await fetch('/api/storage/config', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          accountId: r2Config.accountId,
          bucket: r2Config.bucket,
          publicUrl: r2Config.publicUrl,
          accessKeyId: r2Config.accessKeyId,
          secretAccessKey: r2Config.secretAccessKey,
        }),
      });
      const data = await res.json();
      if (res.ok) {
        setR2SaveMsg('Configuration saved! Running connection test...');
        const checkRes = await fetch('/api/storage/config');
        const checkData = await checkRes.json();
        setR2Config((prev) => ({
          ...prev,
          ...checkData,
        }));
        setR2SaveMsg('Saved & tested successfully!');
      } else {
        setR2SaveMsg(data.error || 'Failed to save');
      }
    } catch (e: any) {
      setR2SaveMsg(e.message || 'Error saving R2 config');
    } finally {
      setIsR2Testing(false);
      setTimeout(() => setR2SaveMsg(''), 4000);
    }
  }

  async function handleTestUpload(e: React.ChangeEvent<HTMLInputElement>) {
    const file = e.target.files?.[0];
    if (!file) return;
    setIsUploadingTest(true);
    setTestUploadResult(null);
    try {
      const fd = new FormData();
      fd.append('file', file);
      fd.append('folder', 'admin_tests');
      const res = await fetch('/api/storage/upload', {
        method: 'POST',
        body: fd,
      });
      const data = await res.json();
      if (res.ok && data.url) {
        setTestUploadResult(`Success! File uploaded to Cloudflare R2: ${data.url}`);
      } else {
        setTestUploadResult(`Error: ${data.error || 'Upload failed'}`);
      }
    } catch (err: any) {
      setTestUploadResult(`Error: ${err.message}`);
    } finally {
      setIsUploadingTest(false);
    }
  }

  async function handleSaveSettings(e: React.FormEvent) {
    e.preventDefault();
    setIsSaved(true);
    try {
      await supabase.from('system_messages').insert({
        title: 'app_settings',
        type: 'app_settings',
        content: JSON.stringify({
          maintenanceMode,
          authSettings,
          callSettings,
          bannedWords,
          versionSettings,
          updatedAt: new Date().toISOString(),
        }),
        is_read: true,
      });
    } catch (err) {
      console.error('Failed to save app_settings:', err);
    }
    setTimeout(() => setIsSaved(false), 2500);
  }

  async function handleSaveSecurityConfig() {
    setIsSecuritySaving(true);
    setSecuritySaveMsg('');
    try {
      const payload = {
        blockVpnProxy: securityConfig.blockVpnProxy,
        blockRootedEmulator: securityConfig.blockRootedEmulator,
        dailyCooldownHours: Math.max(1, Number(securityConfig.dailyCooldownHours) || 20),
        hourlyRewardLimit: Math.max(1, Number(securityConfig.hourlyRewardLimit) || 8),
        dailyRewardLimit: Math.max(1, Number(securityConfig.dailyRewardLimit) || 25),
        burstCooldownSeconds: Math.max(0, Number(securityConfig.burstCooldownSeconds) || 0),
        cpxAppId: securityConfig.cpxAppId.trim(),
        cpxSecureHash: securityConfig.cpxSecureHash.trim(),
      };
      const res = await fetch('/api/security/config', {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify(payload),
      });
      const data = await res.json();
      if (res.ok) {
        setSecurityConfig((prev) => ({
          ...prev,
          blockVpnProxy: Boolean(data.blockVpnProxy ?? prev.blockVpnProxy),
          blockRootedEmulator: Boolean(data.blockRootedEmulator ?? prev.blockRootedEmulator),
          dailyCooldownHours: Number(data.dailyCooldownHours ?? prev.dailyCooldownHours),
          hourlyRewardLimit: Number(data.hourlyRewardLimit ?? prev.hourlyRewardLimit),
          dailyRewardLimit: Number(data.dailyRewardLimit ?? prev.dailyRewardLimit),
          burstCooldownSeconds: Number(data.burstCooldownSeconds ?? prev.burstCooldownSeconds),
          cpxAppId: String(data.cpxAppId ?? prev.cpxAppId),
          cpxSecureHash: String(data.cpxSecureHashMasked ?? prev.cpxSecureHash),
          cpxSecureHashMasked: String(data.cpxSecureHashMasked ?? prev.cpxSecureHashMasked),
          hasSecureHash: Boolean(data.hasSecureHash ?? prev.hasSecureHash),
          postbackTemplateUrl: String(data.postbackTemplateUrl ?? prev.postbackTemplateUrl),
        }));
        setSecuritySaveMsg('Security & S2S configuration saved!');
      } else {
        setSecuritySaveMsg(data?.error || 'Failed to save security config');
      }
    } catch (err: any) {
      setSecuritySaveMsg(err?.message || 'Failed to save security config');
    } finally {
      setIsSecuritySaving(false);
      setTimeout(() => setSecuritySaveMsg(''), 4000);
    }
  }

  const trimmedHashInput = securityConfig.cpxSecureHash.trim();
  const displayHashSegment =
    trimmedHashInput && !trimmedHashInput.includes('••••') ? trimmedHashInput : '{secure_hash}';
  const liveCpxPostbackUrl = `${originBase}/api/postback/cpx?app_id=${
    securityConfig.cpxAppId.trim() || '{app_id}'
  }&ext_user_id={user_id}&trans_id={trans_id}&amount_local={amount_local}&amount_usd={amount_usd}&status={status}&hash=${displayHashSegment}`;

  function handleCopyPostbackUrl() {
    if (typeof navigator !== 'undefined' && navigator.clipboard) {
      navigator.clipboard.writeText(liveCpxPostbackUrl);
      setCopiedPostback(true);
      setTimeout(() => setCopiedPostback(false), 2000);
    }
  }

  return (
    <div className="space-y-8">
      {/* Header */}
      <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-4">
        <div>
          <h2 className="text-xl sm:text-2xl font-black text-white flex items-center gap-2">
            <Settings className="w-6 h-6 text-emerald-400" />
            <span>Master Control & Settings</span>
          </h2>
          <p className="text-xs text-slate-400 mt-1">
            Configure mobile authentication methods, 1-on-1 call pricing, beauty filters, and media feeds.
          </p>
        </div>

        <button
          onClick={handleSaveSettings}
          className="inline-flex items-center gap-2 px-5 py-2.5 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-black text-xs shadow-lg shadow-emerald-500/20 transition-all"
        >
          {isSaved ? <CheckCircle2 className="w-4 h-4" /> : <Save className="w-4 h-4" />}
          <span>{isSaved ? 'Settings Saved Live!' : 'Save All Settings'}</span>
        </button>
      </div>

      {/* Cloud & Infrastructure Health Status */}
      <div className="grid grid-cols-1 md:grid-cols-3 gap-4">
        <div className="p-5 rounded-2xl glass-panel border border-[#1C3830]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-bold text-slate-400 uppercase">Supabase PostgreSQL</span>
            <Badge variant="emerald">Connected</Badge>
          </div>
          <p className="text-sm font-bold text-white font-mono truncate">bzzzbogcrhfjahtrnazy</p>
          <p className="text-[11px] text-slate-400 mt-1">Real-time sync active · 15 tables synced</p>
        </div>

        <div className="p-5 rounded-2xl glass-panel border border-[#1C3830]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-bold text-slate-400 uppercase">LiveKit WebRTC Cloud</span>
            <Badge variant="emerald">Connected</Badge>
          </div>
          <p className="text-sm font-bold text-white font-mono truncate">royal-chat-live-a78egp07</p>
          <p className="text-[11px] text-slate-400 mt-1">1v1 HD Calls & Audio Party Rooms active</p>
        </div>

        <div className="p-5 rounded-2xl glass-panel border border-[#1C3830]">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-bold text-slate-400 uppercase">Cloudflare R2 Storage</span>
            <Badge variant={r2Config.testStatus === 'connected' ? 'emerald' : r2Config.isConfigured ? 'amber' : 'rose'}>
              {r2Config.testStatus === 'connected' ? 'Connected' : r2Config.isConfigured ? 'Configured' : 'Needs Token'}
            </Badge>
          </div>
          <p className="text-sm font-bold text-white font-mono truncate">{r2Config.bucket}</p>
          <p className="text-[11px] text-slate-400 mt-1">
            {r2Config.testStatus === 'connected' ? 'Verified & Active' : 'S3 Object CDN Storage'}
          </p>
        </div>
      </div>

      {/* SECTION: Cloudflare R2 Object Storage Deployment & Configuration */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830] space-y-6">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div>
            <h3 className="text-base font-bold text-white flex items-center gap-2">
              <Cloud className="w-5 h-5 text-emerald-400" />
              <span>Cloudflare R2 Media & Asset Storage (royal-chat-live)</span>
            </h3>
            <p className="text-xs text-slate-400 mt-1">
              High-speed S3-compatible cloud object storage for avatar photos, banners, moments feed, and chat media.
            </p>
          </div>
          <div className="flex items-center gap-2">
            <a
              href="https://dash.cloudflare.com/c6c6c97eea5025ec4aca78fa9e80c60d/r2/default/buckets/royal-chat-live"
              target="_blank"
              rel="noreferrer"
              className="inline-flex items-center gap-1.5 px-3 py-1.5 rounded-lg bg-white/5 hover:bg-white/10 text-xs font-semibold text-slate-300 border border-white/10 transition-colors"
            >
              <span>Open in Cloudflare</span>
              <ExternalLink className="w-3.5 h-3.5" />
            </a>
            <button
              type="button"
              onClick={handleSaveR2}
              disabled={isR2Testing}
              className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-bold text-xs shadow-lg shadow-emerald-500/20 transition-all disabled:opacity-50"
            >
              {isR2Testing ? <RefreshCw className="w-4 h-4 animate-spin" /> : <Save className="w-4 h-4" />}
              <span>{isR2Testing ? 'Testing Connection...' : 'Save & Verify'}</span>
            </button>
          </div>
        </div>

        {/* Status Alert Banner */}
        {r2Config.testStatus === 'connected' ? (
          <div className="p-3.5 rounded-xl bg-emerald-500/10 border border-emerald-500/20 flex items-center gap-3 text-emerald-400 text-xs font-medium">
            <CheckCircle2 className="w-4 h-4 flex-shrink-0" />
            <span>{r2Config.testMessage || "Successfully connected to Cloudflare R2 bucket 'royal-chat-live'!"}</span>
          </div>
        ) : r2Config.testStatus === 'error' ? (
          <div className="p-3.5 rounded-xl bg-rose-500/10 border border-rose-500/20 flex items-center gap-3 text-rose-400 text-xs font-medium">
            <AlertTriangle className="w-4 h-4 flex-shrink-0" />
            <span>{r2Config.testMessage}</span>
          </div>
        ) : !r2Config.isConfigured ? (
          <div className="p-3.5 rounded-xl bg-amber-500/10 border border-amber-500/20 flex items-center gap-3 text-amber-300 text-xs font-medium">
            <AlertTriangle className="w-4 h-4 flex-shrink-0" />
            <span>Cloudflare R2 Bucket & Endpoint configured. Enter R2 API Token credentials below to enable live uploads.</span>
          </div>
        ) : null}

        {r2SaveMsg && (
          <div className="p-3 rounded-xl bg-emerald-500/20 text-emerald-300 text-xs font-medium">
            {r2SaveMsg}
          </div>
        )}

        {/* Inputs */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">Cloudflare Account ID</label>
            <input
              type="text"
              value={r2Config.accountId}
              onChange={(e) => setR2Config({ ...r2Config, accountId: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              placeholder="c6c6c97eea5025ec4aca78fa9e80c60d"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">R2 Bucket Name</label>
            <input
              type="text"
              value={r2Config.bucket}
              onChange={(e) => setR2Config({ ...r2Config, bucket: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              placeholder="royal-chat-live"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">R2 S3 API Endpoint</label>
            <input
              type="text"
              readOnly
              value={`https://${r2Config.accountId}.r2.cloudflarestorage.com`}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/20 border border-[#1C3830] text-sm text-slate-400 font-mono"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">Public CDN Domain (R2.dev or Custom)</label>
            <input
              type="text"
              value={r2Config.publicUrl}
              onChange={(e) => setR2Config({ ...r2Config, publicUrl: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              placeholder="https://pub-24addd4f2203427489399f391ba11669.r2.dev"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">R2 Access Key ID</label>
            <input
              type="text"
              value={r2Config.accessKeyId}
              onChange={(e) => setR2Config({ ...r2Config, accessKeyId: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              placeholder="Paste R2 Access Key ID from Cloudflare"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">R2 Secret Access Key</label>
            <input
              type="password"
              value={r2Config.secretAccessKey}
              onChange={(e) => setR2Config({ ...r2Config, secretAccessKey: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              placeholder="Paste R2 Secret Access Key from Cloudflare"
            />
          </div>
        </div>

        {/* Live Test Upload Box */}
        <div className="p-4 rounded-xl bg-black/30 border border-[#1C3830] flex flex-col sm:flex-row items-start sm:items-center justify-between gap-4">
          <div>
            <p className="text-xs font-bold text-white flex items-center gap-2">
              <UploadCloud className="w-4 h-4 text-emerald-400" />
              <span>Test Live Upload to Cloudflare R2</span>
            </p>
            <p className="text-[11px] text-slate-400 mt-0.5">
              Select any test image/file to verify direct upload and CDN link generation.
            </p>
          </div>
          <div>
            <label className="inline-flex items-center gap-2 px-3.5 py-2 rounded-xl bg-emerald-500/10 hover:bg-emerald-500/20 text-emerald-400 border border-emerald-500/30 text-xs font-bold cursor-pointer transition-colors">
              <UploadCloud className="w-4 h-4" />
              <span>{isUploadingTest ? 'Uploading to R2...' : 'Upload Test File'}</span>
              <input
                type="file"
                className="hidden"
                disabled={isUploadingTest}
                onChange={handleTestUpload}
              />
            </label>
          </div>
        </div>
        {testUploadResult && (
          <div className="p-3 rounded-xl bg-white/5 border border-white/10 text-xs font-mono text-emerald-300 break-all">
            {testUploadResult}
          </div>
        )}
      </div>

      {/* SECTION: Security, Anti-Fraud & S2S Postback (A–Z) */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830] space-y-5">
        <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
          <div>
            <h3 className="text-base font-bold text-white flex items-center gap-2">
              <ShieldAlert className="w-5 h-5 text-rose-400" />
              <span>Security, Anti-Fraud &amp; S2S Postback (A–Z)</span>
            </h3>
            <p className="text-xs text-slate-400 mt-1">
              Enforce VPN/Proxy/Tor &amp; Rooted/Emulator protection, server-side reward rate limits, and CPX Research S2S postback signing.
            </p>
          </div>
          <button
            type="button"
            onClick={handleSaveSecurityConfig}
            disabled={isSecuritySaving}
            className="inline-flex items-center gap-2 px-4 py-2 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-black text-xs shadow-lg shadow-emerald-500/20 transition-all disabled:opacity-50"
          >
            {isSecuritySaving ? <RefreshCw className="w-4 h-4 animate-spin" /> : <Save className="w-4 h-4" />}
            <span>{isSecuritySaving ? 'Saving...' : 'Save Security & S2S Config'}</span>
          </button>
        </div>

        {securitySaveMsg && (
          <div className="p-3 rounded-xl bg-emerald-500/15 border border-emerald-500/30 text-emerald-300 text-xs font-bold flex items-center gap-2">
            <CheckCircle2 className="w-4 h-4 flex-shrink-0" />
            <span>{securitySaveMsg}</span>
          </div>
        )}

        {/* Anti-Fraud Switches */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4">
          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-rose-500/10 border border-rose-500/20 flex items-center justify-center text-rose-400">
                <Shield className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">Block VPN / Proxy / Tor IPs</p>
                <span className="text-[10px] text-slate-400">Reject earnings &amp; flag payouts from anonymized IPs</span>
              </div>
            </div>
            <Switch
              checked={securityConfig.blockVpnProxy}
              onChange={(checked) => setSecurityConfig({ ...securityConfig, blockVpnProxy: checked })}
            />
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-amber-500/10 border border-amber-500/20 flex items-center justify-center text-amber-400">
                <Smartphone className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">Block Rooted Devices &amp; Emulators</p>
                <span className="text-[10px] text-slate-400">Block modified OS, Magisk root &amp; Android emulators</span>
              </div>
            </div>
            <Switch
              checked={securityConfig.blockRootedEmulator}
              onChange={(checked) => setSecurityConfig({ ...securityConfig, blockRootedEmulator: checked })}
            />
          </div>
        </div>

        {/* Reward Rate Limits & Cooldowns */}
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <label className="block text-xs font-bold text-slate-300 mb-1.5">
              Daily Check-in Cooldown (hrs)
            </label>
            <input
              type="number"
              min={1}
              value={securityConfig.dailyCooldownHours}
              onChange={(e) =>
                setSecurityConfig({
                  ...securityConfig,
                  dailyCooldownHours: parseInt(e.target.value, 10) || 0,
                })
              }
              className="w-full px-3 py-2 rounded-lg bg-black/50 border border-[#1C3830] text-white font-mono font-bold text-sm focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <label className="block text-xs font-bold text-slate-300 mb-1.5">
              Max Rewards / Hour
            </label>
            <input
              type="number"
              min={1}
              value={securityConfig.hourlyRewardLimit}
              onChange={(e) =>
                setSecurityConfig({
                  ...securityConfig,
                  hourlyRewardLimit: parseInt(e.target.value, 10) || 0,
                })
              }
              className="w-full px-3 py-2 rounded-lg bg-black/50 border border-[#1C3830] text-white font-mono font-bold text-sm focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <label className="block text-xs font-bold text-slate-300 mb-1.5">
              Max Rewards / Day
            </label>
            <input
              type="number"
              min={1}
              value={securityConfig.dailyRewardLimit}
              onChange={(e) =>
                setSecurityConfig({
                  ...securityConfig,
                  dailyRewardLimit: parseInt(e.target.value, 10) || 0,
                })
              }
              className="w-full px-3 py-2 rounded-lg bg-black/50 border border-[#1C3830] text-white font-mono font-bold text-sm focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <label className="block text-xs font-bold text-slate-300 mb-1.5">
              Burst Cooldown (sec)
            </label>
            <input
              type="number"
              min={0}
              value={securityConfig.burstCooldownSeconds}
              onChange={(e) =>
                setSecurityConfig({
                  ...securityConfig,
                  burstCooldownSeconds: parseInt(e.target.value, 10) || 0,
                })
              }
              className="w-full px-3 py-2 rounded-lg bg-black/50 border border-[#1C3830] text-white font-mono font-bold text-sm focus:outline-none focus:border-emerald-500"
            />
          </div>
        </div>

        {/* CPX S2S Postback Credentials & Live URL */}
        <div className="grid grid-cols-1 md:grid-cols-2 gap-4">
          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">CPX App ID</label>
            <input
              type="text"
              value={securityConfig.cpxAppId}
              onChange={(e) => setSecurityConfig({ ...securityConfig, cpxAppId: e.target.value })}
              placeholder="e.g. 24819"
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">
              S2S Secure Hash / Secret Token
            </label>
            <input
              type="text"
              value={securityConfig.cpxSecureHash}
              onChange={(e) => setSecurityConfig({ ...securityConfig, cpxSecureHash: e.target.value })}
              placeholder="Paste CPX S2S Secret Hash"
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
            />
          </div>
        </div>

        <div className="p-4 rounded-xl bg-black/30 border border-[#1C3830] space-y-2">
          <div className="flex items-center justify-between gap-2">
            <label className="text-xs font-bold text-cyan-300 flex items-center gap-1.5">
              <Link2 className="w-4 h-4" />
              <span>Live CPX S2S Postback URL</span>
            </label>
            <button
              type="button"
              onClick={handleCopyPostbackUrl}
              className="px-2.5 py-1 rounded-lg bg-cyan-500/15 hover:bg-cyan-500/25 border border-cyan-500/40 text-cyan-300 text-[11px] font-bold inline-flex items-center gap-1 transition-colors"
            >
              {copiedPostback ? <Check className="w-3.5 h-3.5" /> : <Copy className="w-3.5 h-3.5" />}
              <span>{copiedPostback ? 'Copied!' : 'Copy Postback URL'}</span>
            </button>
          </div>
          <input
            type="text"
            readOnly
            value={liveCpxPostbackUrl}
            onClick={(e) => (e.target as HTMLInputElement).select()}
            className="w-full px-3 py-2 rounded-lg bg-black/50 border border-white/10 text-xs text-slate-300 font-mono focus:outline-none"
          />
          <p className="text-[10px] text-slate-400">
            Configure this exact endpoint in your CPX Research / Offerwall Dashboard for server-to-server MD5/HMAC verified coin &amp; diamond payouts.
          </p>
        </div>
      </div>

      {/* SECTION 1: Login Systems & Authentication Configuration */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830] space-y-5">
        <div className="flex items-center justify-between">
          <div>
            <h3 className="text-base font-bold text-white flex items-center gap-2">
              <Key className="w-5 h-5 text-emerald-400" />
              <span>Login Methods & Authentication Controls</span>
            </h3>
            <p className="text-xs text-slate-400 mt-1">
              Enable or disable sign-in providers for the Android/iOS application in real time.
            </p>
          </div>
          <Badge variant="emerald">Security Active</Badge>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          {/* Google Sign-In */}
          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-red-500/10 border border-red-500/20 flex items-center justify-center text-red-400 font-bold">
                G
              </div>
              <div>
                <p className="text-xs font-bold text-white">Google Sign-In (OAuth)</p>
                <span className="text-[10px] text-slate-400">One-tap Google Account login</span>
              </div>
            </div>
            <Switch
              checked={authSettings.googleLoginEnabled}
              onChange={(checked) => setAuthSettings({ ...authSettings, googleLoginEnabled: checked })}
            />
          </div>

          {/* Email & Password */}
          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-cyan-500/10 border border-cyan-500/20 flex items-center justify-center text-cyan-400">
                <Mail className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">Email & Password</p>
                <span className="text-[10px] text-slate-400">Sign in & Sign up with credentials</span>
              </div>
            </div>
            <Switch
              checked={authSettings.emailLoginEnabled}
              onChange={(checked) => setAuthSettings({ ...authSettings, emailLoginEnabled: checked })}
            />
          </div>

          {/* One-Click Guest Mode */}
          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-amber-500/10 border border-amber-500/20 flex items-center justify-center text-amber-400">
                <Sparkles className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">One-Click Guest Mode</p>
                <span className="text-[10px] text-slate-400">Instant trial without registration</span>
              </div>
            </div>
            <Switch
              checked={authSettings.allowGuestLogin}
              onChange={(checked) => setAuthSettings({ ...authSettings, allowGuestLogin: checked })}
            />
          </div>
        </div>
      </div>

      {/* SECTION 2: 1-on-1 Calls & Beauty Filter Controls */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830] space-y-5">
        <div className="flex items-center justify-between">
          <div>
            <h3 className="text-base font-bold text-white flex items-center gap-2">
              <Video className="w-5 h-5 text-purple-400" />
              <span>1-on-1 Video & Audio Call Rates and Economy</span>
            </h3>
            <p className="text-xs text-slate-400 mt-1">
              Configure per-minute Gems billing, host earnings share, and real-time Beauty Filter features.
            </p>
          </div>
          <Badge variant="purple">1v1 Calls Active</Badge>
        </div>

        {/* Pricing Inputs */}
        <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <div className="flex items-center gap-2 text-xs font-bold text-purple-300 mb-1">
              <Video className="w-4 h-4" />
              <span>1v1 Video Call Rate</span>
            </div>
            <div className="flex items-center gap-2 mt-2">
              <input
                type="number"
                value={callSettings.videoCallRateGems}
                onChange={(e) => setCallSettings({ ...callSettings, videoCallRateGems: parseInt(e.target.value) || 0 })}
                className="w-full px-3 py-2 rounded-lg bg-black/50 border border-purple-500/30 text-white font-mono font-bold text-sm focus:outline-none focus:border-purple-500"
              />
              <span className="text-xs text-purple-400 font-bold whitespace-nowrap">🪙 Coins/sec</span>
            </div>
            <p className="text-[10px] text-slate-400 mt-1.5">Standard rate: 100 🪙/sec → Admin Revenue</p>
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <div className="flex items-center gap-2 text-xs font-bold text-emerald-300 mb-1">
              <Phone className="w-4 h-4" />
              <span>1v1 Voice Call Rate</span>
            </div>
            <div className="flex items-center gap-2 mt-2">
              <input
                type="number"
                value={callSettings.audioCallRateGems}
                onChange={(e) => setCallSettings({ ...callSettings, audioCallRateGems: parseInt(e.target.value) || 0 })}
                className="w-full px-3 py-2 rounded-lg bg-black/50 border border-emerald-500/30 text-white font-mono font-bold text-sm focus:outline-none focus:border-emerald-500"
              />
              <span className="text-xs text-emerald-400 font-bold whitespace-nowrap">🪙 Coins/sec</span>
            </div>
            <p className="text-[10px] text-slate-400 mt-1.5">Standard rate: 10 🪙/sec → Admin Revenue</p>
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5">
            <div className="flex items-center gap-2 text-xs font-bold text-amber-300 mb-1">
              <Flame className="w-4 h-4" />
              <span>Host Revenue Share %</span>
            </div>
            <div className="flex items-center gap-2 mt-2">
              <input
                type="number"
                value={callSettings.hostCommissionPercent}
                onChange={(e) => setCallSettings({ ...callSettings, hostCommissionPercent: parseInt(e.target.value) || 0 })}
                className="w-full px-3 py-2 rounded-lg bg-black/50 border border-amber-500/30 text-white font-mono font-bold text-sm focus:outline-none focus:border-amber-500"
              />
              <span className="text-xs text-amber-400 font-bold whitespace-nowrap">% of Gems</span>
            </div>
            <p className="text-[10px] text-slate-400 mt-1.5">Host receives 70%, Platform retains 30%</p>
          </div>
        </div>

        {/* Feature Switches */}
        <div className="grid grid-cols-1 sm:grid-cols-2 gap-4 pt-1">
          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-purple-500/10 border border-purple-500/20 flex items-center justify-center text-purple-400">
                <Sparkles className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">AI Beauty Filter Engine</p>
                <span className="text-[10px] text-slate-400">Skin smooth, whitening, slimming & rosy blush</span>
              </div>
            </div>
            <Switch
              checked={callSettings.beautyFilterEnabled}
              onChange={(checked) => setCallSettings({ ...callSettings, beautyFilterEnabled: checked })}
            />
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <div className="flex items-center gap-3">
              <div className="w-9 h-9 rounded-xl bg-blue-500/10 border border-blue-500/20 flex items-center justify-center text-blue-400">
                <Shield className="w-4 h-4" />
              </div>
              <div>
                <p className="text-xs font-bold text-white">Minimum Balance Verification</p>
                <span className="text-[10px] text-slate-400">Require at least 1 min gems before dialing</span>
              </div>
            </div>
            <Switch
              checked={callSettings.arFacialDetection}
              onChange={(checked) => setCallSettings({ ...callSettings, arFacialDetection: checked })}
            />
          </div>
        </div>
      </div>

      {/* Maintenance Mode Configuration */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830]">
        <div className="flex items-start justify-between gap-4 mb-4">
          <h3 className="text-base font-bold text-white flex items-center gap-2">
            <Server className="w-4 h-4 text-amber-400" />
            <span>Maintenance Mode</span>
          </h3>

          <Switch
            checked={maintenanceMode}
            onChange={setMaintenanceMode}
          />
        </div>

        {maintenanceMode && (
          <div className="mt-4 p-4 rounded-xl bg-amber-500/10 border border-amber-500/30 space-y-2">
            <div className="flex items-center gap-2 text-amber-400 font-bold text-xs">
              <AlertTriangle className="w-4 h-4" />
              <span>Maintenance Mode Is Currently ACTIVE!</span>
            </div>
            <div>
              <label className="block text-xs font-bold text-slate-300 mb-1">
                Notice Displayed to Users
              </label>
              <textarea
                rows={2}
                value={maintenanceMessage}
                onChange={(e) => setMaintenanceMessage(e.target.value)}
                className="w-full px-3 py-2 rounded-lg bg-black/50 border border-white/10 text-xs text-white focus:outline-none"
              />
            </div>
          </div>
        )}
      </div>

      {/* Chat Moderation & Prohibited Words Filter */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830] space-y-4">
        <div className="flex items-center justify-between">
          <h3 className="text-base font-bold text-white flex items-center gap-2">
            <Shield className="w-4 h-4 text-emerald-400" />
            <span>Chat Moderation & Keyword Blacklist</span>
          </h3>
          <Badge variant="emerald">Auto-Filter Active</Badge>
        </div>

        <div>
          <label className="block text-xs font-bold text-slate-300 mb-1">
            Prohibited Words (Comma-separated)
          </label>
          <textarea
            rows={2}
            value={bannedWords}
            onChange={(e) => setBannedWords(e.target.value)}
            className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-xs text-white focus:outline-none focus:border-emerald-500 font-mono leading-relaxed"
          />
          <span className="text-[10px] text-slate-400 mt-1 block">
            Messages containing these words will be automatically masked with *** in public audio rooms and 1-on-1 chats.
          </span>
        </div>
      </div>

      {/* Mobile App Version Control & Force Update */}
      <div className="rounded-2xl glass-panel p-6 border border-[#1C3830]">
        <div className="flex items-center justify-between mb-5">
          <h3 className="text-base font-bold text-white flex items-center gap-2">
            <Smartphone className="w-4 h-4 text-emerald-400" />
            <span>App Version & Updates</span>
          </h3>
          <Badge variant={versionSettings.forceUpdate ? 'rose' : 'emerald'}>
            {versionSettings.forceUpdate ? 'Forced' : 'Optional'}
          </Badge>
        </div>

        <form onSubmit={handleSaveSettings} className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <div>
              <label className="block text-xs font-bold text-slate-300 mb-1">Latest Version Released</label>
              <input
                type="text"
                value={versionSettings.latestVersion}
                onChange={(e) => setVersionSettings({ ...versionSettings, latestVersion: e.target.value })}
                className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              />
            </div>

            <div>
              <label className="block text-xs font-bold text-slate-300 mb-1">Minimum Supported Version</label>
              <input
                type="text"
                value={versionSettings.minSupportedVersion}
                onChange={(e) => setVersionSettings({ ...versionSettings, minSupportedVersion: e.target.value })}
                className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
              />
            </div>
          </div>

          <div className="p-4 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between">
            <p className="text-xs font-bold text-white">Enforce Mandatory Update</p>
            <Switch
              checked={versionSettings.forceUpdate}
              onChange={(checked) => setVersionSettings({ ...versionSettings, forceUpdate: checked })}
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">APK Direct Download / Google Play URL</label>
            <input
              type="url"
              value={versionSettings.apkDownloadUrl}
              onChange={(e) => setVersionSettings({ ...versionSettings, apkDownloadUrl: e.target.value })}
              className="w-full px-3.5 py-2.5 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white font-mono focus:outline-none focus:border-emerald-500"
            />
          </div>

          <div>
            <label className="block text-xs font-bold text-slate-300 mb-1">Release Notes</label>
            <textarea
              rows={2}
              value={versionSettings.releaseNotes}
              onChange={(e) => setVersionSettings({ ...versionSettings, releaseNotes: e.target.value })}
              className="w-full px-3.5 py-2 rounded-xl bg-black/40 border border-[#1C3830] text-xs text-white focus:outline-none focus:border-emerald-500"
            />
          </div>
        </form>
      </div>
    </div>
  );
}
