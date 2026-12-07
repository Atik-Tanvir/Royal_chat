import { NextRequest, NextResponse } from 'next/server';
import {
  loadSecurityConfig,
  isDisposableEmail,
  extractClientIp,
  inspectClientIp,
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

export async function POST(req: NextRequest) {
  try {
    const body = (await req.json().catch(() => ({}))) as {
      action?: string;
      userId?: string;
      email?: string;
      deviceId?: string;
      androidId?: string;
      deviceModel?: string;
      manufacturer?: string;
      osVersion?: string;
      isEmulator?: boolean;
      isRooted?: boolean;
      platform?: string;
    };

    const action = String(body.action || 'session_check').trim();
    const userId = body.userId ? String(body.userId).trim() : '';
    const email = body.email ? String(body.email).trim() : '';
    const deviceId = body.deviceId ? String(body.deviceId).trim() : '';
    const androidId = body.androidId ? String(body.androidId).trim() : '';
    const deviceModel = body.deviceModel ? String(body.deviceModel).trim() : '';
    const manufacturer = body.manufacturer ? String(body.manufacturer).trim() : '';
    const osVersion = body.osVersion ? String(body.osVersion).trim() : '';
    const isEmulator = Boolean(body.isEmulator);
    const isRooted = Boolean(body.isRooted);
    const platform = String(body.platform || '').trim().toLowerCase();

    const config = await loadSecurityConfig();
    const ip = extractClientIp(req);

    // (a) Disposable email check
    if (email && isDisposableEmail(email)) {
      const reason = 'Temporary or disposable email addresses are not allowed.';
      await logSecurityEvent({
        type: 'security_flag',
        title: 'Disposable Email Blocked',
        payload: {
          code: 'DISPOSABLE_EMAIL',
          action,
          userId: userId || null,
          email,
          deviceId: deviceId || null,
          ip,
          platform: platform || null,
          reason,
        },
      });
      return NextResponse.json(
        { allowed: false, code: 'DISPOSABLE_EMAIL', reason },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // (b) Rooted / Emulator check (non-web only)
    if ((isEmulator || isRooted) && config.blockRootedEmulator && platform !== 'web') {
      const code = isRooted ? 'ROOTED_DEVICE' : 'EMULATOR_DETECTED';
      const reason = isRooted
        ? 'Rooted or jailbroken devices are not permitted.'
        : 'Emulators and virtual devices are not permitted.';
      await logSecurityEvent({
        type: 'security_flag',
        title: 'Rooted/Emulator Device Blocked',
        payload: {
          code,
          action,
          userId: userId || null,
          deviceId: deviceId || null,
          androidId: androidId || null,
          deviceModel: deviceModel || null,
          manufacturer: manufacturer || null,
          osVersion: osVersion || null,
          isEmulator,
          isRooted,
          ip,
          platform: platform || null,
          reason,
        },
      });
      return NextResponse.json(
        { allowed: false, code, reason },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // (c) IP / VPN / Proxy / Tor / Datacenter check
    const ipInfo = await inspectClientIp(ip);

    await logSecurityEvent({
      type: 'ip_security_log',
      title: `IP Check (${action})`,
      payload: {
        action,
        userId: userId || null,
        ip: ipInfo.ip,
        country: ipInfo.country,
        isp: ipInfo.isp,
        isVpn: ipInfo.isVpnOrProxy,
        isProxy: ipInfo.isVpnOrProxy,
        isVpnOrProxy: ipInfo.isVpnOrProxy,
        isDatacenter: ipInfo.isDatacenter,
        isLocalDev: ipInfo.isLocalDev,
        isBlocked: Boolean(config.blockVpnProxy && ipInfo.isBlocked),
        deviceId: deviceId || null,
        platform: platform || null,
      },
    });

    if (config.blockVpnProxy && ipInfo.isBlocked) {
      const reason = ipInfo.reason || 'VPN, Proxy, Tor, or Datacenter IP detected and blocked.';
      await logSecurityEvent({
        type: 'security_flag',
        title: 'VPN/Proxy/Datacenter Blocked',
        payload: {
          code: 'VPN_PROXY_BLOCKED',
          action,
          userId: userId || null,
          ip: ipInfo.ip,
          country: ipInfo.country,
          isp: ipInfo.isp,
          isVpnOrProxy: ipInfo.isVpnOrProxy,
          isDatacenter: ipInfo.isDatacenter,
          deviceId: deviceId || null,
          platform: platform || null,
          reason,
        },
      });
      return NextResponse.json(
        {
          allowed: false,
          code: 'VPN_PROXY_BLOCKED',
          reason,
          ip: ipInfo.ip,
          country: ipInfo.country,
          isp: ipInfo.isp,
        },
        { status: 403, headers: CORS_HEADERS }
      );
    }

    // (d) Allowed
    return NextResponse.json(
      {
        allowed: true,
        ip: ipInfo.ip,
        country: ipInfo.country,
        isp: ipInfo.isp,
        localDev: ipInfo.isLocalDev,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Security check failed';
    console.error('[api/security/check POST]', err);
    return NextResponse.json(
      { allowed: false, code: 'SERVER_ERROR', reason: message },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
