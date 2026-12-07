import crypto from 'crypto';
import { NextRequest, NextResponse } from 'next/server';
import { supabase } from '../../../../shared/lib/supabase';
import {
  loadSecurityConfig,
  extractClientIp,
  logSecurityEvent,
} from '../../../../shared/lib/security';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Cache-Control': 'no-store',
};

function safeEqualHexOrStr(a: string, b: string): boolean {
  if (!a || !b) return false;
  const bufA = Buffer.from(a, 'utf8');
  const bufB = Buffer.from(b, 'utf8');
  if (bufA.length !== bufB.length) return false;
  return crypto.timingSafeEqual(bufA, bufB);
}

async function parseParams(req: NextRequest): Promise<Record<string, string>> {
  const params: Record<string, string> = {};
  req.nextUrl.searchParams.forEach((value, key) => {
    params[key] = value;
  });

  if (req.method === 'POST') {
    const contentType = (req.headers.get('content-type') || '').toLowerCase();
    try {
      if (contentType.includes('application/json')) {
        const body = (await req.json()) as Record<string, unknown>;
        for (const [k, v] of Object.entries(body || {})) {
          if (v !== undefined && v !== null) params[k] = String(v);
        }
      } else if (contentType.includes('application/x-www-form-urlencoded')) {
        const text = await req.text();
        const form = new URLSearchParams(text);
        form.forEach((value, key) => {
          params[key] = value;
        });
      } else {
        const rawText = await req.text();
        if (rawText) {
          try {
            const parsed = JSON.parse(rawText) as Record<string, unknown>;
            for (const [k, v] of Object.entries(parsed || {})) {
              if (v !== undefined && v !== null) params[k] = String(v);
            }
          } catch {
            const form = new URLSearchParams(rawText);
            form.forEach((value, key) => {
              params[key] = value;
            });
          }
        }
      }
    } catch {
      // fall back to searchParams
    }
  }

  return params;
}

async function adjustUserCoins({
  userId,
  delta,
  allowNegativeClamp = false,
}: {
  userId: string;
  delta: number;
  allowNegativeClamp?: boolean;
}): Promise<{ ok: true; newBalance: number } | { ok: false; status: number; error: string }> {
  for (let attempt = 0; attempt < 2; attempt++) {
    const { data: profile, error: fetchErr } = await supabase
      .from('profiles')
      .select('id, coin_balance')
      .eq('id', userId)
      .maybeSingle();

    if (fetchErr) {
      return { ok: false, status: 500, error: fetchErr.message };
    }
    if (!profile) {
      return { ok: false, status: 404, error: 'User profile not found' };
    }

    const currentBalance = Number(profile.coin_balance ?? 0);
    const rawNext = currentBalance + delta;
    const nextBalance = allowNegativeClamp ? Math.max(0, rawNext) : rawNext;

    const { data: updated, error: updateErr } = await supabase
      .from('profiles')
      .update({ coin_balance: nextBalance })
      .eq('id', userId)
      .eq('coin_balance', currentBalance)
      .select('id, coin_balance')
      .maybeSingle();

    if (!updateErr && updated) {
      return { ok: true, newBalance: Number(updated.coin_balance ?? nextBalance) };
    }
  }

  return { ok: false, status: 409, error: 'Concurrent balance update conflict' };
}

