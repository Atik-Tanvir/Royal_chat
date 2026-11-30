import { NextRequest, NextResponse } from 'next/server';
import {
  loadMetaTrackingConfig,
  appendMetaEventLog,
  sha256Normalized,
  sha256Phone,
  MetaEventLogEntry,
} from '../../../../shared/lib/metaTracking';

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
    const body = await req.json();
    const config = loadMetaTrackingConfig();

    const eventName = String(body.eventName || 'PageView').trim();
    const eventId =
      String(body.eventId || '').trim() ||
      `rc_${eventName.toLowerCase()}_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
    const actionSource = String(body.actionSource || 'website').trim();
    const eventSourceUrl =
      String(body.eventSourceUrl || '').trim() || req.headers.get('referer') || 'http://localhost:3005';
    const channel = String(body.channel || 'Browser Pixel + CAPI');

    const forwardedFor = req.headers.get('x-forwarded-for');
    const clientIp =
      body.clientIp ||
      (forwardedFor ? forwardedFor.split(',')[0].trim() : req.headers.get('x-real-ip') || '127.0.0.1');
    const clientUserAgent =
      body.clientUserAgent || req.headers.get('user-agent') || 'RoyalChatLive/1.0';

    const rawUser = body.userData || {};
    const hashedUserData: Record<string, any> = {
      client_ip_address: clientIp,
      client_user_agent: clientUserAgent,
    };

    const em = sha256Normalized(rawUser.email);
    const ph = sha256Phone(rawUser.phone);
    const externalId = sha256Normalized(rawUser.externalId || rawUser.userId);
    const fn = sha256Normalized(rawUser.firstName);
    const country = sha256Normalized(rawUser.country);

    if (em) hashedUserData.em = [em];
    if (ph) hashedUserData.ph = [ph];
    if (externalId) hashedUserData.external_id = [externalId];
    if (fn) hashedUserData.fn = [fn];
    if (country) hashedUserData.country = [country];
    if (rawUser.fbp) hashedUserData.fbp = String(rawUser.fbp);
    if (rawUser.fbc) hashedUserData.fbc = String(rawUser.fbc);

    const rawCustom = body.customData || {};
    const customData: Record<string, any> = {};
    if (rawCustom.value !== undefined && rawCustom.value !== null) {
      customData.value = Number(rawCustom.value);
    }
    if (rawCustom.currency) customData.currency = String(rawCustom.currency).toUpperCase();
    if (rawCustom.contentName) customData.content_name = String(rawCustom.contentName);
    if (rawCustom.contentCategory) customData.content_category = String(rawCustom.contentCategory);
    if (rawCustom.contentType) customData.content_type = String(rawCustom.contentType);
    if (Array.isArray(rawCustom.contentIds) && rawCustom.contentIds.length > 0) {
      customData.content_ids = rawCustom.contentIds.map(String);
    }
    if (rawCustom.numItems !== undefined) customData.num_items = Number(rawCustom.numItems);

    const metaEventPayload: Record<string, any> = {
      data: [
        {
          event_name: eventName,
          event_time: Math.floor(Date.now() / 1000),
          event_id: eventId,
          action_source: actionSource,
          event_source_url: eventSourceUrl,
          user_data: hashedUserData,
          ...(Object.keys(customData).length > 0 ? { custom_data: customData } : {}),
        },
      ],
    };

    const effectiveTestCode =
      (body.testEventCode !== undefined ? String(body.testEventCode).trim() : '') ||
      config.testEventCode;
    if (effectiveTestCode) {
      metaEventPayload.test_event_code = effectiveTestCode;
    }

    // Check if CAPI is disabled
    if (!config.capiEnabled) {
      const log: MetaEventLogEntry = {
        id: `log_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
        eventId,
        eventName,
        channel,
        actionSource,
        value: customData.value,
        currency: customData.currency,
        status: 'disabled',
        message: 'Server-side CAPI is currently disabled in Admin settings.',
        createdAt: new Date().toISOString(),
      };
      appendMetaEventLog(log);
      return NextResponse.json(
        { success: false, status: 'disabled', eventId, payload: metaEventPayload, log },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    // Check if credentials are missing -> log validated dry_run so Admin can inspect exact CAPI payload
    if (!config.pixelId || !config.capiAccessToken) {
      const log: MetaEventLogEntry = {
        id: `log_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
        eventId,
        eventName,
        channel,
        actionSource,
        value: customData.value,
        currency: customData.currency,
        status: 'dry_run',
        message: 'Validated SHA-256 CAPI payload ready (enter Pixel ID & CAPI Access Token to dispatch live to Meta Graph API).',
        createdAt: new Date().toISOString(),
      };
      appendMetaEventLog(log);
      return NextResponse.json(
        {
          success: true,
          status: 'dry_run',
          eventId,
          message: log.message,
          payload: metaEventPayload,
          log,
        },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    // Dispatch live to Meta Conversions API (Graph API)
    const graphEndpoint = `https://graph.facebook.com/${config.apiVersion}/${encodeURIComponent(
      config.pixelId
    )}/events?access_token=${encodeURIComponent(config.capiAccessToken)}`;

    const graphRes = await fetch(graphEndpoint, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(metaEventPayload),
    });

    const graphData = await graphRes.json().catch(() => ({}));

    if (!graphRes.ok) {
      const errMsg = graphData?.error?.message || `Meta Graph API HTTP ${graphRes.status}`;
      const log: MetaEventLogEntry = {
        id: `log_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
        eventId,
        eventName,
        channel,
        actionSource,
        value: customData.value,
        currency: customData.currency,
        status: 'error',
        httpStatus: graphRes.status,
        fbtraceId: graphData?.error?.fbtrace_id,
        message: errMsg,
        createdAt: new Date().toISOString(),
      };
      appendMetaEventLog(log);
      return NextResponse.json(
        {
          success: false,
          status: 'error',
          eventId,
          error: errMsg,
          metaResponse: graphData,
          payload: metaEventPayload,
          log,
        },
        { status: 200, headers: CORS_HEADERS }
      );
    }

    const log: MetaEventLogEntry = {
      id: `log_${Date.now()}_${Math.random().toString(36).slice(2, 6)}`,
      eventId,
      eventName,
      channel,
      actionSource,
      value: customData.value,
      currency: customData.currency,
      status: 'sent',
      httpStatus: graphRes.status,
      eventsReceived: graphData?.events_received ?? 1,
      fbtraceId: graphData?.fbtrace_id,
      message: `Dispatched to Meta CAPI (${config.apiVersion}) • events_received: ${graphData?.events_received ?? 1}`,
      createdAt: new Date().toISOString(),
    };
    appendMetaEventLog(log);

    return NextResponse.json(
      {
        success: true,
        status: 'sent',
        eventId,
        metaResponse: graphData,
        payload: metaEventPayload,
        log,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: any) {
    console.error('[api/tracking/capi POST]', err);
    return NextResponse.json(
      { success: false, status: 'error', error: err?.message || 'CAPI dispatch error' },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
