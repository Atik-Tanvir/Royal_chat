'use client';

import React, { useState, useEffect, useMemo } from 'react';
import { supabase, WithdrawalRecord, ProfileRecord } from '../../shared/lib/supabase';
import {
  analyzeWithdrawalsFraud,
  extractTargetNumber,
  FraudAnalysis,
  DeviceRegRecord,
} from '../../shared/lib/fraudDetector';
import { Badge } from '../../shared/components/ui/Badge';
import { Modal } from '../../shared/components/ui/Modal';
import { Switch } from '../../shared/components/ui/Switch';
import { PaymentMethodLogo } from '../../shared/components/ui/PaymentMethodLogo';
import { formatGems, formatUSD, formatDate } from '../../shared/lib/utils';
import {
  DollarSign,
  Sliders,
  CheckCircle2,
  Copy,
  Sparkles,
  Download,
  AlertTriangle,
  ShieldAlert,
  ShieldCheck,
  Search,
  Check,
  AlertCircle,
  FileSearch,
  Smartphone,
  Globe,
  Coins,
  RefreshCw,
  XCircle,
} from 'lucide-react';

interface VerificationRecord {
  method: string;
  contact: string;
  verifiedAt: string;
}

interface DeviceProfileRecord {
  deviceId: string;
  androidId?: string;
  model?: string;
  osVersion?: string;
  isEmulator?: boolean;
  isRooted?: boolean;
  method?: string;
}

interface CoinTxRecord {
  id?: string;
  user_id: string;
  type: string;
  amount: number;
  balance_after?: number;
  description?: string;
  created_at: string;
}

// Mock fallback data strictly featuring supported gateways without country mentions
const mockWithdrawals: WithdrawalRecord[] = [
  {
    id: 'WD-89104',
    user_id: 'usr_201',
    user_name: 'Nusrat Jahan',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_tania_royal.jpg',
    gateway: 'bKash',
    account_number: '01712345678 [Name: Nusrat Jahan]',
    amount: 15.0,
    gems: 150000,
    status: 'Pending',
    created_at: new Date().toISOString(),
  },
  {
    id: 'WD-89105',
    user_id: 'usr_304',
    user_name: 'Arjun Verma',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_mehedi_boss.jpg',
    gateway: 'Google Pay',
    account_number: 'arjun.verma@okhdfcbank [Name: Arjun Verma]',
    amount: 25.0,
    gems: 250000,
    status: 'Pending',
    created_at: new Date(Date.now() - 1800000).toISOString(),
  },
  {
    id: 'WD-89106',
    user_id: 'usr_202',
    user_name: 'Mehedi Hasan',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_shihab_star.jpg',
    gateway: 'Nagad',
    account_number: '01987654321 [Name: Mehedi Hasan]',
    amount: 10.0,
    gems: 100000,
    status: 'Pending',
    created_at: new Date(Date.now() - 3600000).toISOString(),
  },
  {
    id: 'WD-89107',
    user_id: 'usr_305',
    user_name: 'Pooja Sharma',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_priya_live.jpg',
    gateway: 'PhonePe',
    account_number: '9876543210@ybl [Name: Pooja Sharma]',
    amount: 50.0,
    gems: 500000,
    status: 'Approved',
    transaction_id: 'UPI_9823487192',
    admin_note: 'Paid via PhonePe Business',
    created_at: new Date(Date.now() - 7200000).toISOString(),
  },
  {
    id: 'WD-89108',
    user_id: 'usr_999_fake',
    user_name: 'Clone Account #2',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_zarina_vip.jpg',
    gateway: 'bKash',
    account_number: '01712345678 [Name: Same Number Fraud]',
    amount: 8.0,
    gems: 80000,
    status: 'Pending',
    created_at: new Date(Date.now() - 900000).toISOString(),
  },
  {
    id: 'WD-89109',
    user_id: 'usr_105',
    user_name: 'Spam User',
    user_avatar: 'https://pub-24addd4f2203427489399f391ba11669.r2.dev/avatars/host_shihab_star.jpg',
    gateway: 'Nagad',
    account_number: '012345 [Name: Short Number]',
    amount: 2.0,
    gems: 20000,
    status: 'Pending',
    created_at: new Date(Date.now() - 1200000).toISOString(),
  },
];

