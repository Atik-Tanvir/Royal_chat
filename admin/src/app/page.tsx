'use client';

import React, { useState, useEffect } from 'react';
import Link from 'next/link';
import { StatCard } from '../shared/components/ui/StatCard';
import { Badge } from '../shared/components/ui/Badge';
import { formatCoins, formatUSD, formatGems } from '../shared/lib/utils';
import { supabase, WithdrawalRecord, ProfileRecord } from '../shared/lib/supabase';
import { analyzeWithdrawalsFraud, DeviceRegRecord } from '../shared/lib/fraudDetector';
import {
  Mic,
  Tv,
  ArrowRight,
  Sparkles,
  ShieldAlert,
} from 'lucide-react';

interface LiveRoomSummary {
  id: string;
  title: string;
  host: string;
  category: string;
  flag: string;
  online: number;
  mics: string;
}

export default function DashboardPage() {
  const [stats, setStats] = useState({
    activeRooms: 0,
    totalUsers: 0,
    totalCoinsInCirculation: 0,
    adminCoinRevenue: 0,
    gemReserves: 0,
    pendingWithdrawals: 0,
    highRiskFraudCount: 0,
    activeAdNetworks: 0,
  });
  const [liveRooms, setLiveRooms] = useState<LiveRoomSummary[]>([]);
  const [adProviders, setAdProviders] = useState<{ name: string; format: string; enabled: boolean }[]>([]);

  useEffect(() => {
    async function fetchLiveStats() {
      try {
        const [
          { data: profilesData },
          { data: roomsData, count: roomsCount },
          { data: withdrawalsData },
          { data: coinTx },
          { data: sysLogs },
          { data: adsData },
        ] = await Promise.all([
          supabase.from('profiles').select('*'),
          supabase.from('rooms').select('*', { count: 'exact' }).eq('status', 'live').order('online_count', { ascending: false }).limit(4),
          supabase.from('withdrawals').select('*'),
          supabase.from('coin_transactions').select('type, amount').in('type', ['call_charge', 'chat_charge', 'gift_fee', 'game_fee']),
          supabase.from('system_messages').select('type, title, content').in('type', ['admin_revenue', 'device_registration']),
          supabase.from('ads_config').select('*'),
        ]);

        const profiles = (profilesData || []) as ProfileRecord[];
        const profilesById: Record<string, ProfileRecord> = {};
        let totalCoins = 0;
        let totalGems = 0;
        profiles.forEach((p) => {
          if (p.id) profilesById[p.id] = p;
          totalCoins += Number(p.coin_balance) || 0;
          totalGems += Number(p.gem_balance) || 0;
        });

        let collectedCoins = 0;
        if (coinTx && coinTx.length > 0) {
          collectedCoins = coinTx.reduce((sum: number, r: any) => sum + (Number(r.amount) || 0), 0);
        }

        const deviceRegistrations: DeviceRegRecord[] = [];
        let adminRevFromLogs = 0;
        (sysLogs || []).forEach((row: any) => {
          try {
            const parsed = JSON.parse(row.content || '{}');
            if (row.type === 'admin_revenue') {
              adminRevFromLogs += Number(parsed.coins_earned) || 0;
            } else if (row.type === 'device_registration') {
              const deviceId = parsed.device_id || row.title;
              const userId = parsed.user_id || parsed.userId;
              if (deviceId && userId) {
                deviceRegistrations.push({
                  deviceId: String(deviceId),
                  userId: String(userId),
                  method: parsed.method,
                  hint: parsed.hint,
                });
              }
            }
          } catch {
            // ignore
          }
        });
        if (collectedCoins === 0 && adminRevFromLogs > 0) {
          collectedCoins = adminRevFromLogs;
        }

        const withdrawals = (withdrawalsData || []) as WithdrawalRecord[];
        const pendingWd = withdrawals.filter((w) => w.status === 'Pending').length;
        const fraudReports = analyzeWithdrawalsFraud({
          withdrawals,
          profilesById,
          deviceRegistrations,
        });
        const highRiskCount = Object.values(fraudReports).filter((r) => r.riskLevel === 'HIGH').length;

        if (roomsData) {
          setLiveRooms(
            roomsData.map((r: any) => ({
              id: String(r.id),
              title: r.title || 'Live Audio Room',
              host: r.host_name || 'Host',
              category: r.category || 'Party',
              flag: r.country_flag || '🇧🇩',
              online: Number(r.online_count) || 1,
              mics: `${r.max_seats || 8} seats`,
            }))
          );
        }

        const providers = (adsData || []).map((a: any) => ({
          name: a.network || a.provider || a.name || 'Ad Provider',
          format: a.title || a.ad_type || a.placement || 'Banner / Rewarded',
          enabled: a.is_enabled !== false,
        }));
        setAdProviders(providers);

        setStats({
          activeRooms: roomsCount ?? (roomsData?.length || 0),
          totalUsers: profiles.length,
          totalCoinsInCirculation: totalCoins,
          adminCoinRevenue: collectedCoins,
          gemReserves: totalGems,
          pendingWithdrawals: pendingWd,
          highRiskFraudCount: highRiskCount,
          activeAdNetworks: providers.filter((p) => p.enabled).length,
        });
      } catch (err) {
        console.error(err);
      }
    }

    fetchLiveStats();
  }, []);

  return (
    <div className="space-y-6">
      {/* Top Banner (No Subtitle) */}
      <div className="relative overflow-hidden rounded-2xl p-6 bg-gradient-to-r from-[#0C4638] via-[#105E4C] to-[#0A2E24] border border-[#1C3830]">
        <div className="relative z-10">
          <div className="inline-flex items-center gap-1.5 px-2.5 py-0.5 rounded-full bg-emerald-500/20 border border-emerald-400/30 text-emerald-300 text-[11px] font-bold mb-3">
            <Sparkles className="w-3 h-3 text-amber-300" />
            <span>Master Console</span>
          </div>
          <h2 className="text-xl sm:text-2xl font-black text-white">
            Overview
          </h2>

          <div className="mt-4 flex flex-wrap gap-2.5">
            <Link
              href="/ads"
              className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl bg-gradient-to-r from-amber-500 to-amber-600 hover:from-amber-400 hover:to-amber-500 text-slate-950 font-black text-xs transition-all"
            >
              <Tv className="w-3.5 h-3.5" />
              <span>Ads Control</span>
            </Link>
            <Link
              href="/rooms"
              className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl bg-emerald-500/20 hover:bg-emerald-500/30 border border-emerald-500/40 text-emerald-300 font-bold text-xs transition-all"
            >
              <Mic className="w-3.5 h-3.5" />
              <span>Rooms</span>
            </Link>
            <Link
              href="/withdrawals"
              className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl bg-slate-800 hover:bg-slate-700 border border-slate-700 text-slate-200 font-bold text-xs transition-all"
            >
              <span>Payouts ({stats.pendingWithdrawals})</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
            {stats.highRiskFraudCount > 0 && (
              <Link
                href="/withdrawals"
                className="inline-flex items-center gap-1.5 px-3.5 py-1.5 rounded-xl bg-rose-500/20 hover:bg-rose-500/30 border border-rose-500/40 text-rose-300 font-black text-xs transition-all"
              >
                <ShieldAlert className="w-3.5 h-3.5" />
                <span>{stats.highRiskFraudCount} Fraud Alerts</span>
              </Link>
            )}
          </div>
        </div>

        <div className="absolute right-0 bottom-0 translate-x-12 translate-y-12 w-64 h-64 rounded-full bg-emerald-500/10 blur-3xl pointer-events-none" />
      </div>

      {/* KPI Stats Grid */}
      <div className="grid grid-cols-2 sm:grid-cols-3 lg:grid-cols-6 gap-3">
        <StatCard
          title="Active Rooms"
          value={stats.activeRooms}
          change="Live DB"
          iconName="Mic"
          color="emerald"
        />
        <StatCard
          title="Total Users"
          value={stats.totalUsers.toLocaleString()}
          change="Supabase"
          iconName="Users"
          color="cyan"
        />
        <StatCard
          title="Admin Revenue"
          value={formatCoins(stats.adminCoinRevenue)}
          change="Calls/Chat/Games"
          iconName="Coins"
          color="gold"
        />
        <StatCard
          title="User Coins"
          value={formatCoins(stats.totalCoinsInCirculation)}
          change="Live Sum"
          iconName="Coins"
          color="emerald"
        />
        <StatCard
          title="Gem Reserves"
          value={formatGems(stats.gemReserves)}
          iconName="Gem"
          color="purple"
        />
        <StatCard
          title="Pending / Fraud"
          value={`${stats.pendingWithdrawals} / ${stats.highRiskFraudCount}`}
          isPositive={stats.highRiskFraudCount === 0}
          iconName="DollarSign"
          color={stats.highRiskFraudCount > 0 ? 'gold' : 'emerald'}
        />
      </div>

      {/* Two Column Grid */}
      <div className="grid grid-cols-1 lg:grid-cols-3 gap-6">
        {/* Active Audio Rooms Live Preview */}
        <div className="lg:col-span-2 rounded-2xl glass-panel p-5 border border-[#1C3830]">
          <div className="flex items-center justify-between mb-4">
            <h3 className="text-sm font-bold text-white flex items-center gap-2">
              <Mic className="w-4 h-4 text-emerald-400" />
              <span>Live Rooms (Real-time Supabase)</span>
            </h3>
            <Link
              href="/rooms"
              className="text-xs font-bold text-emerald-400 hover:text-emerald-300 flex items-center gap-1"
            >
              <span>View All</span>
              <ArrowRight className="w-3.5 h-3.5" />
            </Link>
          </div>

          <div className="space-y-2.5">
            {liveRooms.length === 0 ? (
              <div className="p-6 text-center rounded-xl bg-white/5 border border-white/5 text-xs text-slate-400">
                No active live rooms right now. Create one in Rooms Moderation or start from Flutter app.
              </div>
            ) : (
              liveRooms.map((room) => (
                <div
                  key={room.id}
                  className="flex items-center justify-between p-3 rounded-xl bg-white/5 border border-white/5 hover:border-emerald-500/30 transition-all"
                >
                  <div className="flex items-center gap-3">
                    <div className="w-9 h-9 rounded-lg bg-emerald-600/30 flex items-center justify-center text-sm">
                      🎙️
                    </div>
                    <div>
                      <h4 className="text-xs font-bold text-white flex items-center gap-1">
                        <span>{room.title}</span>
                        <span className="text-xs">{room.flag}</span>
                      </h4>
                      <p className="text-[11px] text-slate-400">
                        {room.host} · <span className="text-amber-400">{room.category}</span>
                      </p>
                    </div>
                  </div>

                  <div className="flex items-center gap-3">
                    <div className="text-right">
                      <span className="text-xs font-bold text-emerald-400">{room.online} online</span>
                      <span className="text-[10px] text-slate-500 block">{room.mics}</span>
                    </div>
                    <Link
                      href="/rooms"
                      className="p-1 rounded-lg bg-white/10 hover:bg-emerald-500/20 text-slate-300 hover:text-emerald-300 transition-colors"
                    >
                      <ArrowRight className="w-3.5 h-3.5" />
                    </Link>
                  </div>
                </div>
              ))
            )}
          </div>
        </div>

        {/* Ad Placements Status */}
        <div className="rounded-2xl glass-panel p-5 border border-[#1C3830] flex flex-col justify-between">
          <div>
            <div className="flex items-center justify-between mb-4">
              <h3 className="text-sm font-bold text-white flex items-center gap-2">
                <Tv className="w-4 h-4 text-amber-400" />
                <span>Ad Networks</span>
              </h3>
              <Badge variant="emerald">{stats.activeAdNetworks} Active</Badge>
            </div>

            <div className="space-y-2.5">
              {adProviders.length === 0 ? (
                <div className="p-3 rounded-xl bg-white/5 border border-white/5 text-xs text-slate-400">
                  Loading live ad networks from Supabase `ads_config`...
                </div>
              ) : (
                adProviders.map((prov, idx) => (
                  <div
                    key={`${prov.name}-${idx}`}
                    className="p-3 rounded-xl bg-white/5 border border-white/5 flex items-center justify-between"
                  >
                    <div>
                      <p className="text-xs font-bold text-white">{prov.name}</p>
                      <p className="text-[10px] text-slate-400">{prov.format}</p>
                    </div>
                    <span
                      className={`w-2 h-2 rounded-full ${prov.enabled ? 'bg-emerald-400' : 'bg-slate-600'}`}
                    />
                  </div>
                ))
              )}
            </div>

            <div className="mt-5 pt-4 border-t border-[#1C3830]">
              <div className="flex items-center justify-between text-xs text-slate-300 mb-1">
                <span>Configured Providers</span>
                <span className="font-bold text-emerald-400">
                  {adProviders.length > 0 ? `${stats.activeAdNetworks}/${adProviders.length} Enabled` : 'Synced'}
                </span>
              </div>
              <div className="w-full h-1.5 rounded-full bg-white/10 overflow-hidden">
                <div
                  className="h-full bg-gradient-to-r from-emerald-500 to-teal-400"
                  style={{
                    width: `${adProviders.length > 0 ? Math.round((stats.activeAdNetworks / adProviders.length) * 100) : 100}%`,
                  }}
                />
              </div>
            </div>
          </div>

          <Link
            href="/ads"
            className="mt-5 w-full py-2 rounded-xl bg-white/10 hover:bg-white/15 text-center text-xs font-bold text-white transition-colors block"
          >
            Manage Ads →
          </Link>
        </div>
      </div>
    </div>
  );
}
