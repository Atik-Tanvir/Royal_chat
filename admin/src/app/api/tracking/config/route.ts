import { NextRequest, NextResponse } from 'next/server';
import { supabase } from '../../../../shared/lib/supabase';
import {
  loadMetaTrackingConfig,
  saveMetaTrackingConfig,
  loadMetaEventLogs,
  maskSecretToken,
} from '../../../../shared/lib/metaTracking';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Cache-Control': 'no-store',
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function GET() {
  const config = loadMetaTrackingConfig();
  const logs = loadMetaEventLogs();

  return NextResponse.json(
    {
      pixelEnabled: config.pixelEnabled,
      capiEnabled: config.capiEnabled,
      pixelId: config.pixelId,
      capiAccessTokenMasked: maskSecretToken(config.capiAccessToken),
      hasAccessToken: Boolean(config.capiAccessToken),
      testEventCode: config.testEventCode,
      apiVersion: config.apiVersion,
      deduplicationEnabled: config.deduplicationEnabled,
      events: config.events,
      updatedAt: config.updatedAt,
      isPixelReady: Boolean(config.pixelEnabled && config.pixelId),
      isCapiReady: Boolean(config.capiEnabled && config.pixelId && config.capiAccessToken),
      logs,
    },
    { headers: CORS_HEADERS }
  );
}

export async function POST(req: NextRequest) {
  try {
    const body = await req.json();
    const current = loadMetaTrackingConfig();

    const incomingToken =
      typeof body.capiAccessToken === 'string' ? body.capiAccessToken.trim() : '';
    const keepExistingToken =
      !incomingToken || incomingToken.includes('••••');

    const updated = saveMetaTrackingConfig({
      pixelEnabled: body.pixelEnabled !== undefined ? Boolean(body.pixelEnabled) : current.pixelEnabled,
      capiEnabled: body.capiEnabled !== undefined ? Boolean(body.capiEnabled) : current.capiEnabled,
      pixelId: body.pixelId !== undefined ? String(body.pixelId).trim() : current.pixelId,
      capiAccessToken: keepExistingToken ? current.capiAccessToken : incomingToken,
      testEventCode:
        body.testEventCode !== undefined ? String(body.testEventCode).trim() : current.testEventCode,
      apiVersion: body.apiVersion !== undefined ? String(body.apiVersion).trim() : current.apiVersion,
      deduplicationEnabled:
        body.deduplicationEnabled !== undefined
          ? Boolean(body.deduplicationEnabled)
          : current.deduplicationEnabled,
      events: {
        ...current.events,
        ...(body.events || {}),
      },
      updatedAt: new Date().toISOString(),
    });

    // Persist public-safe tracking metadata to Supabase for cross-device visibility
    try {
      await supabase.from('system_messages').insert({
        title: 'Meta Pixel & CAPI Config Updated',
        type: 'meta_tracking_config',
        content: JSON.stringify({
          pixelEnabled: updated.pixelEnabled,
          capiEnabled: updated.capiEnabled,
          pixelId: updated.pixelId,
          hasAccessToken: Boolean(updated.capiAccessToken),
          testEventCode: updated.testEventCode,
          apiVersion: updated.apiVersion,
          deduplicationEnabled: updated.deduplicationEnabled,
          events: updated.events,
          updatedAt: updated.updatedAt,
        }),
        is_read: true,
      });
    } catch (sbErr) {
      console.warn('[MetaTracking] Supabase config log note:', sbErr);
    }

    return NextResponse.json(
      {
        success: true,
        pixelEnabled: updated.pixelEnabled,
        capiEnabled: updated.capiEnabled,
        pixelId: updated.pixelId,
        capiAccessTokenMasked: maskSecretToken(updated.capiAccessToken),
        hasAccessToken: Boolean(updated.capiAccessToken),
        testEventCode: updated.testEventCode,
        apiVersion: updated.apiVersion,
        deduplicationEnabled: updated.deduplicationEnabled,
        events: updated.events,
        updatedAt: updated.updatedAt,
        isPixelReady: Boolean(updated.pixelEnabled && updated.pixelId),
        isCapiReady: Boolean(updated.capiEnabled && updated.pixelId && updated.capiAccessToken),
      },
      { headers: CORS_HEADERS }
    );
  } catch (err: any) {
    console.error('[api/tracking/config POST]', err);
    return NextResponse.json(
      { success: false, error: err?.message || 'Failed to save Meta Pixel & CAPI config' },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
