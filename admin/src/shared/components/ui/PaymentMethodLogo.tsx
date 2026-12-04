import React from 'react';

export function PaymentMethodLogo({
  method,
  size = 28,
}: {
  method: string;
  size?: number;
}) {
  const m = (method || '').toLowerCase();

  if (m.includes('bkash')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-[#E2136E] flex items-center justify-center shrink-0 shadow-sm"
      >
        <svg viewBox="0 0 24 24" className="w-[65%] h-[65%]" fill="none">
          <path d="M3 4L14 11L8 21L3 4Z" fill="#FFFFFF" />
          <path d="M12.5 5L21 10L13.5 12.5L12.5 5Z" fill="#FFD1E6" />
          <path d="M14 11.5L19.5 19.5L10 15.5L14 11.5Z" fill="#FFFFFF" />
        </svg>
      </div>
    );
  }

  if (m.includes('nagad')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-white border border-[#F26522] flex items-center justify-center shrink-0 shadow-sm"
      >
        <svg viewBox="0 0 24 24" className="w-[70%] h-[70%]" fill="none">
          <circle cx="12" cy="14" r="6" fill="#F7941D" />
          <path d="M12 2C16 6 15 11 12 13C9.5 10.5 9.5 6 12 2Z" fill="#ED1C24" />
          <path d="M5 6.5C10 8.5 11 12 10 14C6.5 12.5 4.5 9.5 5 6.5Z" fill="#ED1C24" />
        </svg>
      </div>
    );
  }

  if (m.includes('binance')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-[#181A20] border border-[#F0B90B] flex items-center justify-center shrink-0 shadow-sm"
      >
        <svg viewBox="0 0 24 24" className="w-[68%] h-[68%]" fill="#F0B90B">
          <path d="M12 3L15.2 6.2L12 9.4L8.8 6.2L12 3Z" />
          <path d="M12 14.6L15.2 17.8L12 21L8.8 17.8L12 14.6Z" />
          <path d="M5.2 9.8L8.4 13L5.2 16.2L2 13L5.2 9.8Z" />
          <path d="M18.8 9.8L22 13L18.8 16.2L15.6 13L18.8 9.8Z" />
          <path d="M12 9.8L14.4 12.2L12 14.6L9.6 12.2L12 9.8Z" />
        </svg>
      </div>
    );
  }

  if (m.includes('rocket')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-[#8C3494] flex items-center justify-center shrink-0 shadow-sm"
      >
        <svg viewBox="0 0 24 24" className="w-[64%] h-[64%]" fill="none">
          <path
            d="M14.5 3.5C17.5 3.5 20.5 6.5 20.5 9.5C18 14 14.5 16.5 10.5 17.5L6.5 13.5C7.5 9.5 10 6 14.5 3.5Z"
            fill="#FFFFFF"
          />
          <circle cx="15" cy="9" r="1.8" fill="#8C3494" />
          <path d="M7 15L4 20L9 17" fill="#FDE047" />
        </svg>
      </div>
    );
  }

  if (m.includes('epay')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-full bg-[#004B9B] flex items-center justify-center shrink-0 shadow-sm"
      >
        <span className="text-[10px] font-black italic tracking-tight text-white">
          <span className="text-[#38BDF8]">e</span>pay
        </span>
      </div>
    );
  }

  if (m.includes('google')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-white border border-slate-200 flex items-center justify-center shrink-0 shadow-sm"
      >
        <svg viewBox="0 0 24 24" className="w-[65%] h-[65%]">
          <path
            fill="#4285F4"
            d="M22.56 12.25c0-.78-.07-1.53-.2-2.25H12v4.26h5.92c-.26 1.37-1.04 2.53-2.21 3.31v2.77h3.57c2.08-1.92 3.28-4.74 3.28-8.09z"
          />
          <path
            fill="#34A853"
            d="M12 23c2.97 0 5.46-.98 7.28-2.66l-3.57-2.77c-.98.66-2.23 1.06-3.71 1.06-2.86 0-5.29-1.93-6.16-4.53H2.18v2.84C3.99 20.53 7.7 23 12 23z"
          />
          <path
            fill="#FBBC05"
            d="M5.84 14.09c-.22-.66-.35-1.36-.35-2.09s.13-1.43.35-2.09V7.07H2.18C1.43 8.55 1 10.22 1 12s.43 3.45 1.18 4.93l2.85-2.22.81-.62z"
          />
          <path
            fill="#EA4335"
            d="M12 5.38c1.62 0 3.06.56 4.21 1.64l3.15-3.15C17.45 2.09 14.97 1 12 1 7.7 1 3.99 3.47 2.18 7.07l3.66 2.84c.87-2.6 3.3-4.53 6.16-4.53z"
          />
        </svg>
      </div>
    );
  }

  if (m.includes('phonepe')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-full bg-[#5F259F] flex items-center justify-center shrink-0 shadow-sm text-white font-black text-xs"
      >
        पे
      </div>
    );
  }

  if (m.includes('paytm')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-white border border-[#00BAF2] flex items-center justify-center shrink-0 shadow-sm"
      >
        <span className="text-[8px] font-black tracking-tighter">
          <span className="text-[#002970]">Pay</span>
          <span className="text-[#00BAF2]">tm</span>
        </span>
      </div>
    );
  }

  if (m.includes('pkr') || m.includes('bank')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-lg bg-[#01411C] border border-emerald-400 flex flex-col items-center justify-center shrink-0 shadow-sm text-white"
      >
        <span className="text-[10px] leading-none">🏛️</span>
        <span className="text-[7px] font-black text-emerald-300 leading-none mt-0.5">
          PKR
        </span>
      </div>
    );
  }

  if (m.includes('easypaisa')) {
    return (
      <div
        style={{ width: size, height: size }}
        className="rounded-full bg-[#00A859] flex items-center justify-center shrink-0 shadow-sm"
      >
        <span className="text-[11px] font-black italic text-white leading-none">
          e<span className="text-lime-200 text-[9px]">p</span>
        </span>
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
