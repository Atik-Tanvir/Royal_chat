import { NextRequest, NextResponse } from 'next/server';
import { supabase } from '../../../../shared/lib/supabase';
import {
  loadSecurityConfig,
  extractClientIp,
  inspectClientIp,
  checkAndRecordRewardRateLimit,
  logSecurityEvent,
} from '../../../../shared/lib/security';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Cache-Control': 'no-store',
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

async function creditProfileBalance({
  userId,
  field,
  delta,
}: {
  userId: string;
  field: 'coin_balance' | 'gem_balance';
  delta: number;
}): Promise<{ ok: true; newBalance: number } | { ok: false; status: number; error: string }> {
  for (let attempt = 0; attempt < 2; attempt++) {
    const { data: profile, error: fetchError } = await supabase
      .from('profiles')
      .select('id, coin_balance, gem_balance, is_banned')
      .eq('id', userId)
      .maybeSingle();

    if (fetchError) {
      return { ok: false, status: 500, error: fetchError.message };
    }
    if (!profile) {
      return { ok: false, status: 404, error: 'User profile not found' };
    }
    if (profile.is_banned) {
      return { ok: false, status: 403, error: 'Account is banned' };
    }

    const currentBalance = Number(profile[field] ?? 0);
    const nextBalance = Math.max(0, currentBalance + delta);

    const { data: updated, error: updateError } = await supabase
      .from('profiles')
      .update({ [field]: nextBalance })
      .eq('id', userId)
      .eq(field, currentBalance)
      .select('id, coin_balance, gem_balance')
      .maybeSingle();

    if (!updateError && updated) {
      return { ok: true, newBalance: Number(updated[field] ?? nextBalance) };
    }
  }

  return { ok: false, status: 409, error: 'Concurrent balance update conflict, please retry' };
}