export default function WithdrawalsPage() {
  const [withdrawals, setWithdrawals] = useState<WithdrawalRecord[]>(mockWithdrawals);
  const [profilesById, setProfilesById] = useState<Record<string, ProfileRecord>>({});
  const [deviceRegistrations, setDeviceRegistrations] = useState<DeviceRegRecord[]>([]);
  const [ipLogsByUser, setIpLogsByUser] = useState<Record<string, any[]>>({});
  const [securityFlagsByUser, setSecurityFlagsByUser] = useState<Record<string, string[]>>({});
  const [verificationByUser, setVerificationByUser] = useState<Record<string, VerificationRecord>>({});
  const [verifiedUsers, setVerifiedUsers] = useState<Set<string>>(new Set());
  const [deviceProfilesByUser, setDeviceProfilesByUser] = useState<Record<string, DeviceProfileRecord>>({});
  const [filter, setFilter] = useState<'All' | 'Pending' | 'Approved' | 'Rejected'>('All');
  const [gatewayFilter, setGatewayFilter] = useState<string>('All');
  const [riskFilter, setRiskFilter] = useState<'All' | 'HighRisk' | 'LowRisk'>('All');
  const [searchQuery, setSearchQuery] = useState('');
  const [activeTx, setActiveTx] = useState<WithdrawalRecord | null>(null);
  const [actionType, setActionType] = useState<'approve' | 'reject'>('approve');
  const [proofNote, setProofNote] = useState('');
  const [auditTargetTx, setAuditTargetTx] = useState<WithdrawalRecord | null>(null);
  const [auditCoinTxs, setAuditCoinTxs] = useState<CoinTxRecord[]>([]);
  const [isAuditLoading, setIsAuditLoading] = useState(false);
  const [copiedTargetId, setCopiedTargetId] = useState<string | null>(null);
  const [mounted, setMounted] = useState(false);

  // Unified Manual Payout Gateways State (10 Official Methods)
  const [gateways, setGateways] = useState({
    bKash: true,
    nagad: true,
    binanceBep20: true,
    rocket: true,
    epay: true,
    googlePay: true,
    phonePe: true,
    paytm: true,
    pkrBankTransfer: true,
    easypaisa: true,
    minWithdrawalUsd: 5,
  });
  const [isGatewaySaved, setIsGatewaySaved] = useState(false);

  useEffect(() => {
    setMounted(true);
  }, []);

  useEffect(() => {
    async function loadWithdrawals() {
      try {
        const [{ data: wdData }, { data: profData }, { data: sysData }] = await Promise.all([
          supabase.from('withdrawals').select('*').order('created_at', { ascending: false }),
          supabase.from('profiles').select('*'),
          supabase
            .from('system_messages')
            .select('type, title, content, created_at')
            .in('type', [
              'device_registration',
              'withdrawal_gateways',
              'ip_security_log',
              'security_flag',
              'account_verification',
              'reward_rate_log',
            ])
            .order('created_at', { ascending: false }),
        ]);

        if (wdData && wdData.length > 0) {
          setWithdrawals(wdData as WithdrawalRecord[]);
        }

        if (profData && profData.length > 0) {
          const map: Record<string, ProfileRecord> = {};
          (profData as ProfileRecord[]).forEach((p) => {
            if (p.id) map[p.id] = p;
          });
          setProfilesById(map);
        }

        if (sysData && sysData.length > 0) {
          const regs: DeviceRegRecord[] = [];
          const ipLogs: Record<string, any[]> = {};
          const secFlags: Record<string, string[]> = {};
          const verByUser: Record<string, VerificationRecord> = {};
          const verUsers = new Set<string>();
          const devProfiles: Record<string, DeviceProfileRecord> = {};
          let savedGwLoaded = false;

          const pushSecurityFlag = (uid: string, label: string) => {
            if (!uid || !label) return;
            if (!secFlags[uid]) secFlags[uid] = [];
            if (!secFlags[uid].includes(label)) {
              secFlags[uid].push(label);
            }
          };

          sysData.forEach((row: any) => {
            try {
              const parsed = JSON.parse(row.content || '{}');
              const uid = String(parsed.user_id || parsed.userId || '').trim();

              if (row.type === 'device_registration') {
                const deviceId = parsed.device_id || parsed.deviceId || row.title;
                if (deviceId && uid) {
                  regs.push({
                    deviceId: String(deviceId),
                    userId: uid,
                    method: parsed.method,
                    hint: parsed.hint,
                  });
                  const isEmulator = Boolean(parsed.is_emulator ?? parsed.isEmulator);
                  const isRooted = Boolean(parsed.is_rooted ?? parsed.isRooted);
                  if (!devProfiles[uid]) {
                    devProfiles[uid] = {
                      deviceId: String(deviceId),
                      androidId: parsed.android_id || parsed.androidId,
                      model: parsed.model || parsed.device_model || parsed.deviceModel,
                      osVersion: parsed.os_version || parsed.osVersion || parsed.os,
                      isEmulator,
                      isRooted,
                      method: parsed.method,
                    };
                  }
                  if (isRooted) pushSecurityFlag(uid, 'Rooted Device');
                  if (isEmulator) pushSecurityFlag(uid, 'Emulator Detected');
                }
              } else if (row.type === 'withdrawal_gateways' && !savedGwLoaded) {
                savedGwLoaded = true;
                setGateways((prev) => ({ ...prev, ...parsed }));
              } else if (row.type === 'ip_security_log') {
                const targetUid = uid;
                if (targetUid) {
                  if (!ipLogs[targetUid]) ipLogs[targetUid] = [];
                  const isVpn = Boolean(parsed.is_vpn ?? parsed.isVpn ?? parsed.isVpnOrProxy ?? parsed.vpn);
                  const isProxy = Boolean(parsed.is_proxy ?? parsed.isProxy ?? parsed.isVpnOrProxy ?? parsed.proxy);
                  const isTor = Boolean(parsed.is_tor ?? parsed.isTor ?? parsed.tor);
                  const isDatacenter = Boolean(parsed.is_datacenter ?? parsed.isDatacenter);
                  const blocked = Boolean(parsed.blocked ?? parsed.is_blocked ?? parsed.isBlocked);
                  const ipAddr = parsed.ip || parsed.ip_address || parsed.ipAddress || 'Unknown';
                  ipLogs[targetUid].push({
                    ...parsed,
                    ip: ipAddr,
                    country: parsed.country || parsed.country_code || '—',
                    isp: parsed.isp || parsed.org || parsed.asn || '—',
                    isVpn,
                    isProxy,
                    isTor,
                    isDatacenter,
                    blocked,
                    created_at: row.created_at,
                  });
                  if (blocked || isVpn || isProxy || isTor || isDatacenter) {
                    const tags = [
                      isVpn ? 'VPN' : null,
                      isProxy ? 'Proxy' : null,
                      isTor ? 'Tor' : null,
                      isDatacenter ? 'Datacenter' : null,
                    ]
                      .filter(Boolean)
                      .join('/');
                    pushSecurityFlag(
                      targetUid,
                      `${tags || 'VPN/Proxy'} Blocked (${ipAddr})`
                    );
                  }
                }
              } else if (row.type === 'security_flag') {
                const targetUid = uid;
                if (targetUid) {
                  if (Array.isArray(parsed.flags)) {
                    parsed.flags.forEach((f: any) => pushSecurityFlag(targetUid, String(f)));
                  }
                  const reason =
                    parsed.reason ||
                    parsed.flag ||
                    parsed.message ||
                    parsed.category ||
                    row.title;
                  if (reason && reason !== targetUid) {
                    pushSecurityFlag(targetUid, String(reason));
                  }
                }
              } else if (row.type === 'account_verification') {
                const targetUid = uid || String(row.title || '').trim();
                const isVerified =
                  parsed.verified !== false &&
                  parsed.status !== 'unverified' &&
                  parsed.status !== 'rejected';
                if (targetUid && isVerified) {
                  verUsers.add(targetUid);
                  if (!verByUser[targetUid]) {
                    verByUser[targetUid] = {
                      method: String(parsed.method || parsed.provider || 'Email'),
                      contact: String(
                        parsed.contact || parsed.email || parsed.phone || parsed.identifier || 'Verified'
                      ),
                      verifiedAt: String(parsed.verified_at || parsed.verifiedAt || row.created_at || ''),
                    };
                  }
                }
              } else if (row.type === 'reward_rate_log') {
                const targetUid = uid;
                if (
                  targetUid &&
                  (parsed.blocked ||
                    parsed.rate_limited ||
                    parsed.rateLimited ||
                    parsed.burst ||
                    parsed.exceeded)
                ) {
                  pushSecurityFlag(
                    targetUid,
                    `Burst Rate Limit (${parsed.reason || parsed.actionType || parsed.action || 'Excessive Claims'})`
                  );
                }
              }
            } catch {
              // ignore non-json rows
            }
          });
          setDeviceRegistrations(regs);
          setIpLogsByUser(ipLogs);
          setSecurityFlagsByUser(secFlags);
          setVerificationByUser(verByUser);
          setVerifiedUsers(verUsers);
          setDeviceProfilesByUser(devProfiles);
        }
      } catch {
        // Fallback to mock
      }
    }
    loadWithdrawals();
  }, []);

  // Calculate local / crypto currency payout
  function getLocalPayout(gateway: string, amountUsd: number): { text: string; code: string; symbol: string; value: number } {
    const gw = (gateway || '').toLowerCase();
    if (gw.includes('binance')) {
      return { text: `${amountUsd.toFixed(2)} USDT (BEP20)`, code: 'USDT', symbol: '$', value: amountUsd };
    }
    if (gw.includes('epay')) {
      return { text: `$${amountUsd.toFixed(2)} USD`, code: 'USD', symbol: '$', value: amountUsd };
    }
    if (gw.includes('pkr') || gw.includes('bank') || gw.includes('easypaisa')) {
      const val = Math.round(amountUsd * 278);
      return { text: `Rs ${val.toLocaleString()} PKR`, code: 'PKR', symbol: 'Rs', value: val };
    }
    if (gw.includes('google') || gw.includes('paytm') || gw.includes('phonepe') || gw.includes('india')) {
      const val = Math.round(amountUsd * 86);
      return { text: `₹ ${val.toLocaleString()} INR`, code: 'INR', symbol: '₹', value: val };
    }
    const val = Math.round(amountUsd * 120);
    return { text: `৳ ${val.toLocaleString()} BDT`, code: 'BDT', symbol: '৳', value: val };
  }

  // Advanced Fraud Detection Engine (Multi-Account, Banned User, Device Farming, Gem Ledger, Threshold, Wallet Format, 24h Velocity, Security Flags & Verification)
  const fraudReports = useMemo<Record<string, FraudAnalysis>>(() => {
    return analyzeWithdrawalsFraud({
      withdrawals,
      profilesById,
      deviceRegistrations,
      minUsdThreshold: gateways.minWithdrawalUsd,
      securityFlagsByUser,
      verifiedUsers,
    });
  }, [
    withdrawals,
    profilesById,
    deviceRegistrations,
    gateways.minWithdrawalUsd,
    securityFlagsByUser,
    verifiedUsers,
  ]);

  // Filtering
  const filtered = useMemo(() => {
    return withdrawals.filter((w) => {
      if (filter !== 'All' && w.status !== filter) return false;

      if (gatewayFilter !== 'All') {
        if (!w.gateway.toLowerCase().includes(gatewayFilter.toLowerCase())) return false;
      }

      const report = fraudReports[w.id];
      if (riskFilter === 'HighRisk' && report?.riskLevel !== 'HIGH') return false;
      if (riskFilter === 'LowRisk' && report?.riskLevel !== 'LOW') return false;

      if (searchQuery.trim()) {
        const q = searchQuery.toLowerCase();
        const num = (w.account_number || '').toLowerCase();
        const uname = (w.user_name || '').toLowerCase();
        const uid = (w.user_id || '').toLowerCase();
        const wid = w.id.toLowerCase();
        return num.includes(q) || uname.includes(q) || uid.includes(q) || wid.includes(q);
      }

      return true;
    });
  }, [withdrawals, filter, gatewayFilter, riskFilter, searchQuery, fraudReports]);

  // Stats
  const totalPendingUsd = withdrawals
    .filter((w) => w.status === 'Pending')
    .reduce((sum, w) => sum + w.amount, 0);

  const totalApprovedUsd = withdrawals
    .filter((w) => w.status === 'Approved')
    .reduce((sum, w) => sum + w.amount, 0);

  const highRiskCount = Object.values(fraudReports).filter((r) => r.riskLevel === 'HIGH').length;

  function copyText(text: string, id: string) {
    if (!text) return;
    navigator.clipboard.writeText(text);
    setCopiedTargetId(id);
    setTimeout(() => setCopiedTargetId(null), 2000);
  }

  async function openAuditInspector(w: WithdrawalRecord) {
    setAuditTargetTx(w);
    setAuditCoinTxs([]);
    setIsAuditLoading(true);
    try {
      const { data, error } = await supabase
        .from('coin_transactions')
        .select('id, user_id, type, amount, balance_after, description, created_at')
        .eq('user_id', w.user_id)
        .order('created_at', { ascending: false })
        .limit(25);
      if (!error && Array.isArray(data)) {
        setAuditCoinTxs(data as CoinTxRecord[]);
      }
    } catch (err) {
      console.error('Failed to load coin_transactions audit ledger:', err);
    } finally {
      setIsAuditLoading(false);
    }
  }

  function autoGenerateTrxId() {
    const gw = (activeTx?.gateway || '').toUpperCase();
    const prefix = gw.includes('BKASH')
      ? 'BK'
      : gw.includes('NAGAD')
      ? 'NG'
      : gw.includes('BINANCE')
      ? 'BNB'
      : gw.includes('ROCKET')
      ? 'RK'
      : gw.includes('EPAY')
      ? 'EP'
      : gw.includes('GOOGLE')
      ? 'GP'
      : gw.includes('PHONEPE')
      ? 'PP'
      : gw.includes('PAYTM')
      ? 'PT'
      : gw.includes('PKR') || gw.includes('BANK')
      ? 'PKR'
      : gw.includes('EASYPAISA')
      ? 'EZ'
      : 'TRX';
    const rand = Math.random().toString(36).substring(2, 7).toUpperCase();
    const timePart = Date.now().toString(36).substring(3).toUpperCase();
    setProofNote(`${prefix}_${timePart}${rand}`);
  }

  async function handleSaveGateways() {
    try {
      await supabase.from('system_messages').insert({
        title: 'Withdrawal Gateways Updated',
        content: JSON.stringify(gateways),
        type: 'withdrawal_gateways',
        is_read: true,
      });
    } catch (err) {
      console.error(err);
    }
    setIsGatewaySaved(true);
    setTimeout(() => setIsGatewaySaved(false), 2000);
  }

  async function handleDecisionSubmit(e: React.FormEvent) {
    e.preventDefault();
    if (!activeTx) return;

    const newStatus = actionType === 'approve' ? 'Approved' : 'Rejected';
    const wasPending = activeTx.status === 'Pending';

    setWithdrawals((prev) =>
      prev.map((w) =>
        w.id === activeTx.id
          ? {
              ...w,
              status: newStatus,
              transaction_id: actionType === 'approve' ? proofNote : w.transaction_id,
              admin_note: proofNote,
            }
          : w
      )
    );

    try {
      await supabase
        .from('withdrawals')
        .update({
          status: newStatus,
          transaction_id: actionType === 'approve' ? proofNote : null,
          admin_note: proofNote,
          processed_at: new Date().toISOString(),
        })
        .eq('id', activeTx.id);

      // Refund gems automatically when rejecting a Pending withdrawal
      if (actionType === 'reject' && wasPending && activeTx.user_id && activeTx.gems > 0) {
        const currentProfile = profilesById[activeTx.user_id];
        if (currentProfile) {
          const refundedBalance = (currentProfile.gem_balance || 0) + activeTx.gems;
          await supabase
            .from('profiles')
            .update({ gem_balance: refundedBalance })
            .eq('id', activeTx.user_id);
          setProfilesById((prev) => ({
            ...prev,
            [activeTx.user_id]: { ...currentProfile, gem_balance: refundedBalance },
          }));
        }
      }

      await supabase.from('system_messages').insert({
        title: actionType === 'approve' ? 'Payout Disbursed' : 'Withdrawal Rejected & Gems Refunded',
        content: `[Target: ${activeTx.user_id}] Request ${activeTx.id} (${formatUSD(activeTx.amount)} via ${activeTx.gateway}) marked ${newStatus}. Note: ${proofNote}`,
        type: 'payout_decision',
        is_read: false,
      });
    } catch (err) {
      console.error(err);
    }

    setActiveTx(null);
    setProofNote('');
  }

  function exportWithdrawalsCSV() {
    const dataToExport = filtered.length > 0 ? filtered : withdrawals;
    const headers = [
      'ID',
      'Date',
      'User Name',
      'User ID',
      'Gateway',
      'Recipient Number / UPI',
      'Amount USD',
      'Local Payout',
      'Gems',
      'Risk Level',
      'Fraud Flags',
      'Status',
      'Transaction ID',
      'Admin Note',
    ];

    const rows = dataToExport.map((w) => {
      const report = fraudReports[w.id];
      const local = getLocalPayout(w.gateway, w.amount);
      return [
        `"${w.id}"`,
        `"${w.created_at || ''}"`,
        `"${(w.user_name || '').replace(/"/g, '""')}"`,
        `"${w.user_id || ''}"`,
        `"${(w.gateway || '').replace(/"/g, '""')}"`,
        `"${(w.account_number || '').replace(/"/g, '""')}"`,
        w.amount,
        `"${local.text}"`,
        w.gems,
        `"${report?.riskLevel || 'LOW'}"`,
        `"${(report?.flags || []).join('; ').replace(/"/g, '""')}"`,
        `"${w.status}"`,
        `"${(w.transaction_id || '').replace(/"/g, '""')}"`,
        `"${(w.admin_note || '').replace(/"/g, '""')}"`,
      ];
    });

    const csvContent =
      'data:text/csv;charset=utf-8,' +
      [headers.join(','), ...rows.map((e) => e.join(','))].join('\n');

    const encodedUri = encodeURI(csvContent);
    const link = document.createElement('a');
    link.setAttribute('href', encodedUri);
    const dateStr = new Date().toISOString().split('T')[0];
    link.setAttribute('download', `royalchat_payouts_${dateStr}.csv`);
    document.body.appendChild(link);
    link.click();
    document.body.removeChild(link);
  }

  return (
    <div className="space-y-6">
      {/* Top Header */}
      <div className="flex flex-col lg:flex-row lg:items-center justify-between gap-4">
        <div>
          <h2 className="text-xl sm:text-2xl font-black text-white flex items-center gap-2">
            <DollarSign className="w-6 h-6 text-emerald-400" />
            <span>Payout Requests & Fraud Protection</span>
          </h2>
          <p className="text-xs text-slate-400 mt-1">
            Pending / Under Review — Manual Admin Approval Only (IP/VPN, Device Fingerprint &amp; Earning Ledger Verified) • bKash, Nagad, Binance (BEP20), Rocket, Epay, Google Pay, PhonePe, Paytm, PKR Bank Transfer &amp; Easypaisa • Min $5.00 USD (50,000 💎)
          </p>
        </div>

        <div className="flex flex-wrap items-center gap-2.5">
          <button
            onClick={exportWithdrawalsCSV}
            title="Download CSV spreadsheet"
            className="px-3.5 py-1.5 rounded-xl bg-emerald-500/15 hover:bg-emerald-500/25 border border-emerald-500/40 text-emerald-300 font-bold text-xs flex items-center gap-1.5 transition-all shadow-sm"
          >
            <Download className="w-3.5 h-3.5" />
            <span>Export CSV</span>
          </button>

          {/* Status Filter */}
          <div className="flex items-center gap-1 bg-[#11221D] p-1.5 rounded-xl border border-[#1C3830]">
            {(['All', 'Pending', 'Approved', 'Rejected'] as const).map((status) => (
              <button
                key={status}
                onClick={() => setFilter(status)}
                className={`px-3 py-1 rounded-lg text-xs font-bold transition-colors ${
                  filter === status
                    ? 'bg-emerald-500 text-slate-950 shadow-sm'
                    : 'text-slate-400 hover:text-white'
                }`}
              >
                {status}
              </button>
            ))}
          </div>
        </div>
      </div>

      {/* KPI Stats */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3">
        <div className="p-4 rounded-2xl glass-panel border border-amber-500/20">
          <span className="text-xs font-bold text-slate-400 uppercase">Pending Review</span>
          <p className="text-2xl font-black text-amber-400 mt-1">{formatUSD(totalPendingUsd)}</p>
          <span className="text-[11px] text-slate-500">Requires owner disbursement</span>
        </div>

        <div className="p-4 rounded-2xl glass-panel border border-emerald-500/20">
          <span className="text-xs font-bold text-slate-400 uppercase">Disbursed (Approved)</span>
          <p className="text-2xl font-black text-emerald-400 mt-1">{formatUSD(totalApprovedUsd)}</p>
          <span className="text-[11px] text-slate-500">Completed payouts</span>
        </div>

        <div className="p-4 rounded-2xl glass-panel border border-rose-500/25 bg-rose-950/20">
          <span className="text-xs font-bold text-rose-300 uppercase flex items-center gap-1.5">
            <ShieldAlert className="w-3.5 h-3.5 text-rose-400" />
            <span>Fraud Alerts Detected</span>
          </span>
          <p className="text-2xl font-black text-rose-400 mt-1">{highRiskCount} Suspicious</p>
          <span className="text-[11px] text-rose-400/80">Multi-account, device farm, banned & velocity checks</span>
        </div>
      </div>

      {/* How Fraud Detection Works Guide */}
      <div className="p-4 rounded-2xl glass-panel border border-rose-500/20 bg-rose-950/10 space-y-2">
        <div className="flex items-center justify-between">
          <h3 className="text-xs font-black text-rose-300 flex items-center gap-1.5 uppercase tracking-wider">
            <ShieldAlert className="w-4 h-4 text-rose-400" />
            <span>Automated Fraud Detection Rules (7 Active Checks)</span>
          </h3>
          <span className="text-[10px] text-slate-400">Cross-checks withdrawals × profiles × device logs</span>
        </div>
        <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-2 text-[11px] text-slate-300">
          <div className="p-2 rounded-lg bg-black/30 border border-white/5">
            <strong className="text-rose-400">1. Multi-Account Wallet (+50)</strong>
            <p className="text-[10px] text-slate-400 mt-0.5">Flags same bKash/Nagad/UPI shared by &gt;1 user ID.</p>
          </div>
          <div className="p-2 rounded-lg bg-black/30 border border-white/5">
            <strong className="text-rose-400">2. Device Farm &amp; Banned (+45/+80)</strong>
            <p className="text-[10px] text-slate-400 mt-0.5">Matches shared <code className="text-amber-300">device_id</code> clusters &amp; banned profiles.</p>
          </div>
          <div className="p-2 rounded-lg bg-black/30 border border-white/5">
            <strong className="text-amber-300">3. Gem-to-USD &amp; Format (+40/+35)</strong>
            <p className="text-[10px] text-slate-400 mt-0.5">Verifies <code className="text-cyan-300">10,000 💎 = $1 (900K Red Coins)</code> &amp; valid wallet regex.</p>
          </div>
          <div className="p-2 rounded-lg bg-black/30 border border-white/5">
            <strong className="text-cyan-300">4. Threshold &amp; Velocity (+40/+25)</strong>
            <p className="text-[10px] text-slate-400 mt-0.5">Blocks under-${gateways.minWithdrawalUsd} claims &amp; ≥3 payouts in 24h.</p>
          </div>
        </div>
      </div>

      {/* Gateways & Threshold Control */}
      <div className="p-4 rounded-2xl glass-panel border border-[#1C3830] space-y-3">
        <div className="flex items-center justify-between pb-2 border-b border-[#1C3830]">
          <h3 className="text-xs font-bold text-white flex items-center gap-2">
            <Sliders className="w-4 h-4 text-emerald-400" />
            <span>Active Payout Gateways (Unified Dropdown Methods)</span>
          </h3>
          <button
            onClick={handleSaveGateways}
            className="px-3 py-1 rounded-lg bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-bold text-[11px] transition-colors flex items-center gap-1"
          >
            {isGatewaySaved ? <CheckCircle2 className="w-3.5 h-3.5" /> : null}
            <span>{isGatewaySaved ? 'Saved!' : 'Save Settings'}</span>
          </button>
        </div>

        <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
          {[
            { key: 'bKash', label: 'bKash' },
            { key: 'nagad', label: 'Nagad' },
            { key: 'binanceBep20', label: 'Binance (BEP20)' },
            { key: 'rocket', label: 'Rocket' },
            { key: 'epay', label: 'Epay' },
            { key: 'googlePay', label: 'Google Pay' },
            { key: 'phonePe', label: 'PhonePe' },
            { key: 'paytm', label: 'Paytm' },
            { key: 'pkrBankTransfer', label: 'PKR Bank Transfer' },
            { key: 'easypaisa', label: 'Easypaisa' },
          ].map((item) => (
            <div key={item.key} className="p-2.5 rounded-xl bg-black/40 border border-white/5 flex items-center justify-between gap-2">
              <div className="flex items-center gap-2 min-w-0">
                <PaymentMethodLogo method={item.label} size={22} />
                <span className="text-[11px] font-bold text-slate-200 truncate">{item.label}</span>
              </div>
              <Switch
                checked={Boolean((gateways as any)[item.key])}
                onChange={(c) => setGateways({ ...gateways, [item.key]: c })}
              />
            </div>
          ))}

          <div className="p-2.5 rounded-xl bg-black/40 border border-white/5 flex items-center justify-between">
            <span className="text-xs font-bold text-slate-300">Min Payout ($)</span>
            <input
              type="number"
              min="5"
              step="1"
              value={gateways.minWithdrawalUsd}
              onChange={(e) =>
                setGateways({ ...gateways, minWithdrawalUsd: Math.max(5, parseInt(e.target.value) || 5) })
              }
              className="w-14 px-1.5 py-0.5 rounded bg-black/60 border border-amber-500/40 text-xs font-bold text-amber-400 text-center focus:outline-none"
            />
          </div>
        </div>
      </div>

      {/* Search & Fraud Filter Bar */}
      <div className="flex flex-col sm:flex-row items-stretch sm:items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-2">
          {/* Gateway Filter */}
          <select
            value={gatewayFilter}
            onChange={(e) => setGatewayFilter(e.target.value)}
            className="px-3 py-1.5 rounded-xl bg-[#11221D] border border-[#1C3830] text-xs font-bold text-slate-300 focus:outline-none"
          >
            <option value="All">All Payment Methods (10)</option>
            <option value="bKash">bKash</option>
            <option value="Nagad">Nagad</option>
            <option value="Binance">Binance (BEP20)</option>
            <option value="Rocket">Rocket</option>
            <option value="Epay">Epay</option>
            <option value="Google Pay">Google Pay</option>
            <option value="PhonePe">PhonePe</option>
            <option value="Paytm">Paytm</option>
            <option value="PKR Bank">PKR Bank Transfer</option>
            <option value="Easypaisa">Easypaisa</option>
          </select>

          {/* Risk Filter */}
          <select
            value={riskFilter}
            onChange={(e) => setRiskFilter(e.target.value as any)}
            className="px-3 py-1.5 rounded-xl bg-[#11221D] border border-[#1C3830] text-xs font-bold text-slate-300 focus:outline-none"
          >
            <option value="All">All Risk Levels</option>
            <option value="HighRisk">🔴 Fraud Alerts (High Risk)</option>
            <option value="LowRisk">🟢 Verified (Low Risk)</option>
          </select>
        </div>

        {/* Search */}
        <div className="relative min-w-[240px]">
          <Search className="w-3.5 h-3.5 text-slate-500 absolute left-3 top-1/2 -translate-y-1/2" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search by user, phone or UPI..."
            className="w-full pl-8 pr-3 py-1.5 rounded-xl bg-[#11221D] border border-[#1C3830] text-xs text-white placeholder-slate-500 focus:outline-none focus:border-emerald-500"
          />
        </div>
      </div>

      {/* Main Table */}
      <div className="rounded-2xl glass-panel overflow-hidden border border-[#1C3830]">
        <table className="w-full text-left text-xs">
          <thead className="bg-[#0A1814] text-slate-400 uppercase font-bold text-[10px] tracking-wider border-b border-[#1C3830]">
            <tr>
              <th className="py-3 px-4">Request & User</th>
              <th className="py-3 px-4">Payment Method</th>
              <th className="py-3 px-4">Recipient Phone / UPI (1-Click Copy)</th>
              <th className="py-3 px-4">Payout Amount</th>
              <th className="py-3 px-4">Fraud Engine</th>
              <th className="py-3 px-4">Status</th>
              <th className="py-3 px-4 text-right">Owner Action</th>
            </tr>
          </thead>
          <tbody className="divide-y divide-[#1C3830] text-slate-300">
            {filtered.map((w) => {
              const report = fraudReports[w.id];
              const localPayout = getLocalPayout(w.gateway, w.amount);
              const cleanNumber = report?.cleanNumber || extractTargetNumber(w.account_number, w.gateway);
              const isCopied = copiedTargetId === w.id;

              return (
                <tr
                  key={w.id}
                  className={`transition-colors hover:bg-white/[0.02] ${
                    report?.riskLevel === 'HIGH' ? 'bg-rose-950/10' : ''
                  }`}
                >
                  {/* Request & User */}
                  <td className="py-3 px-4">
                    <div className="flex items-center gap-2.5">
                      <img
                        src={w.user_avatar}
                        alt={w.user_name}
                        className="w-8 h-8 rounded-full object-cover border border-white/10"
                      />
                      <div>
                        <div className="flex items-center gap-1.5">
                          <span className="font-bold text-white text-xs">{w.user_name}</span>
                          <span className="text-[10px] text-slate-500 font-mono">({w.user_id})</span>
                        </div>
                        <p className="text-[10px] text-slate-400 font-mono" suppressHydrationWarning>
                          {w.id} • {mounted ? formatDate(w.created_at) : ''}
                        </p>
                      </div>
                    </div>
                  </td>

                  {/* Gateway */}
                  <td className="py-3 px-4">
                    <div className="flex items-center gap-2">
                      <PaymentMethodLogo method={w.gateway} size={28} />
                      <div>
                        <div className="font-bold text-slate-200">{w.gateway}</div>
                        <span className="text-[10px] text-cyan-400 font-mono">
                          {formatGems(w.gems)} gems
                        </span>
                      </div>
                    </div>
                  </td>

                  {/* Recipient Phone / UPI with 1-Click Copy */}
                  <td className="py-3 px-4">
                    <div className="flex items-center gap-2">
                      <div className="font-mono">
                        <span className="text-amber-400 font-bold text-xs block">{cleanNumber}</span>
                        {w.account_number && w.account_number.includes('[') && (
                          <span className="text-[10px] text-slate-400 block">
                            {w.account_number.substring(w.account_number.indexOf('['))}
                          </span>
                        )}
                      </div>
                      <button
                        type="button"
                        onClick={() => copyText(cleanNumber, w.id)}
                        title="Copy recipient phone/UPI to pay user"
                        className={`p-1.5 rounded-lg border text-[10px] font-bold flex items-center gap-1 transition-colors ${
                          isCopied
                            ? 'bg-emerald-500 text-slate-950 border-emerald-400'
                            : 'bg-white/10 hover:bg-white/20 text-slate-300 border-white/10'
                        }`}
                      >
                        {isCopied ? <Check className="w-3 h-3" /> : <Copy className="w-3 h-3" />}
                        <span>{isCopied ? 'Copied' : 'Copy'}</span>
                      </button>
                    </div>
                  </td>

                  {/* Amount (USD + Local Currency) */}
                  <td className="py-3 px-4">
                    <div className="font-black text-emerald-400 text-sm">{formatUSD(w.amount)}</div>
                    <div className="text-[11px] font-bold text-amber-300 font-mono">
                      {localPayout.text}
                    </div>
                  </td>

                  {/* Fraud Engine */}
                  <td className="py-3 px-4">
                    {report?.riskLevel === 'HIGH' ? (
                      <div>
                        <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-black bg-rose-500/20 text-rose-300 border border-rose-500/40">
                          <AlertTriangle className="w-3 h-3 text-rose-400" />
                          <span>HIGH RISK</span>
                        </span>
                        <div className="mt-1 space-y-0.5">
                          {report.flags.map((flag, idx) => (
                            <p key={idx} className="text-[10px] text-rose-400 leading-tight">
                              {flag}
                            </p>
                          ))}
                        </div>
                      </div>
                    ) : report?.riskLevel === 'MEDIUM' ? (
                      <div>
                        <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-bold bg-amber-500/20 text-amber-300 border border-amber-500/40">
                          <AlertCircle className="w-3 h-3 text-amber-400" />
                          <span>Medium</span>
                        </span>
                        <div className="mt-1 space-y-0.5">
                          {report.flags.map((flag, idx) => (
                            <p key={idx} className="text-[10px] text-amber-300 leading-tight">
                              {flag}
                            </p>
                          ))}
                        </div>
                      </div>
                    ) : (
                      <span className="inline-flex items-center gap-1 px-2 py-0.5 rounded-md text-[10px] font-bold bg-emerald-500/20 text-emerald-300 border border-emerald-500/30">
                        <ShieldCheck className="w-3 h-3 text-emerald-400" />
                        <span>Clean / Verified</span>
                      </span>
                    )}
                  </td>

                  {/* Status */}
                  <td className="py-3 px-4">
                    <Badge variant={w.status === 'Approved' ? 'emerald' : w.status === 'Rejected' ? 'rose' : 'amber'}>
                      {w.status}
                    </Badge>
                    {w.transaction_id ? (
                      <span className="block text-[10px] text-slate-400 font-mono mt-0.5">
                        Trx: {w.transaction_id}
                      </span>
                    ) : w.admin_note ? (
                      <span className="block text-[10px] text-rose-400 mt-0.5">{w.admin_note}</span>
                    ) : null}
                  </td>

                  {/* Action */}
                  <td className="py-3 px-4 text-right">
                    <div className="flex items-center justify-end gap-1.5 flex-wrap">
                      <button
                        type="button"
                        onClick={() => openAuditInspector(w)}
                        title="Inspect Verification, Device Fingerprint, IP Logs & Earning Ledger"
                        className="px-2.5 py-1 rounded-lg bg-cyan-500/15 hover:bg-cyan-500/25 border border-cyan-500/40 text-cyan-300 font-bold text-xs inline-flex items-center gap-1 transition-colors"
                      >
                        <FileSearch className="w-3.5 h-3.5" />
                        <span>Inspect Audit</span>
                      </button>
                      {w.status === 'Pending' ? (
                        <>
                          <button
                            onClick={() => {
                              setActiveTx(w);
                              setActionType('approve');
                              setProofNote('');
                            }}
                            className="px-2.5 py-1 rounded-lg bg-emerald-500/20 hover:bg-emerald-500/30 border border-emerald-500/40 text-emerald-300 font-bold text-xs"
                          >
                            Approve
                          </button>
                          <button
                            onClick={() => {
                              setActiveTx(w);
                              setActionType('reject');
                              setProofNote('');
                            }}
                            className="px-2.5 py-1 rounded-lg bg-rose-500/20 hover:bg-rose-500/30 border border-rose-500/40 text-rose-300 font-bold text-xs"
                          >
                            Reject
                          </button>
                        </>
                      ) : (
                        <span className="text-slate-500 text-xs px-1">Completed</span>
                      )}
                    </div>
                  </td>
                </tr>
              );
            })}
          </tbody>
        </table>
      </div>

      {/* Decision Modal */}
      {activeTx && (
        <Modal
          isOpen={true}
          onClose={() => setActiveTx(null)}
          title={`${actionType === 'approve' ? 'Approve & Record Payout' : 'Reject Withdrawal'}: ${activeTx.id}`}
        >
          <form onSubmit={handleDecisionSubmit} className="space-y-4">
            {/* User & Payout summary */}
            <div className="p-3.5 rounded-xl bg-white/5 border border-white/10 text-xs space-y-2">
              <div className="flex items-center justify-between">
                <div>
                  <span className="text-slate-400">User: </span>
                  <strong className="text-white text-sm">{activeTx.user_name}</strong>{' '}
                  <span className="text-[10px] text-slate-500 font-mono">({activeTx.user_id})</span>
                </div>
                <div className="text-right">
                  <span className="text-emerald-400 font-black text-sm block">{formatUSD(activeTx.amount)}</span>
                  <span className="text-amber-300 font-bold font-mono text-xs">
                    {getLocalPayout(activeTx.gateway, activeTx.amount).text}
                  </span>
                </div>
              </div>

              {/* Destination & 1-Click Copy */}
              <div className="pt-2 border-t border-white/5 flex items-center justify-between">
                <div>
                  <span className="text-slate-400 block text-[11px]">Pay to Recipient Number / UPI:</span>
                  <span className="text-amber-400 font-mono font-black text-sm">
                    {extractTargetNumber(activeTx.account_number, activeTx.gateway)}
                  </span>
                  {activeTx.account_number && activeTx.account_number.includes('[') && (
                    <span className="text-[11px] text-slate-300 block">
                      {activeTx.account_number.substring(activeTx.account_number.indexOf('['))}
                    </span>
                  )}
                </div>
                <button
                  type="button"
                  onClick={() =>
                    copyText(
                      extractTargetNumber(activeTx.account_number, activeTx.gateway),
                      activeTx.id
                    )
                  }
                  className="px-2.5 py-1 rounded-lg bg-emerald-500/20 hover:bg-emerald-500/30 text-emerald-300 text-xs font-bold flex items-center gap-1 border border-emerald-500/40"
                >
                  <Copy className="w-3.5 h-3.5" />
                  <span>{copiedTargetId === activeTx.id ? 'Copied!' : 'Copy Number'}</span>
                </button>
              </div>

              {/* Fraud Report Highlight */}
              {fraudReports[activeTx.id]?.riskLevel === 'HIGH' && (
                <div className="p-2.5 rounded-lg bg-rose-500/15 border border-rose-500/30 space-y-1">
                  <div className="flex items-center gap-1.5 text-rose-300 font-bold text-xs">
                    <ShieldAlert className="w-3.5 h-3.5 text-rose-400" />
                    <span>Fraud & Abuse Warnings</span>
                  </div>
                  {fraudReports[activeTx.id].flags.map((f, i) => (
                    <p key={i} className="text-[10px] text-rose-300">
                      • {f}
                    </p>
                  ))}
                </div>
              )}
            </div>

            {/* Input field */}
            <div>
              <div className="flex items-center justify-between mb-1">
                <label className="block text-xs font-bold text-slate-300">
                  {actionType === 'approve' ? 'Owner Payment Transaction ID (TrxID)' : 'Rejection Reason'}
                </label>
                {actionType === 'approve' && (
                  <button
                    type="button"
                    onClick={autoGenerateTrxId}
                    className="text-[11px] font-bold text-amber-400 hover:text-amber-300 flex items-center gap-1 transition-colors"
                  >
                    <Sparkles className="w-3 h-3" />
                    <span>Auto-Generate</span>
                  </button>
                )}
              </div>

              {/* Rejection Preset Reasons */}
              {actionType === 'reject' && (
                <div className="flex flex-wrap gap-1.5 mb-2">
                  {[
                    '🚨 Duplicate Number / Multi-Account Fraud',
                    '❌ Fake / Invalid Phone or UPI ID',
                    '⚠️ Under $5.00 Threshold / Coin Discrepancy',
                    '🚫 Suspicious Velocity / Abusive Behavior',
                  ].map((reason) => (
                    <button
                      key={reason}
                      type="button"
                      onClick={() => setProofNote(reason)}
                      className="px-2 py-1 rounded-md bg-white/5 hover:bg-white/10 text-[10px] font-semibold text-rose-300 border border-rose-500/20"
                    >
                      {reason}
                    </button>
                  ))}
                </div>
              )}

              <input
                type="text"
                required
                value={proofNote}
                onChange={(e) => setProofNote(e.target.value)}
                placeholder={
                  actionType === 'approve'
                    ? 'Enter payment TrxID (e.g. BK_892348 or UPI Ref#)'
                    : 'Select above preset or enter custom reason'
                }
                className="w-full px-3.5 py-2 rounded-xl bg-black/40 border border-[#1C3830] text-sm text-white focus:outline-none focus:border-emerald-500 font-mono"
              />
            </div>

            {/* Actions */}
            <div className="pt-2 flex justify-end gap-2">
              <button
                type="button"
                onClick={() => setActiveTx(null)}
                className="px-4 py-2 rounded-xl text-xs font-bold text-slate-400 hover:text-white"
              >
                Cancel
              </button>
              <button
                type="submit"
                className={`px-4 py-2 rounded-xl text-xs font-black transition-colors ${
                  actionType === 'approve'
                    ? 'bg-emerald-500 hover:bg-emerald-400 text-slate-950'
                    : 'bg-rose-500 hover:bg-rose-400 text-white'
                }`}
              >
                {actionType === 'approve' ? 'Confirm Payout Completed' : 'Reject Withdrawal'}
              </button>
            </div>
          </form>
        </Modal>
      )}

      {/* Manual Payout Audit & Security Inspector Modal */}
      {auditTargetTx && (() => {
        const uid = auditTargetTx.user_id;
        const verInfo = verificationByUser[uid];
        const isVerified = verifiedUsers.has(uid) || Boolean(verInfo);
        const devProfile = deviceProfilesByUser[uid];
        const userRegs = deviceRegistrations.filter((r) => r.userId === uid);
        const activeDeviceId = devProfile?.deviceId || userRegs[0]?.deviceId || '';
        const accountsOnDevice = activeDeviceId
          ? Array.from(
              new Set(
                deviceRegistrations
                  .filter((r) => r.deviceId === activeDeviceId)
                  .map((r) => r.userId)
              )
            )
          : [];
        const userIpLogs = ipLogsByUser[uid] || [];
        const userSecFlags = securityFlagsByUser[uid] || [];
        const auditReport = fraudReports[auditTargetTx.id];

        return (
          <Modal
            isOpen={true}
            onClose={() => setAuditTargetTx(null)}
            title={`Manual Payout Audit & Security Inspector • ${auditTargetTx.id}`}
            maxWidth="2xl"
          >
            <div className="max-h-[75vh] overflow-y-auto pr-1 space-y-4 text-xs">
              {/* Top User & Risk Summary */}
              <div className="p-3.5 rounded-xl bg-white/5 border border-white/10 flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                <div className="flex items-center gap-3">
                  <img
                    src={auditTargetTx.user_avatar}
                    alt={auditTargetTx.user_name}
                    className="w-10 h-10 rounded-full object-cover border border-white/15"
                  />
                  <div>
                    <div className="flex items-center gap-2 flex-wrap">
                      <span className="text-sm font-black text-white">{auditTargetTx.user_name}</span>
                      <span className="text-[11px] font-mono text-slate-400">({uid})</span>
                      <Badge
                        variant={
                          auditReport?.riskLevel === 'HIGH'
                            ? 'rose'
                            : auditReport?.riskLevel === 'MEDIUM'
                            ? 'amber'
                            : 'emerald'
                        }
                      >
                        {auditReport?.riskLevel || 'LOW'} RISK ({auditReport?.score ?? 0})
                      </Badge>
                    </div>
                    <p className="text-[11px] text-slate-400 mt-0.5">
                      {auditTargetTx.gateway} •{' '}
                      <span className="text-amber-300 font-mono">
                        {extractTargetNumber(auditTargetTx.account_number, auditTargetTx.gateway)}
                      </span>
                    </p>
                  </div>
                </div>
                <div className="text-left sm:text-right">
                  <div className="text-base font-black text-emerald-400">
                    {formatUSD(auditTargetTx.amount)}
                  </div>
                  <div className="text-[11px] font-mono text-amber-300">
                    {getLocalPayout(auditTargetTx.gateway, auditTargetTx.amount).text} •{' '}
                    {formatGems(auditTargetTx.gems)} 💎
                  </div>
                </div>
              </div>

              {/* Active Security & Fraud Flags */}
              {(userSecFlags.length > 0 || (auditReport?.flags?.length || 0) > 0) && (
                <div className="p-3 rounded-xl bg-rose-500/10 border border-rose-500/30 space-y-1">
                  <div className="flex items-center gap-1.5 text-rose-300 font-bold text-xs">
                    <ShieldAlert className="w-4 h-4 text-rose-400" />
                    <span>Security &amp; Fraud Signals</span>
                  </div>
                  {Array.from(new Set([...(auditReport?.flags || []), ...userSecFlags])).map(
                    (flag, idx) => (
                      <p key={idx} className="text-[11px] text-rose-300">
                        • {flag}
                      </p>
                    )
                  )}
                </div>
              )}

              {/* 1. Account Verification Status */}
              <div className="p-3.5 rounded-xl bg-black/30 border border-[#1C3830] space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-white flex items-center gap-1.5">
                    {isVerified ? (
                      <CheckCircle2 className="w-4 h-4 text-emerald-400" />
                    ) : (
                      <XCircle className="w-4 h-4 text-amber-400" />
                    )}
                    <span>1. Account Verification Status</span>
                  </h4>
                  <Badge variant={isVerified ? 'emerald' : 'rose'}>
                    {isVerified ? `${verInfo?.method || 'Verified'} Verified` : 'UNVERIFIED'}
                  </Badge>
                </div>
                {isVerified ? (
                  <div className="grid grid-cols-1 sm:grid-cols-3 gap-2 pt-1 text-[11px]">
                    <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                      <span className="text-slate-400 block">Method</span>
                      <span className="text-emerald-300 font-bold">{verInfo?.method || 'Verified'}</span>
                    </div>
                    <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                      <span className="text-slate-400 block">Verified Contact</span>
                      <span className="text-white font-mono break-all">{verInfo?.contact || 'On record'}</span>
                    </div>
                    <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                      <span className="text-slate-400 block">Verified At</span>
                      <span className="text-slate-200 font-mono">
                        {verInfo?.verifiedAt ? formatDate(verInfo.verifiedAt) : '—'}
                      </span>
                    </div>
                  </div>
                ) : (
                  <div className="p-2.5 rounded-lg bg-amber-500/10 border border-amber-500/30 text-amber-300 text-[11px] flex items-center gap-2">
                    <AlertTriangle className="w-4 h-4 text-amber-400 flex-shrink-0" />
                    <span>
                      UNVERIFIED ACCOUNT: No Google, Email, or Phone verification record found. Verify user identity before disbursing payout.
                    </span>
                  </div>
                )}
              </div>

              {/* 2. Device Fingerprint & Multi-Account History */}
              <div className="p-3.5 rounded-xl bg-black/30 border border-[#1C3830] space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-white flex items-center gap-1.5">
                    <Smartphone className="w-4 h-4 text-purple-400" />
                    <span>2. Device Fingerprint &amp; Multi-Account History</span>
                  </h4>
                  <Badge
                    variant={
                      accountsOnDevice.length > 1 || devProfile?.isEmulator || devProfile?.isRooted
                        ? 'rose'
                        : 'emerald'
                    }
                  >
                    {accountsOnDevice.length > 0
                      ? `${accountsOnDevice.length} Account${accountsOnDevice.length > 1 ? 's' : ''} on Device`
                      : 'No Device Record'}
                  </Badge>
                </div>

                {devProfile || activeDeviceId ? (
                  <div className="space-y-2 pt-1">
                    <div className="grid grid-cols-2 sm:grid-cols-3 gap-2 text-[11px]">
                      <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                        <span className="text-slate-400 block">Device ID</span>
                        <span className="text-white font-mono break-all">{activeDeviceId || '—'}</span>
                      </div>
                      <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                        <span className="text-slate-400 block">Android ID</span>
                        <span className="text-white font-mono break-all">{devProfile?.androidId || '—'}</span>
                      </div>
                      <div className="p-2 rounded-lg bg-white/5 border border-white/5">
                        <span className="text-slate-400 block">Model / OS</span>
                        <span className="text-slate-200">
                          {devProfile?.model || 'Unknown'} {devProfile?.osVersion ? `(${devProfile.osVersion})` : ''}
                        </span>
                      </div>
                    </div>

                    <div className="flex flex-wrap items-center gap-2 pt-1">
                      <span
                        className={`px-2 py-0.5 rounded-md text-[10px] font-bold border ${
                          devProfile?.isEmulator
                            ? 'bg-rose-500/20 text-rose-300 border-rose-500/40'
                            : 'bg-emerald-500/15 text-emerald-300 border-emerald-500/30'
                        }`}
                      >
                        Emulator: {devProfile?.isEmulator ? 'YES (FLAGGED)' : 'No'}
                      </span>
                      <span
                        className={`px-2 py-0.5 rounded-md text-[10px] font-bold border ${
                          devProfile?.isRooted
                            ? 'bg-rose-500/20 text-rose-300 border-rose-500/40'
                            : 'bg-emerald-500/15 text-emerald-300 border-emerald-500/30'
                        }`}
                      >
                        Rooted: {devProfile?.isRooted ? 'YES (FLAGGED)' : 'No'}
                      </span>
                      {devProfile?.method && (
                        <span className="px-2 py-0.5 rounded-md text-[10px] font-bold bg-white/5 text-slate-300 border border-white/10">
                          Auth: {devProfile.method}
                        </span>
                      )}
                    </div>

                    {accountsOnDevice.length > 1 && (
                      <div className="p-2 rounded-lg bg-rose-500/10 border border-rose-500/30 text-[11px] text-rose-300">
                        Multi-Account Device Farm: {accountsOnDevice.length} accounts linked to this device ({accountsOnDevice.join(', ')}).
                      </div>
                    )}
                  </div>
                ) : (
                  <p className="text-[11px] text-slate-400">
                    No device registration fingerprint found for this user.
                  </p>
                )}
              </div>

              {/* 3. IP & VPN / Proxy / Tor Activity Logs */}
              <div className="p-3.5 rounded-xl bg-black/30 border border-[#1C3830] space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-white flex items-center gap-1.5">
                    <Globe className="w-4 h-4 text-cyan-400" />
                    <span>3. IP &amp; VPN / Proxy / Tor Activity Logs</span>
                  </h4>
                  <span className="text-[10px] text-slate-400 font-mono">
                    {userIpLogs.length} log{userIpLogs.length === 1 ? '' : 's'}
                  </span>
                </div>

                {userIpLogs.length > 0 ? (
                  <div className="overflow-x-auto rounded-lg border border-white/10">
                    <table className="w-full text-left text-[11px]">
                      <thead className="bg-white/5 text-slate-400 uppercase text-[10px]">
                        <tr>
                          <th className="py-1.5 px-2.5">IP Address</th>
                          <th className="py-1.5 px-2.5">Country / ISP</th>
                          <th className="py-1.5 px-2.5">Status</th>
                          <th className="py-1.5 px-2.5 text-right">Time</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-white/5">
                        {userIpLogs.slice(0, 15).map((log, i) => {
                          const isFlagged = Boolean(log.blocked || log.isVpn || log.isProxy || log.isTor);
                          return (
                            <tr key={i} className={isFlagged ? 'bg-rose-950/20' : ''}>
                              <td className="py-1.5 px-2.5 font-mono text-white">{log.ip || '—'}</td>
                              <td className="py-1.5 px-2.5 text-slate-300">
                                <span className="font-bold">{log.country || '—'}</span>
                                {log.isp && log.isp !== '—' ? ` • ${log.isp}` : ''}
                              </td>
                              <td className="py-1.5 px-2.5">
                                {isFlagged ? (
                                  <span className="px-1.5 py-0.5 rounded bg-rose-500/20 text-rose-300 border border-rose-500/30 text-[10px] font-bold">
                                    {log.blocked ? 'BLOCKED' : 'FLAGGED'}{' '}
                                    {[
                                      log.isVpn ? 'VPN' : null,
                                      log.isProxy ? 'Proxy' : null,
                                      log.isTor ? 'Tor' : null,
                                    ]
                                      .filter(Boolean)
                                      .join('/')}
                                  </span>
                                ) : (
                                  <span className="px-1.5 py-0.5 rounded bg-emerald-500/15 text-emerald-300 border border-emerald-500/30 text-[10px] font-bold">
                                    Clean
                                  </span>
                                )}
                              </td>
                              <td className="py-1.5 px-2.5 text-right text-slate-400 font-mono">
                                {log.created_at ? formatDate(log.created_at) : '—'}
                              </td>
                            </tr>
                          );
                        })}
                      </tbody>
                    </table>
                  </div>
                ) : (
                  <p className="text-[11px] text-slate-400">
                    No IP or VPN/Proxy/Tor activity logs recorded for this user.
                  </p>
                )}
              </div>

              {/* 4. Coin & Diamond Earning Sources Ledger */}
              <div className="p-3.5 rounded-xl bg-black/30 border border-[#1C3830] space-y-2">
                <div className="flex items-center justify-between">
                  <h4 className="font-bold text-white flex items-center gap-1.5">
                    <Coins className="w-4 h-4 text-amber-400" />
                    <span>4. Coin &amp; Diamond Earning Sources Ledger (Last 25)</span>
                  </h4>
                  {isAuditLoading && (
                    <span className="inline-flex items-center gap-1 text-[10px] text-cyan-300">
                      <RefreshCw className="w-3 h-3 animate-spin" />
                      <span>Querying live ledger...</span>
                    </span>
                  )}
                </div>

                {isAuditLoading ? (
                  <div className="py-6 text-center text-slate-400 text-[11px]">
                    Loading live coin_transactions for {uid}...
                  </div>
                ) : auditCoinTxs.length > 0 ? (
                  <div className="overflow-x-auto rounded-lg border border-white/10">
                    <table className="w-full text-left text-[11px]">
                      <thead className="bg-white/5 text-slate-400 uppercase text-[10px]">
                        <tr>
                          <th className="py-1.5 px-2.5">Source Type</th>
                          <th className="py-1.5 px-2.5">Amount</th>
                          <th className="py-1.5 px-2.5">Description</th>
                          <th className="py-1.5 px-2.5 text-right">Created At</th>
                        </tr>
                      </thead>
                      <tbody className="divide-y divide-white/5">
                        {auditCoinTxs.map((tx, idx) => (
                          <tr key={tx.id || idx} className="hover:bg-white/[0.02]">
                            <td className="py-1.5 px-2.5">
                              <span className="px-1.5 py-0.5 rounded bg-white/5 border border-white/10 font-mono text-[10px] text-slate-200">
                                {tx.type}
                              </span>
                            </td>
                            <td
                              className={`py-1.5 px-2.5 font-mono font-bold ${
                                tx.amount >= 0 ? 'text-emerald-400' : 'text-rose-400'
                              }`}
                            >
                              {tx.amount >= 0 ? `+${tx.amount.toLocaleString()}` : tx.amount.toLocaleString()}
                            </td>
                            <td className="py-1.5 px-2.5 text-slate-300">
                              {tx.description || '—'}
                            </td>
                            <td className="py-1.5 px-2.5 text-right text-slate-400 font-mono whitespace-nowrap">
                              {tx.created_at ? formatDate(tx.created_at) : '—'}
                            </td>
                          </tr>
                        ))}
                      </tbody>
                    </table>
                  </div>
                ) : (
                  <p className="text-[11px] text-slate-400">
                    No rows returned in coin_transactions for {uid}.
                  </p>
                )}
              </div>

              {/* Footer Actions */}
              <div className="pt-2 flex items-center justify-end gap-2 border-t border-white/10">
                {auditTargetTx.status === 'Pending' && (
                  <>
                    <button
                      type="button"
                      onClick={() => {
                        const tx = auditTargetTx;
                        setAuditTargetTx(null);
                        setActiveTx(tx);
                        setActionType('reject');
                        setProofNote('');
                      }}
                      className="px-3.5 py-2 rounded-xl bg-rose-500/20 hover:bg-rose-500/30 border border-rose-500/40 text-rose-300 font-bold text-xs"
                    >
                      Reject Withdrawal
                    </button>
                    <button
                      type="button"
                      onClick={() => {
                        const tx = auditTargetTx;
                        setAuditTargetTx(null);
                        setActiveTx(tx);
                        setActionType('approve');
                        setProofNote('');
                      }}
                      className="px-3.5 py-2 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-black text-xs"
                    >
                      Proceed to Approve
                    </button>
                  </>
                )}
                <button
                  type="button"
                  onClick={() => setAuditTargetTx(null)}
                  className="px-4 py-2 rounded-xl bg-white/10 hover:bg-white/15 text-white font-bold text-xs"
                >
                  Close
                </button>
              </div>
            </div>
          </Modal>
        );
      })()}
    </div>
  );
}
