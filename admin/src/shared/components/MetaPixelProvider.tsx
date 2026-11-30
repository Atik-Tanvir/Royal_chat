'use client';

import { useEffect, useRef } from 'react';
import { usePathname } from 'next/navigation';

declare global {
  interface Window {
    fbq?: (...args: any[]) => void;
    _fbq?: any;
    __royalMetaPixelId?: string;
  }
}

export function getCookieValue(name: string): string | undefined {
  if (typeof document === 'undefined') return undefined;
  const match = document.cookie.match(new RegExp(`(^| )${name}=([^;]+)`));
  return match ? decodeURIComponent(match[2]) : undefined;
}

export function createDeduplicatedEventId(eventName: string): string {
  return `rc_${eventName.toLowerCase()}_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
}

export function initBrowserMetaPixel(pixelId: string) {
  if (typeof window === 'undefined' || !pixelId) return;
  if (window.__royalMetaPixelId === pixelId && typeof window.fbq === 'function') return;

  if (typeof window.fbq !== 'function') {
    const n: any = function (...args: any[]) {
      if (n.callMethod) {
        n.callMethod.apply(n, args);
      } else {
        n.queue.push(args);
      }
    };
    if (!window._fbq) window._fbq = n;
    n.push = n;
    n.loaded = true;
    n.version = '2.0';
    n.queue = [];
    window.fbq = n;

    const script = document.createElement('script');
    script.async = true;
    script.src = 'https://connect.facebook.net/en_US/fbevents.js';
    document.head.appendChild(script);
  }

  window.fbq?.('init', pixelId);
  window.__royalMetaPixelId = pixelId;
}

export async function trackMetaDualEvent({
  eventName,
  customData = {},
  userData = {},
  pixelId,
  pixelEnabled = true,
  capiEnabled = true,
  testEventCode,
}: {
  eventName: string;
  customData?: Record<string, any>;
  userData?: Record<string, any>;
  pixelId?: string;
  pixelEnabled?: boolean;
  capiEnabled?: boolean;
  testEventCode?: string;
}) {
  const eventId = createDeduplicatedEventId(eventName);
  let browserFired = false;

  if (pixelEnabled && pixelId && typeof window !== 'undefined') {
    initBrowserMetaPixel(pixelId);
    if (typeof window.fbq === 'function') {
      window.fbq('track', eventName, customData, { eventID: eventId });
      browserFired = true;
    }
  }

  let capiResult: any = null;
  if (capiEnabled) {
    const res = await fetch('/api/tracking/capi', {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        eventName,
        eventId,
        actionSource: 'website',
        eventSourceUrl: typeof window !== 'undefined' ? window.location.href : 'http://localhost:4000',
        channel: browserFired ? 'Browser Pixel + Server CAPI' : 'Server-Side CAPI',
        testEventCode,
        userData: {
          ...userData,
          fbp: getCookieValue('_fbp'),
          fbc: getCookieValue('_fbc'),
        },
        customData,
      }),
    });
    capiResult = await res.json();
  }

  return { eventId, browserFired, capiResult };
}

export function MetaPixelProvider() {
  const pathname = usePathname();
  const configRef = useRef<{
    pixelEnabled: boolean;
    capiEnabled: boolean;
    pixelId: string;
    pageViewEnabled: boolean;
  } | null>(null);

  useEffect(() => {
    let active = true;
    async function boot() {
      try {
        const res = await fetch('/api/tracking/config');
        const cfg = await res.json();
        if (!active) return;

        configRef.current = {
          pixelEnabled: Boolean(cfg.pixelEnabled),
          capiEnabled: Boolean(cfg.capiEnabled),
          pixelId: cfg.pixelId || '',
          pageViewEnabled: cfg.events?.PageView !== false,
        };

        if (cfg.pixelEnabled && cfg.pixelId) {
          initBrowserMetaPixel(cfg.pixelId);
          if (cfg.events?.PageView !== false && typeof window.fbq === 'function') {
            const eventId = createDeduplicatedEventId('PageView');
            window.fbq('track', 'PageView', {}, { eventID: eventId });
          }
        }
      } catch {
        // non-blocking
      }
    }
    boot();
    return () => {
      active = false;
    };
  }, []);

  useEffect(() => {
    const cfg = configRef.current;
    if (!cfg || !cfg.pixelEnabled || !cfg.pixelId || !cfg.pageViewEnabled) return;
    if (typeof window !== 'undefined' && typeof window.fbq === 'function') {
      const eventId = createDeduplicatedEventId('PageView');
      window.fbq('track', 'PageView', {}, { eventID: eventId });
    }
  }, [pathname]);

  return null;
}
