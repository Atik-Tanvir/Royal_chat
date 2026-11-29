import { NextRequest, NextResponse } from 'next/server';
import { S3Client, GetObjectCommand } from '@aws-sdk/client-s3';
import { loadR2Config } from '../../../../shared/lib/r2';

const corsHeaders = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, HEAD, OPTIONS',
  'Access-Control-Allow-Headers': '*',
  'Cache-Control': 'public, max-age=86400',
};

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: corsHeaders });
}

export async function GET(req: NextRequest) {
  const key = req.nextUrl.searchParams.get('key');
  if (!key) {
    return NextResponse.json({ error: 'Missing key query parameter' }, { status: 400, headers: corsHeaders });
  }

  const cleanKey = key.replace(/^\/+/, '');
  const config = loadR2Config();

  if (config.accessKeyId && config.secretAccessKey) {
    try {
      const client = new S3Client({
        region: 'auto',
        endpoint: `https://${config.accountId}.r2.cloudflarestorage.com`,
        credentials: {
          accessKeyId: config.accessKeyId,
          secretAccessKey: config.secretAccessKey,
        },
      });
      const obj = await client.send(
        new GetObjectCommand({
          Bucket: config.bucket,
          Key: cleanKey,
        })
      );
      if (obj.Body) {
        const bytes = await obj.Body.transformToByteArray();
        return new NextResponse(Buffer.from(bytes), {
          status: 200,
          headers: {
            ...corsHeaders,
            'Content-Type': obj.ContentType || 'application/octet-stream',
          },
        });
      }
    } catch (err) {
      console.error('[R2 File Proxy Error]:', err);
    }
  }

  // Fallback to fetching public dev URL
  try {
    const publicResp = await fetch(`${config.publicUrl}/${cleanKey}`);
    if (publicResp.ok) {
      const buf = Buffer.from(await publicResp.arrayBuffer());
      return new NextResponse(buf, {
        status: 200,
        headers: {
          ...corsHeaders,
          'Content-Type': publicResp.headers.get('content-type') || 'application/octet-stream',
        },
      });
    }
  } catch (err) {
    console.error('[R2 Public Fetch Fallback Error]:', err);
  }

  return NextResponse.json({ error: 'File not found' }, { status: 404, headers: corsHeaders });
}