export async function POST(req: NextRequest) {
  try {
    const body = (await req.json().catch(() => ({}))) as {
      actionType?: string;
      userId?: string;
      amount?: number;
      currency?: string;
      description?: string;
      deviceId?: string;
      androidId?: string;
      deviceModel?: string;
      osVersion?: string;
      isEmulator?: boolean;
      isRooted?: boolean;
      platform?: string;
    };

    const actionType = String(body.actionType || 'task_reward').trim();
    const userId = body.userId ? String(body.userId).trim() : '';
    const currency = String(body.currency || 'coin').trim().toLowerCase();
    const rawAmount = Number(body.amount);
    const description = body.description ? String(body.description).trim() : '';
    const deviceId = body.deviceId ? String(body.deviceId).trim() : '';
    const androidId = body.androidId ? String(body.androidId).trim() : '';
    const deviceModel = body.deviceModel ? String(body.deviceModel).trim() : '';
    const osVersion = body.osVersion ? String(body.osVersion).trim() : '';
    const isEmulator = Boolean(body.isEmulator);
    const isRooted = Boolean(body.isRooted);
    const platform = String(body.platform || '').trim().toLowerCase();

    if (!userId) {
      return NextResponse.json(
        { ok: false, error: 'userId is required' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    if (currency !== 'coin' && currency !== 'gem') {
      return NextResponse.json(
        { ok: false, error: 'currency must be "coin" or "gem"' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const maxAllowed =
      currency === 'coin'
        ? 10000
        : actionType === 'referral_bonus'
          ? 10000
          : 1000;
    const roundedAmount = Math.round(rawAmount);
    if (!Number.isFinite(rawAmount) || roundedAmount <= 0 || roundedAmount > maxAllowed) {
      return NextResponse.json(
        { ok: false, error: `Invalid ${currency} amount (must be 1..${maxAllowed})` },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const config = await loadSecurityConfig();
    const ip = extractClientIp(req);

    // 1. Rooted / Emulator check
    if ((isEmulator || isRooted) && config.blockRootedEmulator && platform !== 'web') {
      const code = isRooted ? 'ROOTED_DEVICE' : 'EMULATOR_DETECTED';
      const reason = 'Rooted devices and emulators are blocked from claiming rewards.';
      await logSecurityEvent({
        type: 'security_flag',
        title: 'Reward Claim Blocked (Rooted/Emulator)',
        payload: {
          code,
          actionType,
          userId,
          deviceId: deviceId || null,
          androidId: androidId || null,
          deviceModel: deviceModel || null,
          osVersion: osVersion || null,
          isEmulator,
          isRooted,
          ip,
          platform: platform || null,
          reason,
        },
      });
      return NextResponse.json(
        { ok: false, allowed: false, code, reason },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // 2. VPN / Proxy / Tor / Datacenter check
    const ipInfo = await inspectClientIp(ip);
    if (config.blockVpnProxy && ipInfo.isBlocked) {
      const reason = ipInfo.reason || 'VPN/Proxy/Datacenter IP blocked from claiming rewards.';
      await logSecurityEvent({
        type: 'security_flag',
        title: 'Reward Claim Blocked (VPN/Proxy)',
        payload: {
          code: 'VPN_PROXY_BLOCKED',
          actionType,
          userId,
          ip: ipInfo.ip,
          country: ipInfo.country,
          isp: ipInfo.isp,
          deviceId: deviceId || null,
          platform: platform || null,
          reason,
        },
      });
      return NextResponse.json(
        { ok: false, allowed: false, code: 'VPN_PROXY_BLOCKED', reason },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // 3. Verify profile exists and is not banned before consuming rate limit
    const { data: existingProfile, error: profileErr } = await supabase
      .from('profiles')
      .select('id, is_banned')
      .eq('id', userId)
      .maybeSingle();

    if (profileErr) {
      return NextResponse.json(
        { ok: false, error: profileErr.message },
        { status: 500, headers: CORS_HEADERS }
      );
    }
    if (!existingProfile) {
      return NextResponse.json(
        { ok: false, error: 'User profile not found' },
        { status: 404, headers: CORS_HEADERS }
      );
    }
    if (existingProfile.is_banned) {
      return NextResponse.json(
        { ok: false, allowed: false, code: 'USER_BANNED', reason: 'Account is banned' },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // 4. Sliding-window rate limit check (logs reward_rate_log when allowed)
    const rateResult = await checkAndRecordRewardRateLimit({
      actionType,
      userId,
      deviceId,
      ip: ipInfo.ip,
      config,
    });

    if (!rateResult.allowed) {
      await logSecurityEvent({
        type: 'security_flag',
        title: 'Reward Rate Limit Exceeded',
        payload: {
          code: 'RATE_LIMITED',
          actionType,
          userId,
          deviceId: deviceId || null,
          ip: ipInfo.ip,
          reason: rateResult.reason,
          retryAfterSeconds: rateResult.retryAfterSeconds,
        },
      });
      return NextResponse.json(
        {
          ok: false,
          allowed: false,
          code: 'RATE_LIMITED',
          reason: rateResult.reason || 'Rate limit exceeded',
          retryAfterSeconds: rateResult.retryAfterSeconds ?? 15,
        },
        {
          status: 429,
          headers: {
            ...CORS_HEADERS,
            'Retry-After': String(rateResult.retryAfterSeconds ?? 15),
          },
        }
      );
    }

    // 5. Atomically update balance in Supabase
    const balanceField = currency === 'gem' ? 'gem_balance' : 'coin_balance';
    const creditResult = await creditProfileBalance({
      userId,
      field: balanceField,
      delta: roundedAmount,
    });

    if (!creditResult.ok) {
      return NextResponse.json(
        { ok: false, error: creditResult.error },
        { status: creditResult.status, headers: CORS_HEADERS }
      );
    }

    // 6. Record coin_transactions for coins
    if (currency === 'coin') {
      try {
        await supabase.from('coin_transactions').insert({
          user_id: userId,
          type: actionType,
          amount: roundedAmount,
          balance_after: creditResult.newBalance,
          description: description || `Server-verified ${actionType}`,
        });
      } catch (txErr) {
        console.warn('[api/rewards/claim] Failed to record coin_transactions:', txErr);
      }
    }

    return NextResponse.json(
      {
        ok: true,
        credited: roundedAmount,
        currency,
        newBalance: creditResult.newBalance,
        serverVerified: true,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Reward claim failed';
    console.error('[api/rewards/claim POST]', err);
    return NextResponse.json({ ok: false, error: message }, { status: 500, headers: CORS_HEADERS });
  }
}