async function handleCpxPostback(req: NextRequest) {
  try {
    const params = await parseParams(req);
    const config = await loadSecurityConfig();
    const ip = extractClientIp(req);

    const appId = (params.app_id || '').trim();
    const userId = (params.ext_user_id || params.user_id || '').trim();
    const transId = (params.trans_id || '').trim();
    const amountLocal = params.amount_local || '';
    const amountUsd = params.amount_usd || '';
    const status = (params.status || '1').trim();
    const providedHash = (params.hash || params.secure_hash || '').trim().toLowerCase();
    const providedToken = (params.token || '').trim();

    if (!userId || !transId) {
      return NextResponse.json(
        { ok: false, error: 'missing_required_fields' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    if (config.cpxAppId && appId && appId !== config.cpxAppId) {
      await logSecurityEvent({
        type: 'security_flag',
        title: 'CPX Postback App ID Mismatch',
        payload: { userId, transId, appId, expectedAppId: config.cpxAppId, ip, status },
      });
      return NextResponse.json(
        { ok: false, error: 'invalid_app_id' },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    const expectedMd5 = crypto
      .createHash('md5')
      .update(`${transId}-${config.cpxSecureHash}`)
      .digest('hex')
      .toLowerCase();

    const hashMatches = Boolean(providedHash && safeEqualHexOrStr(providedHash, expectedMd5));
    const tokenMatches = Boolean(
      providedToken && safeEqualHexOrStr(providedToken, config.cpxSecureHash)
    );

    if (!hashMatches && !tokenMatches) {
      await logSecurityEvent({
        type: 'security_flag',
        title: 'CPX Postback Invalid Signature',
        payload: {
          code: 'S2S_INVALID_SIGNATURE',
          userId,
          transId,
          appId: appId || null,
          ip,
          status,
        },
      });
      return NextResponse.json(
        { ok: false, error: 'invalid_signature' },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    if (status !== '1' && status !== '2') {
      return NextResponse.json(
        { ok: false, error: 'unsupported_status' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    // Duplicate transaction check via system_messages
    const dupCheckType = status === '2' ? 's2s_reversal' : 's2s_postback_tx';
    const { data: existingTx } = await supabase
      .from('system_messages')
      .select('id')
      .eq('type', dupCheckType)
      .eq('title', transId)
      .limit(1)
      .maybeSingle();

    if (existingTx) {
      return NextResponse.json(
        { ok: false, duplicate: true },
        { status: 409, headers: CORS_HEADERS }
      );
    }

    const coins = Math.round(Number(amountLocal) || Number(amountUsd) * 900000);
    if (!Number.isFinite(coins) || coins <= 0) {
      return NextResponse.json(
        { ok: false, error: 'invalid_amount' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    if (status === '1') {
      const creditRes = await adjustUserCoins({ userId, delta: coins });
      if (!creditRes.ok) {
        return NextResponse.json(
          { ok: false, error: creditRes.error },
          { status: creditRes.status, headers: CORS_HEADERS }
        );
      }

      try {
        await supabase.from('coin_transactions').insert({
          user_id: userId,
          type: 's2s_survey',
          amount: coins,
          balance_after: creditRes.newBalance,
          description: `CPX Research S2S Survey [tx:${transId}]`,
        });
      } catch (txErr) {
        console.warn('[api/postback/cpx] Failed to insert coin_transactions:', txErr);
      }

      await logSecurityEvent({
        type: 's2s_postback_tx',
        title: transId,
        payload: {
          provider: 'cpx_research',
          userId,
          transId,
          appId: appId || null,
          coins,
          amountLocal,
          amountUsd,
          newBalance: creditRes.newBalance,
          ip,
          status: 'credited',
        },
      });

      return NextResponse.json(
        { ok: true, status: 'credited', coins, transId },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    // status === '2' (Reversal / Chargeback)
    const deductRes = await adjustUserCoins({
      userId,
      delta: -coins,
      allowNegativeClamp: true,
    });
    if (!deductRes.ok) {
      return NextResponse.json(
        { ok: false, error: deductRes.error },
        { status: deductRes.status, headers: CORS_HEADERS }
      );
    }

    try {
      await supabase.from('coin_transactions').insert({
        user_id: userId,
        type: 's2s_survey_reversal',
        amount: -coins,
        balance_after: deductRes.newBalance,
        description: `CPX Research S2S Reversal [tx:${transId}]`,
      });
    } catch (txErr) {
      console.warn('[api/postback/cpx] Failed to insert reversal coin_transactions:', txErr);
    }

    await logSecurityEvent({
      type: 's2s_reversal',
      title: transId,
      payload: {
        provider: 'cpx_research',
        userId,
        transId,
        coins,
        newBalance: deductRes.newBalance,
        ip,
        status: 'reversed',
      },
    });

    await logSecurityEvent({
      type: 'security_flag',
      title: 'CPX Survey Chargeback / Reversal',
      payload: {
        code: 'S2S_REVERSAL',
        userId,
        transId,
        coinsReversed: coins,
        ip,
      },
    });

    return NextResponse.json(
      { ok: true, status: 'reversed', coins, transId },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Postback processing failed';
    console.error('[api/postback/cpx]', err);
    return NextResponse.json({ ok: false, error: message }, { status: 500, headers: CORS_HEADERS });
  }
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function GET(req: NextRequest) {
  return handleCpxPostback(req);
}

export async function POST(req: NextRequest) {
  return handleCpxPostback(req);
}
