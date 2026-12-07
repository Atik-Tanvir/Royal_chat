import { NextRequest, NextResponse } from 'next/server';
import {
  loadSecurityConfig,
  saveSecurityConfig,
  maskSecretValue,
  SecurityConfig,
} from '../../../../shared/lib/security';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Cache-Control': 'no-store',
};

function buildConfigResponse(config: SecurityConfig, origin: string) {
  const { cpxSecureHash, ...safeConfig } = config;
  const appIdSegment = config.cpxAppId ? encodeURIComponent(config.cpxAppId) : '{app_id}';
  const postbackTemplateUrl = `${origin}/api/postback/cpx?app_id=${appIdSegment}&ext_user_id={user_id}&trans_id={trans_id}&amount_local={amount_local}&amount_usd={amount_usd}&status={status}&hash={secure_hash}`;

  return {
    ...safeConfig,
    cpxSecureHashMasked: maskSecretValue(cpxSecureHash),
    hasSecureHash: Boolean(cpxSecureHash),
    postbackTemplateUrl,
  };
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function GET(req: NextRequest) {
  try {
    const config = await loadSecurityConfig();
    const origin = req.nextUrl?.origin || 'http://localhost:3005';
    return NextResponse.json(buildConfigResponse(config, origin), {
      status: 200,
      headers: CORS_HEADERS,
    });
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Failed to load security config';
    console.error('[api/security/config GET]', err);
    return NextResponse.json({ ok: false, error: message }, { status: 500, headers: CORS_HEADERS });
  }
}

export async function POST(req: NextRequest) {
  try {
    const body = (await req.json()) as Partial<SecurityConfig>;
    const updated = await saveSecurityConfig({
      ...(body.cpxAppId !== undefined ? { cpxAppId: String(body.cpxAppId) } : {}),
      ...(body.cpxSecureHash !== undefined ? { cpxSecureHash: String(body.cpxSecureHash) } : {}),
      ...(body.blockVpnProxy !== undefined ? { blockVpnProxy: Boolean(body.blockVpnProxy) } : {}),
      ...(body.blockRootedEmulator !== undefined
        ? { blockRootedEmulator: Boolean(body.blockRootedEmulator) }
        : {}),
      ...(body.dailyCooldownHours !== undefined
        ? { dailyCooldownHours: Number(body.dailyCooldownHours) }
        : {}),
      ...(body.hourlyRewardLimit !== undefined
        ? { hourlyRewardLimit: Number(body.hourlyRewardLimit) }
        : {}),
      ...(body.dailyRewardLimit !== undefined
        ? { dailyRewardLimit: Number(body.dailyRewardLimit) }
        : {}),
      ...(body.burstCooldownSeconds !== undefined
        ? { burstCooldownSeconds: Number(body.burstCooldownSeconds) }
        : {}),
    });

    const origin = req.nextUrl?.origin || 'http://localhost:3005';
    return NextResponse.json(
      {
        ok: true,
        ...buildConfigResponse(updated, origin),
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Failed to save security config';
    console.error('[api/security/config POST]', err);
    return NextResponse.json({ ok: false, error: message }, { status: 500, headers: CORS_HEADERS });
  }
}
