import { NextRequest, NextResponse } from 'next/server';
import { supabase } from '../../../../shared/lib/supabase';

const CORS_HEADERS = {
  'Access-Control-Allow-Origin': '*',
  'Access-Control-Allow-Methods': 'GET, POST, OPTIONS',
  'Access-Control-Allow-Headers': 'Content-Type, Authorization',
  'Cache-Control': 'no-store, no-cache, must-revalidate',
};

function normalizeCountryName(raw: unknown): string {
  const trimmed = typeof raw === 'string' ? raw.trim() : '';
  if (!trimmed) return '';
  const lower = trimmed.toLowerCase();
  if (lower === 'uae' || lower === 'united arab emirates') {
    return 'United Arab Emirates';
  }
  if (lower === 'usa' || lower === 'united states' || lower === 'us') {
    return 'United States';
  }
  if (lower === 'uk' || lower === 'united kingdom' || lower === 'gb') {
    return 'United Kingdom';
  }
  return trimmed;
}

export async function OPTIONS() {
  return new NextResponse(null, { status: 204, headers: CORS_HEADERS });
}

export async function GET(req: NextRequest) {
  try {
    const userId = req.nextUrl.searchParams.get('userId')?.trim() || '';
    if (!userId) {
      return NextResponse.json(
        { ok: false, error: 'userId is required' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const [profileRes, langRes] = await Promise.all([
      supabase
        .from('profiles')
        .select('country, country_flag')
        .eq('id', userId)
        .maybeSingle(),
      supabase
        .from('system_messages')
        .select('content')
        .eq('type', 'user_language')
        .eq('title', userId)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle(),
    ]);

    if (profileRes.error) {
      console.warn('[api/profile/sync GET] profiles error:', profileRes.error.message);
    }
    if (langRes.error) {
      console.warn('[api/profile/sync GET] system_messages error:', langRes.error.message);
    }

    const rawCountry = profileRes.data?.country ?? null;
    const country = rawCountry ? normalizeCountryName(rawCountry) : null;
    const countryFlag = profileRes.data?.country_flag ?? null;
    const rawLanguage = langRes.data?.content ? String(langRes.data.content).trim() : '';
    const language = rawLanguage.length > 0 ? rawLanguage : null;

    return NextResponse.json(
      {
        ok: true,
        userId,
        country,
        countryFlag,
        language,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Failed to fetch profile sync data';
    console.error('[api/profile/sync GET]', err);
    return NextResponse.json(
      { ok: false, error: message },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}

export async function POST(req: NextRequest) {
  try {
    const body = (await req.json().catch(() => ({}))) as {
      userId?: unknown;
      nickname?: unknown;
      country?: unknown;
      countryFlag?: unknown;
      language?: unknown;
      bio?: unknown;
      avatarUrl?: unknown;
      gender?: unknown;
      age?: unknown;
    };

    const userId = typeof body.userId === 'string' ? body.userId.trim() : '';
    if (!userId) {
      return NextResponse.json(
        { ok: false, error: 'userId is required' },
        { status: 400, headers: CORS_HEADERS }
      );
    }

    const profileUpdates: Record<string, unknown> = {};

    if (typeof body.nickname === 'string' && body.nickname.trim().length > 0) {
      profileUpdates.nickname = body.nickname.trim();
    }
    if (typeof body.country === 'string' && body.country.trim().length > 0) {
      profileUpdates.country = normalizeCountryName(body.country);
    }
    if (typeof body.countryFlag === 'string' && body.countryFlag.trim().length > 0) {
      profileUpdates.country_flag = body.countryFlag.trim();
    }
    if (typeof body.bio === 'string') {
      profileUpdates.bio = body.bio.trim();
    }
    if (typeof body.avatarUrl === 'string' && body.avatarUrl.trim().length > 0) {
      profileUpdates.avatar_url = body.avatarUrl.trim();
    }
    if (typeof body.gender === 'string' && body.gender.trim().length > 0) {
      profileUpdates.gender = body.gender.trim();
    }
    if (body.age !== undefined && body.age !== null) {
      const parsedAge = Number(body.age);
      if (Number.isFinite(parsedAge) && parsedAge > 0) {
        profileUpdates.age = Math.trunc(parsedAge);
      }
    }

    if (Object.keys(profileUpdates).length > 0) {
      const { data: existingProfile, error: lookupError } = await supabase
        .from('profiles')
        .select('id')
        .eq('id', userId)
        .maybeSingle();

      if (lookupError) {
        return NextResponse.json(
          { ok: false, error: lookupError.message },
          { status: 500, headers: CORS_HEADERS }
        );
      }

      if (existingProfile) {
        const { error: updateError } = await supabase
          .from('profiles')
          .update(profileUpdates)
          .eq('id', userId);

        if (updateError) {
          return NextResponse.json(
            { ok: false, error: updateError.message },
            { status: 500, headers: CORS_HEADERS }
          );
        }
      } else {
        const { error: upsertError } = await supabase
          .from('profiles')
          .upsert(
            {
              id: userId,
              nickname:
                typeof profileUpdates.nickname === 'string'
                  ? profileUpdates.nickname
                  : 'RoyalUser',
              ...profileUpdates,
            },
            { onConflict: 'id' }
          );

        if (upsertError) {
          return NextResponse.json(
            { ok: false, error: upsertError.message },
            { status: 500, headers: CORS_HEADERS }
          );
        }
      }
    }

    let savedLanguage: string | null = null;
    if (typeof body.language === 'string' && body.language.trim().length > 0) {
      savedLanguage = body.language.trim();
      const { data: existingLang } = await supabase
        .from('system_messages')
        .select('id')
        .eq('type', 'user_language')
        .eq('title', userId)
        .order('created_at', { ascending: false })
        .limit(1)
        .maybeSingle();

      if (existingLang?.id) {
        const { error: langUpdateErr } = await supabase
          .from('system_messages')
          .update({ content: savedLanguage, is_read: true })
          .eq('id', existingLang.id);

        if (langUpdateErr) {
          console.warn('[api/profile/sync POST] update user_language error:', langUpdateErr.message);
        }
      } else {
        const { error: langInsertErr } = await supabase
          .from('system_messages')
          .insert({
            type: 'user_language',
            title: userId,
            content: savedLanguage,
            is_read: true,
          });

        if (langInsertErr) {
          console.warn('[api/profile/sync POST] insert user_language error:', langInsertErr.message);
        }
      }
    }

    return NextResponse.json(
      {
        ok: true,
        userId,
        country: (profileUpdates.country as string | undefined) ?? null,
        countryFlag: (profileUpdates.country_flag as string | undefined) ?? null,
        language: savedLanguage,
      },
      { status: 200, headers: CORS_HEADERS }
    );
  } catch (err: unknown) {
    const message = err instanceof Error ? err.message : 'Failed to sync profile';
    console.error('[api/profile/sync POST]', err);
    return NextResponse.json(
      { ok: false, error: message },
      { status: 500, headers: CORS_HEADERS }
    );
  }
}
