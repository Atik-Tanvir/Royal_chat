import React from 'react';

function resolvePaymentLogoSrc(method: string): string | null {
  const m = (method || '').toLowerCase();
  if (m.includes('bkash')) return '/images/payments/bkash.png';
  if (m.includes('nagad')) return '/images/payments/nagad.png';
  if (m.includes('binance')) return '/images/payments/binance_bep20.png';
  if (m.includes('rocket')) return '/images/payments/rocket.png';
  if (m.includes('epay')) return '/images/payments/epay.png';
  if (m.includes('google')) return '/images/payments/google_pay.png';
  if (m.includes('phonepe')) return '/images/payments/phonepe.png';
  if (m.includes('paytm')) return '/images/payments/paytm.png';
  if (m.includes('pkr') || m.includes('bank')) return '/images/payments/pkr_bank.png';
  if (m.includes('easypaisa')) return '/images/payments/easypaisa.png';
  return null;
}

export function PaymentMethodLogo({
  method,
  size = 28,
}: {
  method: string;
  size?: number;
}) {
  const src = resolvePaymentLogoSrc(method);

  if (src) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-white border border-slate-200 p-1 flex items-center justify-center shrink-0 shadow-sm overflow-hidden"
      >
        <img src={src} alt={method} className="w-full h-full object-contain" />
      </div>
    );
  }

  return (
    <div
      style={{ width: size, height: size }}
      className="rounded-lg bg-slate-700 flex items-center justify-center shrink-0 text-xs"
    >
      💳
    </div>
  );
}
