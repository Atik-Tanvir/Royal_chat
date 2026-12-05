import { NextRequest, NextResponse } from 'next/server';
import crypto from 'crypto';

const LIVEKIT_URL =
  process.env.NEXT_PUBLIC_LIVEKIT_URL || 'wss://royal-chat-live-a78egp07.livekit.cloud';
const LIVEKIT_API_KEY = process.env.LIVEKIT_API_KEY || 'APImSdrocERdGX4';
const LIVEKIT_API_SECRET =
  process.env.LIVEKIT_API_SECRET || 'VM8CroEHxuyYVXtiOeeSQt1KDh5f6owMLMkwUVpn4RvB';

function base64UrlEncode(input: Buffer | string): string {
  const buf = typeof input === 'string' ? Buffer.from(input, 'utf8') : input;
  return buf
    .toString('base64')
    .replace(/=/g, '')
    .replace(/\+/g, '-')
    .replace(/\//g, '_');
}

function createLiveKitJwt({
  roomName,
  identity,
  name,
  canPublish = true,
  canSubscribe = true,
  ttlSeconds = 3600,
}: {
  roomName: string;
  identity: string;
  name: string;
  canPublish?: boolean;
  canSubscribe?: boolean;
  ttlSeconds?: number;
}): string {
  const now = Math.floor(Date.now() / 1000);
  const header = { alg: 'HS256', typ: 'JWT' };
  const payload = {
    iss: LIVEKIT_API_KEY,
    sub: identity,
    name,
    nbf: now - 10,
    exp: now + ttlSeconds,
    jti: `${identity}_${now}`,
    video: {
      room: roomName,
      roomJoin: true,
      canPublish,
      canSubscribe,
      canPublishData: true,
    },
  };

  const encodedHeader = base64UrlEncode(JSON.stringify(header));
  const encodedPayload = base64UrlEncode(JSON.stringify(payload));
  const signingInput = `${encodedHeader}.${encodedPayload}`;
  const signature = crypto
    .createHmac('sha256', LIVEKIT_API_SECRET)
    .update(signingInput)
    .digest();

  return `${signingInput}.${base64UrlEncode(signature)}`;
}

export async function OPTIONS() {
  return new NextResponse(null, {
    status: 204,
    headers: {
      'Access-Control-Allow-Origin': '*',
      'Access-Control-Allow-Methods': 'GET, OPTIONS',
      'Access-Control-Allow-Headers': 'Content-Type, Authorization',
    },
  });
}

export async function GET(req: NextRequest) {
  const { searchParams } = new URL(req.url);
  const roomName = searchParams.get('room') || 'royal_live_5min_showcase';
  const identity =
    searchParams.get('identity') || `host_studio_${Date.now().toString().slice(-5)}`;
  const name = searchParams.get('name') || 'Tania Royal Host';

  const token = createLiveKitJwt({
    roomName,
    identity,
    name,
    canPublish: true,
    canSubscribe: true,
  });

  return NextResponse.json(
    {
      token,
      url: LIVEKIT_URL,
      roomName,
      identity,
      name,
    },
    {
      headers: {
        'Access-Control-Allow-Origin': '*',
        'Cache-Control': 'no-store',
      },
    }
  );
}
