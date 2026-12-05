'use client';

import React, { useEffect, useRef, useState, useCallback } from 'react';
import { Room, RoomEvent, ConnectionState, LocalVideoTrack, LocalAudioTrack } from 'livekit-client';
import { supabase } from '../../shared/lib/supabase';
import { redCoinsToHostDiamonds } from '../../shared/lib/currency';
import { Badge } from '../../shared/components/ui/Badge';
import {
  Video,
  VideoOff,
  Mic,
  MicOff,
  Radio,
  Users,
  Gift,
  MessageSquare,
  Send,
  RotateCcw,
  Pause,
  Play,
  Sparkles,
  Crown,
  Wifi,
  Camera,
  Volume2,
  Coins,
  Gem,
} from 'lucide-react';

interface FollowerProfile {
  id: string;
  name: string;
  flag: string;
  vip: number;
  avatarKey: string;
  color: string;
  giftedCoins: number;
  messagesSent: number;
  lastAction: string;
}

interface LiveFeedEvent {
  id: string;
  type: 'message' | 'gift' | 'join' | 'system';
  followerId: string;
  followerName: string;
  flag: string;
  vip: number;
  text: string;
  giftIcon?: string;
  giftName?: string;
  giftCoins?: number;
  timestamp: string;
}

interface GiftItem {
  name: string;
  icon: string;
  coins: number;
  color: string;
}

const STREAM_DURATION_SECONDS = 300; // 5 minutes exact

const ROYAL_GIFTS: GiftItem[] = [
  { name: 'Rose', icon: '🌹', coins: 10, color: '#f43f5e' },
  { name: 'Love Heart', icon: '💖', coins: 50, color: '#ec4899' },
  { name: 'Golden Mic', icon: '🎤', coins: 200, color: '#f59e0b' },
  { name: 'Supercar', icon: '🏎️', coins: 500, color: '#3b82f6' },
  { name: 'Royal Crown', icon: '👑', coins: 1000, color: '#eab308' },
  { name: 'Diamond Ring', icon: '💍', coins: 2500, color: '#06b6d4' },
  { name: 'Royal Rocket', icon: '🚀', coins: 5000, color: '#a855f7' },
];

const INITIAL_20_FOLLOWERS: FollowerProfile[] = [
  { id: 'f_01', name: 'Tanvir_Pro', flag: '🇧🇩', vip: 8, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#10b981', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_02', name: 'Priya_Star', flag: '🇮🇳', vip: 6, avatarKey: 'avatars/host_priya_live.jpg', color: '#f43f5e', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_03', name: 'Mehedi_Boss', flag: '🇧🇩', vip: 10, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#f59e0b', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_04', name: 'Zarina_VIP', flag: '🇦🇪', vip: 12, avatarKey: 'avatars/host_zarina_vip.jpg', color: '#a855f7', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_05', name: 'Shihab_King', flag: '🇧🇩', vip: 5, avatarKey: 'avatars/host_shihab_star.jpg', color: '#06b6d4', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_06', name: 'Ananya_Live', flag: '🇮🇳', vip: 7, avatarKey: 'avatars/host_tania_royal.jpg', color: '#ec4899', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_07', name: 'Rifat_Royal', flag: '🇧🇩', vip: 9, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#14b8a6', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_08', name: 'Ayesha_Queen', flag: '🇵🇰', vip: 11, avatarKey: 'avatars/host_zarina_vip.jpg', color: '#f97316', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_09', name: 'Fahim_Turbo', flag: '🇧🇩', vip: 4, avatarKey: 'avatars/host_shihab_star.jpg', color: '#3b82f6', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_10', name: 'Vikram_Rider', flag: '🇮🇳', vip: 6, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#84cc16', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_11', name: 'Nabila_Sings', flag: '🇧🇩', vip: 8, avatarKey: 'avatars/host_tania_royal.jpg', color: '#e879f9', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_12', name: 'Hamza_Speed', flag: '🇵🇰', vip: 7, avatarKey: 'avatars/host_shihab_star.jpg', color: '#22d3ee', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_13', name: 'Sabbir_Host', flag: '🇧🇩', vip: 5, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#34d399', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_14', name: 'Simran_Glow', flag: '🇮🇳', vip: 9, avatarKey: 'avatars/host_priya_live.jpg', color: '#fb7185', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_15', name: 'Tariq_Ace', flag: '🇵🇰', vip: 6, avatarKey: 'avatars/host_shihab_star.jpg', color: '#fbbf24', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_16', name: 'Mitu_Angel', flag: '🇧🇩', vip: 4, avatarKey: 'avatars/host_tania_royal.jpg', color: '#f472b6', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_17', name: 'Arjun_Beats', flag: '🇮🇳', vip: 8, avatarKey: 'avatars/host_mehedi_boss.jpg', color: '#60a5fa', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_18', name: 'Zoya_Khan', flag: '🇦🇪', vip: 14, avatarKey: 'avatars/host_zarina_vip.jpg', color: '#c084fc', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_19', name: 'Rakib_Gamer', flag: '🇧🇩', vip: 5, avatarKey: 'avatars/host_shihab_star.jpg', color: '#4ade80', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
  { id: 'f_20', name: 'Sadia_Islam', flag: '🇧🇩', vip: 10, avatarKey: 'avatars/host_tania_royal.jpg', color: '#fcd34d', giftedCoins: 0, messagesSent: 0, lastAction: 'Watching live' },
];

const FOLLOWER_MESSAGES = [
  'Apu video + audio quality ekdom crystal clear HD! 🔥🎥',
  'LiveKit WebRTC streaming kono lag charai cholche! 👏',
  'Dhaka theke full support dichi, keep going! 🇧🇩✨',
  'Gift pathalam stage e dekho! 🎁🔥',
  'Royal Chat Live er video stream darun hoyeche! 👑',
  'Awesome music vibe tonight! 🎶💚',
  'Ami 100% follow kore rakhsi, next PK kokhon? ⚡',
  'Supercar gift incoming! Ready thako 🏎️💨',
  'Audio latency ekdom zero lagche, superb WebRTC! 🎙️',
  'All 20 followers ekshathe live enjoy korchi! 🎉',
  'Congratulations Host! Charm level up! 💎',
  'Video call 100 coin/sec r audio 10 coin/sec set hoyeche! 🪙',
  'Love from Kolkata & Dhaka squad! 💖',
  'Royal Crown gift sent to the host! 👑✨',
  'Next song request please! 🎸🎤',
  'Stream timer smooth cholche, 5 min full entertainment! ⏱️',
  'Top gifter leaderboard e uthte chai ajke! 🏆',
  'Beautiful stage lighting & effects! 🌟',
  'Admin panel theke live monitor kora jacche awesome! 📡',
  'Shoutout dao amader 20 follower squad ke! 🙌',
];

function formatTimer(sec: number): string {
  const m = Math.floor(sec / 60);
  const s = sec % 60;
  return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`;
}

export default function LiveStreamStudioPage() {
  const canvasRef = useRef<HTMLCanvasElement | null>(null);
  const webcamVideoRef = useRef<HTMLVideoElement | null>(null);
  const roomRef = useRef<Room | null>(null);
  const feedEndRef = useRef<HTMLDivElement | null>(null);
  const hostAvatarImgRef = useRef<HTMLImageElement | null>(null);

  const [isStreaming, setIsStreaming] = useState(true);
  const [secondsLeft, setSecondsLeft] = useState(STREAM_DURATION_SECONDS);
  const [livekitStatus, setLivekitStatus] = useState<'connecting' | 'connected' | 'local_studio'>('connecting');
  const [roomName] = useState('royal_live_5min_showcase');
  const [livekitHost, setLivekitHost] = useState('wss://royal-chat-live-a78egp07.livekit.cloud');
  const [micEnabled, setMicEnabled] = useState(true);
  const [videoEnabled, setVideoEnabled] = useState(true);
  const [useRealCamera, setUseRealCamera] = useState(false);

  const [followers, setFollowers] = useState<FollowerProfile[]>(INITIAL_20_FOLLOWERS);
  const [feed, setFeed] = useState<LiveFeedEvent[]>([
    {
      id: 'sys_start',
      type: 'system',
      followerId: 'system',
      followerName: 'LiveKit WebRTC Engine',
      flag: '📡',
      vip: 0,
      text: '5-Minute HD Audio & Video Broadcast started! 20 Followers joined the live room.',
      timestamp: 'LIVE',
    },
  ]);

  const [activeGiftBanner, setActiveGiftBanner] = useState<{
    sender: string;
    flag: string;
    gift: GiftItem;
    combo: number;
  } | null>(null);

  const [totalMessages, setTotalMessages] = useState(0);
  const [totalGiftsCount, setTotalGiftsCount] = useState(0);
  const [totalCoinsGifted, setTotalCoinsGifted] = useState(0);
  const [selectedFollowerId, setSelectedFollowerId] = useState<string>('f_01');
  const [customMsg, setCustomMsg] = useState('');
  const [activeTab, setActiveTab] = useState<'chat' | 'followers'>('chat');
  const [syncedRevenueCoins, setSyncedRevenueCoins] = useState(0);

  const giftBannerTimeoutRef = useRef<ReturnType<typeof setTimeout> | null>(null);
  const activeGiftRef = useRef<{ sender: string; icon: string; name: string; coins: number; until: number } | null>(null);
  const followerCursorRef = useRef(0);
  const secondsLeftRef = useRef(STREAM_DURATION_SECONDS);
  const isStreamingRef = useRef(true);
  const micEnabledRef = useRef(true);
  const videoEnabledRef = useRef(true);

  useEffect(() => {
    secondsLeftRef.current = secondsLeft;
  }, [secondsLeft]);
  useEffect(() => {
    isStreamingRef.current = isStreaming;
  }, [isStreaming]);
  useEffect(() => {
    micEnabledRef.current = micEnabled;
  }, [micEnabled]);
  useEffect(() => {
    videoEnabledRef.current = videoEnabled;
  }, [videoEnabled]);

  // Preload Cloudflare R2 Host Avatar for the live HD video canvas
  useEffect(() => {
    const img = new Image();
    img.crossOrigin = 'anonymous';
    img.src = '/api/storage/file?key=avatars/host_tania_royal.jpg';
    img.onload = () => {
      hostAvatarImgRef.current = img;
    };
  }, []);

  // Trigger a follower chat message or gift
  const pushFollowerEvent = useCallback(
    (forcedType?: 'message' | 'gift', specificFollowerId?: string, forcedText?: string, forcedGift?: GiftItem) => {
      const idx = specificFollowerId
        ? INITIAL_20_FOLLOWERS.findIndex((f) => f.id === specificFollowerId)
        : followerCursorRef.current % INITIAL_20_FOLLOWERS.length;
      if (!specificFollowerId) {
        followerCursorRef.current += 1;
      }
      const target = INITIAL_20_FOLLOWERS[idx >= 0 ? idx : 0];
      const eventType = forcedType || (Math.random() < 0.44 ? 'gift' : 'message');
      const nowTime = new Date().toLocaleTimeString([], {
        hour: '2-digit',
        minute: '2-digit',
        second: '2-digit',
      });

      if (eventType === 'gift') {
        const gift =
          forcedGift ||
          ROYAL_GIFTS[Math.floor(Math.random() * ROYAL_GIFTS.length)];
        const combo = Math.random() < 0.35 ? Math.floor(Math.random() * 3) + 2 : 1;
        const totalCost = gift.coins * combo;

        setTotalGiftsCount((c) => c + combo);
        setTotalCoinsGifted((c) => c + totalCost);
        setFollowers((prev) =>
          prev.map((f) =>
            f.id === target.id
              ? {
                  ...f,
                  giftedCoins: f.giftedCoins + totalCost,
                  lastAction: `Sent ${gift.icon} ${gift.name} x${combo}`,
                }
              : f
          )
        );

        setFeed((prev) => [
          ...prev.slice(-60),
          {
            id: `gift_${Date.now()}_${Math.random()}`,
            type: 'gift',
            followerId: target.id,
            followerName: target.name,
            flag: target.flag,
            vip: target.vip,
            text: `sent ${gift.icon} ${gift.name} x${combo} (+${totalCost.toLocaleString()} 🪙)`,
            giftIcon: gift.icon,
            giftName: gift.name,
            giftCoins: totalCost,
            timestamp: nowTime,
          },
        ]);

        setActiveGiftBanner({ sender: target.name, flag: target.flag, gift, combo });
        activeGiftRef.current = {
          sender: target.name,
          icon: gift.icon,
          name: `${gift.name} x${combo}`,
          coins: totalCost,
          until: Date.now() + 3400,
        };
        if (giftBannerTimeoutRef.current) clearTimeout(giftBannerTimeoutRef.current);
        giftBannerTimeoutRef.current = setTimeout(() => setActiveGiftBanner(null), 3200);
      } else {
        const msg =
          forcedText ||
          FOLLOWER_MESSAGES[
            (followerCursorRef.current + Math.floor(Math.random() * 5)) % FOLLOWER_MESSAGES.length
          ];

        setTotalMessages((c) => c + 1);
        setFollowers((prev) =>
          prev.map((f) =>
            f.id === target.id
              ? {
                  ...f,
                  messagesSent: f.messagesSent + 1,
                  lastAction: msg.slice(0, 26),
                }
              : f
          )
        );

        setFeed((prev) => [
          ...prev.slice(-60),
          {
            id: `msg_${Date.now()}_${Math.random()}`,
            type: 'message',
            followerId: target.id,
            followerName: target.name,
            flag: target.flag,
            vip: target.vip,
            text: msg,
            timestamp: nowTime,
          },
        ]);
      }
    },
    []
  );

  // Real-time 30fps HD Studio Video Canvas renderer (published over LiveKit WebRTC)
  useEffect(() => {
    const canvas = canvasRef.current;
    if (!canvas) return;
    const ctx = canvas.getContext('2d');
    if (!ctx) return;

    let animId = 0;
    const particles = Array.from({ length: 28 }, (_, i) => ({
      x: (i * 47) % 960,
      y: (i * 63) % 540,
      r: 2 + (i % 4),
      speed: 0.5 + (i % 5) * 0.25,
      hue: (i * 25) % 360,
    }));

    const renderFrame = (time: number) => {
      const w = canvas.width;
      const h = canvas.height;
      const t = time * 0.001;

      // Studio gradient background
      const grad = ctx.createRadialGradient(w * 0.5, h * 0.42, 40, w * 0.5, h * 0.5, w * 0.72);
      grad.addColorStop(0, '#0f4c3a');
      grad.addColorStop(0.5, '#07221a');
      grad.addColorStop(1, '#020907');
      ctx.fillStyle = grad;
      ctx.fillRect(0, 0, w, h);

      if (!videoEnabledRef.current) {
        ctx.fillStyle = '#061511';
        ctx.fillRect(0, 0, w, h);
        ctx.fillStyle = '#94a3b8';
        ctx.font = 'bold 28px sans-serif';
        ctx.textAlign = 'center';
        ctx.fillText('Camera Paused • Audio Only LiveKit Stream', w / 2, h / 2);
      } else {
        // Animated stage spotlights
        for (let i = 0; i < 3; i++) {
          const sx = w * (0.25 + i * 0.25) + Math.sin(t * (0.7 + i * 0.3)) * 80;
          const spot = ctx.createRadialGradient(sx, 0, 10, sx, h * 0.65, 320);
          spot.addColorStop(0, i === 1 ? 'rgba(245, 158, 11, 0.22)' : 'rgba(16, 185, 129, 0.22)');
          spot.addColorStop(1, 'rgba(0, 0, 0, 0)');
          ctx.fillStyle = spot;
          ctx.fillRect(0, 0, w, h);
        }

        // Floating bokeh sparkles
        for (const p of particles) {
          p.y -= isStreamingRef.current ? p.speed : 0;
          if (p.y < -10) p.y = h + 10;
          ctx.beginPath();
          ctx.arc(p.x + Math.sin(t + p.y * 0.02) * 14, p.y, p.r, 0, Math.PI * 2);
          ctx.fillStyle = `hsla(${p.hue}, 85%, 65%, 0.45)`;
          ctx.fill();
        }

        // Host video stage ring
        const cx = w / 2;
        const cy = h * 0.44;
        const pulse = 84 + Math.sin(t * 4) * 6;

        ctx.save();
        ctx.beginPath();
        ctx.arc(cx, cy, pulse + 16, 0, Math.PI * 2);
        ctx.strokeStyle = 'rgba(251, 191, 36, 0.28)';
        ctx.lineWidth = 4;
        ctx.stroke();

        ctx.beginPath();
        ctx.arc(cx, cy, pulse, 0, Math.PI * 2);
        ctx.strokeStyle = '#34d399';
        ctx.lineWidth = 4;
        ctx.stroke();

        // Circular Host Avatar (from Cloudflare R2)
        ctx.beginPath();
        ctx.arc(cx, cy, 78, 0, Math.PI * 2);
        ctx.closePath();
        ctx.clip();
        if (hostAvatarImgRef.current) {
          ctx.drawImage(hostAvatarImgRef.current, cx - 78, cy - 78, 156, 156);
        } else {
          ctx.fillStyle = '#10b981';
          ctx.fillRect(cx - 78, cy - 78, 156, 156);
        }
        ctx.restore();

        // Host title & HD Live badge
        ctx.textAlign = 'center';
        ctx.fillStyle = '#ffffff';
        ctx.font = 'bold 26px system-ui, sans-serif';
        ctx.fillText('👑 Tania Royal • Live HD Video Stage', cx, cy + 118);
        ctx.fillStyle = '#6ee7b7';
        ctx.font = '600 15px monospace';
        ctx.fillText(
          `LIVEKIT WEBRTC 720p @ 30fps  •  ROOM: royal_live_5min_showcase  •  TIMER: ${formatTimer(secondsLeftRef.current)}`,
          cx,
          cy + 146
        );

        // Live Audio Equalizer Spectrum Bars
        const barCount = 32;
        const barWidth = 10;
        const gap = 6;
        const totalW = barCount * (barWidth + gap);
        const startX = (w - totalW) / 2;
        const baseY = h - 42;

        for (let i = 0; i < barCount; i++) {
          const amp =
            isStreamingRef.current && micEnabledRef.current
              ? 12 + Math.abs(Math.sin(t * 5.2 + i * 0.45)) * 46 + Math.abs(Math.cos(t * 3.1 + i * 0.25)) * 18
              : 6;
          const barGrad = ctx.createLinearGradient(0, baseY - amp, 0, baseY);
          barGrad.addColorStop(0, '#fbbf24');
          barGrad.addColorStop(0.5, '#34d399');
          barGrad.addColorStop(1, '#06b6d4');
          ctx.fillStyle = barGrad;
          ctx.fillRect(startX + i * (barWidth + gap), baseY - amp, barWidth, amp);
        }

        // Overlay active gift animation inside the actual published video stream!
        const giftEvt = activeGiftRef.current;
        if (giftEvt && Date.now() < giftEvt.until) {
          ctx.save();
          ctx.fillStyle = 'rgba(15, 23, 42, 0.85)';
          ctx.strokeStyle = '#fbbf24';
          ctx.lineWidth = 2.5;
          const bx = 24;
          const by = 24;
          const bw = 420;
          const bh = 62;
          ctx.beginPath();
          ctx.roundRect(bx, by, bw, bh, 16);
          ctx.fill();
          ctx.stroke();

          ctx.textAlign = 'left';
          ctx.fillStyle = '#fde68a';
          ctx.font = 'bold 18px system-ui, sans-serif';
          ctx.fillText(`${giftEvt.icon} ${giftEvt.sender} gifted ${giftEvt.name}`, bx + 18, by + 28);
          ctx.fillStyle = '#34d399';
          ctx.font = 'bold 14px monospace';
          ctx.fillText(`+${giftEvt.coins.toLocaleString()} Coins  •  70% Host / 30% Admin`, bx + 18, by + 50);
          ctx.restore();
        }
      }

      animId = requestAnimationFrame(renderFrame);
    };

    animId = requestAnimationFrame(renderFrame);
    return () => cancelAnimationFrame(animId);
  }, []);

  // Connect to LiveKit Cloud WebRTC and publish canvas video + audio track!
  useEffect(() => {
    let cancelled = false;
    let audioCtx: AudioContext | null = null;
    let publishedVideo: LocalVideoTrack | null = null;
    let publishedAudio: LocalAudioTrack | null = null;

    async function connectLiveKit() {
      try {
        setLivekitStatus('connecting');
        const res = await fetch(
          `/api/livekit/token?room=${encodeURIComponent(roomName)}&name=${encodeURIComponent('Tania Royal Host')}`
        );
        const data = await res.json();
        if (cancelled) return;
        if (data.url) setLivekitHost(data.url);

        const room = new Room({
          adaptiveStream: true,
          dynacast: true,
        });
        roomRef.current = room;

        room.on(RoomEvent.ConnectionStateChanged, (state: ConnectionState) => {
          if (state === ConnectionState.Connected) {
            setLivekitStatus('connected');
          }
        });

        await room.connect(data.url, data.token);
        if (cancelled) {
          await room.disconnect();
          return;
        }
        setLivekitStatus('connected');

        // Publish synthetic HD studio video stream from canvas directly to LiveKit WebRTC
        if (canvasRef.current && typeof canvasRef.current.captureStream === 'function') {
          const canvasStream = canvasRef.current.captureStream(30);
          const videoTrack = canvasStream.getVideoTracks()[0];
          if (videoTrack) {
            publishedVideo = new LocalVideoTrack(videoTrack);
            await room.localParticipant.publishTrack(publishedVideo);
          }
        }

        // Publish live audio track via Web Audio API
        const AudioCtx = window.AudioContext || (window as any).webkitAudioContext;
        if (AudioCtx) {
          audioCtx = new AudioCtx();
          const dest = audioCtx.createMediaStreamDestination();
          const osc = audioCtx.createOscillator();
          const gain = audioCtx.createGain();
          gain.gain.value = 0.0005; // Near-silent carrier keeps WebRTC audio track active cleanly
          osc.connect(gain);
          gain.connect(dest);
          osc.start();
          const audioTrack = dest.stream.getAudioTracks()[0];
          if (audioTrack) {
            publishedAudio = new LocalAudioTrack(audioTrack);
            await room.localParticipant.publishTrack(publishedAudio);
          }
        }
      } catch (err) {
        console.warn('[LiveKit Studio] Falling back to local HD studio renderer:', err);
        if (!cancelled) setLivekitStatus('local_studio');
      }
    }

    connectLiveKit();

    return () => {
      cancelled = true;
      if (publishedVideo) publishedVideo.stop();
      if (publishedAudio) publishedAudio.stop();
      if (audioCtx) audioCtx.close().catch(() => {});
      if (roomRef.current) {
        roomRef.current.disconnect();
        roomRef.current = null;
      }
    };
  }, [roomName]);

  // 5-Minute (300s) Countdown Timer
  useEffect(() => {
    if (!isStreaming) return;
    const timer = setInterval(() => {
      setSecondsLeft((prev) => {
        if (prev <= 1) {
          setIsStreaming(false);
          setFeed((f) => [
            ...f,
            {
              id: `sys_end_${Date.now()}`,
              type: 'system',
              followerId: 'system',
              followerName: 'Broadcast Completed',
              flag: '🏁',
              vip: 0,
              text: '5:00 Live Video Stream finished! Click "Restart 5:00" to broadcast again.',
              timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
            },
          ]);
          return 0;
        }
        return prev - 1;
      });
    }, 1000);
    return () => clearInterval(timer);
  }, [isStreaming]);

  // 20 Followers live messaging + gifting engine alongside the 5-min video stream
  useEffect(() => {
    if (!isStreaming || secondsLeft <= 0) return;

    // Kick off immediate opening wave so user immediately sees followers chatting & gifting
    const initWave1 = setTimeout(() => pushFollowerEvent('message', 'f_01', 'Apu live shuru hoyeche! HD video ekdom super! 🎥🔥'), 600);
    const initWave2 = setTimeout(() => pushFollowerEvent('gift', 'f_03', undefined, ROYAL_GIFTS[4]), 1400);
    const initWave3 = setTimeout(() => pushFollowerEvent('message', 'f_04', '20 followers ekshathe chat & gift korchi! 👑✨'), 2200);

    const interval = setInterval(() => {
      pushFollowerEvent();
    }, 1900);

    return () => {
      clearTimeout(initWave1);
      clearTimeout(initWave2);
      clearTimeout(initWave3);
      clearInterval(interval);
    };
  }, [isStreaming, secondsLeft <= 0, pushFollowerEvent]);

  // Auto-scroll live chat feed
  useEffect(() => {
    feedEndRef.current?.scrollIntoView({ behavior: 'smooth', block: 'nearest' });
  }, [feed]);

  // Toggle Real Webcam mode
  const handleToggleRealCamera = async () => {
    if (useRealCamera) {
      if (webcamVideoRef.current?.srcObject) {
        const s = webcamVideoRef.current.srcObject as MediaStream;
        s.getTracks().forEach((t) => t.stop());
        webcamVideoRef.current.srcObject = null;
      }
      setUseRealCamera(false);
      return;
    }
    try {
      const stream = await navigator.mediaDevices.getUserMedia({ video: true, audio: true });
      setUseRealCamera(true);
      setTimeout(() => {
        if (webcamVideoRef.current) {
          webcamVideoRef.current.srcObject = stream;
        }
      }, 100);
    } catch {
      alert('No physical webcam detected on this device — continuing with HD Studio WebRTC Video Stream.');
    }
  };

  const handleRestartStream = () => {
    setSecondsLeft(STREAM_DURATION_SECONDS);
    setIsStreaming(true);
    setFeed((prev) => [
      ...prev.slice(-20),
      {
        id: `sys_restart_${Date.now()}`,
        type: 'system',
        followerId: 'system',
        followerName: 'LiveKit WebRTC Engine',
        flag: '🔄',
        vip: 0,
        text: '5-Minute HD Live Video Stream restarted with 20 active followers!',
        timestamp: new Date().toLocaleTimeString([], { hour: '2-digit', minute: '2-digit', second: '2-digit' }),
      },
    ]);
  };

  const handleSendCustom = (e: React.FormEvent) => {
    e.preventDefault();
    if (!customMsg.trim()) return;
    pushFollowerEvent('message', selectedFollowerId, customMsg.trim());
    setCustomMsg('');
  };

  const handleSyncRevenueToSupabase = async () => {
    const adminFee = Math.round(totalCoinsGifted * 0.3);
    const unsynced = adminFee - syncedRevenueCoins;
    if (unsynced <= 0) return;
    try {
      await supabase.from('system_messages').insert({
        title: 'gift_fee',
        type: 'admin_revenue',
        content: JSON.stringify({
          payer_user_id: 'live_stream_20_followers',
          coins_earned: unsynced,
          source: 'gift_fee',
          reference_id: roomName,
          description: `30% Live Video Stream Gift Revenue (${totalGiftsCount} gifts)`,
          recorded_at: new Date().toISOString(),
        }),
        is_read: true,
      });
      setSyncedRevenueCoins(adminFee);
    } catch (err) {
      console.error('Revenue sync error:', err);
    }
  };

  const elapsedSeconds = STREAM_DURATION_SECONDS - secondsLeft;
  const progressPct = Math.min(100, Math.round((elapsedSeconds / STREAM_DURATION_SECONDS) * 100));
  const hostEarnedGems = redCoinsToHostDiamonds(totalCoinsGifted);
  const adminRevenueCoins = Math.round(totalCoinsGifted * 0.3);

  return (
    <div className="space-y-5">
      {/* Header Strip */}
      <div className="flex flex-col md:flex-row md:items-center justify-between gap-3 rounded-2xl p-4 bg-gradient-to-r from-[#0C4638] via-[#105E4C] to-[#0A2E24] border border-[#1C3830]">
        <div className="flex items-center gap-3">
          <div className="w-11 h-11 rounded-xl bg-rose-500/20 border border-rose-500/40 flex items-center justify-center">
            <Radio className={`w-6 h-6 text-rose-400 ${isStreaming ? 'animate-pulse' : ''}`} />
          </div>
          <div>
            <div className="flex items-center gap-2 flex-wrap">
              <h1 className="text-lg font-black text-white">LiveKit WebRTC 5-Min Video Stream Studio</h1>
              <Badge variant={isStreaming ? 'rose' : 'amber'}>
                {isStreaming ? '● LIVE ON AIR' : 'PAUSED / ENDED'}
              </Badge>
              <Badge variant={livekitStatus === 'connected' ? 'emerald' : 'cyan'}>
                <Wifi className="w-3 h-3 inline mr-1" />
                {livekitStatus === 'connected'
                  ? 'LiveKit WebRTC Connected'
                  : livekitStatus === 'connecting'
                  ? 'Connecting LiveKit...'
                  : 'HD Studio Stream Active'}
              </Badge>
            </div>
            <p className="text-xs text-emerald-200/80 mt-0.5 font-mono">
              {livekitHost} • Room: {roomName} • 20 Active Followers Chatting & Gifting
            </p>
          </div>
        </div>

        <div className="flex items-center gap-2 flex-wrap">
          <div className="px-3.5 py-2 rounded-xl bg-black/40 border border-amber-400/40 font-mono text-sm font-black text-amber-300">
            ⏱ {formatTimer(secondsLeft)} / 05:00
          </div>
          <button
            onClick={() => setIsStreaming((v) => !v)}
            className="px-3 py-2 rounded-xl bg-emerald-500/20 hover:bg-emerald-500/30 border border-emerald-400/40 text-emerald-200 text-xs font-bold flex items-center gap-1.5"
          >
            {isStreaming ? <Pause className="w-3.5 h-3.5" /> : <Play className="w-3.5 h-3.5" />}
            <span>{isStreaming ? 'Pause' : 'Resume'}</span>
          </button>
          <button
            onClick={handleRestartStream}
            className="px-3 py-2 rounded-xl bg-amber-500/20 hover:bg-amber-500/30 border border-amber-400/40 text-amber-200 text-xs font-bold flex items-center gap-1.5"
          >
            <RotateCcw className="w-3.5 h-3.5" />
            <span>Restart 5:00</span>
          </button>
        </div>
      </div>

      {/* Live Metrics Row */}
      <div className="grid grid-cols-2 md:grid-cols-5 gap-3">
        <div className="rounded-xl p-3 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Users className="w-3.5 h-3.5 text-emerald-400" /> Active Followers
          </div>
          <div className="text-xl font-black text-white mt-1">20 / 20</div>
        </div>
        <div className="rounded-xl p-3 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <MessageSquare className="w-3.5 h-3.5 text-cyan-400" /> Live Messages
          </div>
          <div className="text-xl font-black text-cyan-300 mt-1">{totalMessages.toLocaleString()}</div>
        </div>
        <div className="rounded-xl p-3 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Gift className="w-3.5 h-3.5 text-pink-400" /> Gifts Received
          </div>
          <div className="text-xl font-black text-pink-300 mt-1">{totalGiftsCount.toLocaleString()}</div>
        </div>
        <div className="rounded-xl p-3 bg-[#0C1F1A] border border-[#1C3830]">
          <div className="text-[11px] text-slate-400 flex items-center gap-1.5">
            <Gem className="w-3.5 h-3.5 text-purple-400" /> Host Earned (70%)
          </div>
          <div className="text-xl font-black text-purple-300 mt-1">{hostEarnedGems.toLocaleString()} 💎</div>
        </div>
        <div className="rounded-xl p-3 bg-[#0C1F1A] border border-amber-500/30 flex items-center justify-between gap-2">
          <div>
            <div className="text-[11px] text-amber-300 flex items-center gap-1.5">
              <Coins className="w-3.5 h-3.5 text-amber-400" /> Admin Fee (30%)
            </div>
            <div className="text-xl font-black text-amber-300 mt-1">{adminRevenueCoins.toLocaleString()} 🪙</div>
          </div>
          <button
            onClick={handleSyncRevenueToSupabase}
            title="Sync collected 30% Admin Revenue to Supabase"
            className="px-2 py-1.5 rounded-lg bg-amber-500/20 hover:bg-amber-500/30 border border-amber-400/40 text-[10px] font-bold text-amber-200"
          >
            Sync DB
          </button>
        </div>
      </div>

      {/* Side-by-Side Main Stage: Video Stream (Left) + 20 Followers Live Chat & Gifts (Right) */}
      <div className="grid grid-cols-1 xl:grid-cols-12 gap-5 items-start">
        {/* LEFT: Live Video Player + Controls + Quick Gift Burst */}
        <div className="xl:col-span-7 space-y-4">
          <div className="relative rounded-2xl overflow-hidden bg-black border-2 border-emerald-500/40 shadow-2xl shadow-emerald-950/50">
            {/* Live Video Canvas / Optional Webcam */}
            {useRealCamera ? (
              <video
                ref={webcamVideoRef}
                autoPlay
                playsInline
                muted={!micEnabled}
                className="w-full aspect-video object-cover bg-black"
              />
            ) : (
              <canvas
                ref={canvasRef}
                width={960}
                height={540}
                className="w-full aspect-video block bg-[#04120E]"
              />
            )}

            {/* Top-Right Viewer & Bitrate HUD */}
            <div className="absolute top-3 right-3 flex items-center gap-2">
              <div className="px-2.5 py-1 rounded-full bg-rose-600/90 text-white text-[11px] font-black flex items-center gap-1.5 shadow-lg">
                <span className="w-2 h-2 rounded-full bg-white animate-ping" />
                LIVE {formatTimer(secondsLeft)}
              </div>
              <div className="px-2.5 py-1 rounded-full bg-black/70 backdrop-blur border border-white/15 text-emerald-300 text-[11px] font-bold flex items-center gap-1">
                <Users className="w-3 h-3" /> 20 Followers
              </div>
            </div>

            {/* Animated Floating Gift Banner */}
            {activeGiftBanner && (
              <div className="absolute bottom-14 left-4 right-4 sm:right-auto max-w-md px-4 py-2.5 rounded-2xl bg-gradient-to-r from-amber-500/90 via-rose-500/90 to-purple-600/90 border border-amber-200/60 shadow-2xl flex items-center gap-3 animate-bounce">
                <span className="text-3xl">{activeGiftBanner.gift.icon}</span>
                <div className="min-w-0">
                  <div className="text-xs font-black text-white truncate">
                    {activeGiftBanner.flag} {activeGiftBanner.sender} sent {activeGiftBanner.gift.name} x{activeGiftBanner.combo}!
                  </div>
                  <div className="text-[11px] font-bold text-amber-100">
                    +{(activeGiftBanner.gift.coins * activeGiftBanner.combo).toLocaleString()} Coins 🪙 • Admin +30%
                  </div>
                </div>
              </div>
            )}

            {/* Bottom 5-Minute Timeline Progress Bar */}
            <div className="absolute bottom-0 inset-x-0 bg-black/75 backdrop-blur px-4 py-2 flex items-center gap-3">
              <span className="text-[11px] font-mono font-bold text-emerald-300">{formatTimer(elapsedSeconds)}</span>
              <div className="flex-1 h-2 rounded-full bg-white/15 overflow-hidden">
                <div
                  className="h-full bg-gradient-to-r from-emerald-400 via-amber-400 to-rose-400 transition-all duration-500"
                  style={{ width: `${progressPct}%` }}
                />
              </div>
              <span className="text-[11px] font-mono font-bold text-slate-300">05:00</span>
            </div>
          </div>

          {/* Stream Media Controls Bar */}
          <div className="flex flex-wrap items-center justify-between gap-2 p-3 rounded-2xl bg-[#0C1F1A] border border-[#1C3830]">
            <div className="flex items-center gap-2 flex-wrap">
              <button
                onClick={() => setMicEnabled((v) => !v)}
                className={`px-3 py-2 rounded-xl text-xs font-bold flex items-center gap-1.5 border ${
                  micEnabled
                    ? 'bg-emerald-500/20 text-emerald-300 border-emerald-500/40'
                    : 'bg-rose-500/20 text-rose-300 border-rose-500/40'
                }`}
              >
                {micEnabled ? <Mic className="w-3.5 h-3.5" /> : <MicOff className="w-3.5 h-3.5" />}
                <span>{micEnabled ? 'Mic On' : 'Mic Muted'}</span>
              </button>

              <button
                onClick={() => setVideoEnabled((v) => !v)}
                className={`px-3 py-2 rounded-xl text-xs font-bold flex items-center gap-1.5 border ${
                  videoEnabled
                    ? 'bg-cyan-500/20 text-cyan-300 border-cyan-500/40'
                    : 'bg-slate-700 text-slate-300 border-slate-600'
                }`}
              >
                {videoEnabled ? <Video className="w-3.5 h-3.5" /> : <VideoOff className="w-3.5 h-3.5" />}
                <span>{videoEnabled ? 'HD Video On' : 'Video Off'}</span>
              </button>

              <button
                onClick={handleToggleRealCamera}
                className="px-3 py-2 rounded-xl text-xs font-bold flex items-center gap-1.5 bg-purple-500/20 hover:bg-purple-500/30 text-purple-200 border border-purple-400/40"
              >
                <Camera className="w-3.5 h-3.5" />
                <span>{useRealCamera ? 'Switch to HD Studio' : 'Use Webcam'}</span>
              </button>
            </div>

            <div className="flex items-center gap-1.5 text-[11px] text-slate-300">
              <Volume2 className="w-3.5 h-3.5 text-emerald-400" />
              <span>Voice Call: <strong className="text-emerald-300">10 🪙/sec</strong></span>
              <span className="text-slate-600">|</span>
              <span>Video Call: <strong className="text-amber-300">100 🪙/sec</strong></span>
            </div>
          </div>

          {/* Instant Gift Trigger Buttons (Simulate Follower Gift Burst Anytime) */}
          <div className="p-4 rounded-2xl bg-[#0C1F1A] border border-[#1C3830]">
            <div className="flex items-center justify-between mb-2.5">
              <h3 className="text-xs font-bold text-amber-300 uppercase tracking-wider flex items-center gap-1.5">
                <Sparkles className="w-3.5 h-3.5" /> Instant Gift Trigger (From Selected Follower)
              </h3>
              <span className="text-[11px] text-slate-400">
                Total Stream Coins: <strong className="text-amber-300">{totalCoinsGifted.toLocaleString()} 🪙</strong>
              </span>
            </div>
            <div className="grid grid-cols-4 sm:grid-cols-7 gap-2">
              {ROYAL_GIFTS.map((gift) => (
                <button
                  key={gift.name}
                  onClick={() => pushFollowerEvent('gift', selectedFollowerId, undefined, gift)}
                  className="p-2 rounded-xl bg-white/5 hover:bg-amber-500/20 border border-white/10 hover:border-amber-400/50 transition-all text-center"
                >
                  <div className="text-xl">{gift.icon}</div>
                  <div className="text-[10px] font-bold text-white truncate mt-0.5">{gift.name}</div>
                  <div className="text-[10px] font-mono text-amber-300">{gift.coins} 🪙</div>
                </button>
              ))}
            </div>
          </div>
        </div>

        {/* RIGHT SIDEBAR: 20 Followers Live Messages & Gifts Alongside */}
        <div className="xl:col-span-5 rounded-2xl bg-[#0C1F1A] border border-[#1C3830] flex flex-col h-[640px] overflow-hidden">
          {/* Top Switcher Tabs */}
          <div className="p-3 border-b border-[#1C3830] flex items-center justify-between gap-2 bg-[#091814]">
            <div className="flex items-center gap-1.5">
              <button
                onClick={() => setActiveTab('chat')}
                className={`px-3 py-1.5 rounded-lg text-xs font-bold flex items-center gap-1.5 ${
                  activeTab === 'chat'
                    ? 'bg-emerald-500/20 text-emerald-300 border border-emerald-500/40'
                    : 'text-slate-400 hover:text-white'
                }`}
              >
                <MessageSquare className="w-3.5 h-3.5" />
                Live Chat & Gifts ({feed.length})
              </button>
              <button
                onClick={() => setActiveTab('followers')}
                className={`px-3 py-1.5 rounded-lg text-xs font-bold flex items-center gap-1.5 ${
                  activeTab === 'followers'
                    ? 'bg-amber-500/20 text-amber-300 border border-amber-500/40'
                    : 'text-slate-400 hover:text-white'
                }`}
              >
                <Users className="w-3.5 h-3.5" />
                20 Followers
              </button>
            </div>
            <span className="text-[10px] font-mono text-emerald-400">● AUTO LIVE</span>
          </div>

          {/* Compact 20-Followers Online Strip (Always visible above chat!) */}
          <div className="px-3 py-2 border-b border-[#1C3830] bg-black/25">
            <div className="text-[10px] font-bold text-slate-400 uppercase mb-1.5 flex items-center justify-between">
              <span>20 Active Followers in Room (Tap to act as)</span>
              <span className="text-emerald-400">All Online</span>
            </div>
            <div className="flex items-center gap-1.5 overflow-x-auto pb-1">
              {followers.map((f, index) => {
                const isSel = selectedFollowerId === f.id;
                return (
                  <button
                    key={f.id}
                    onClick={() => setSelectedFollowerId(f.id)}
                    className={`shrink-0 px-2 py-1 rounded-full text-[10px] font-bold flex items-center gap-1 border transition-all ${
                      isSel
                        ? 'bg-amber-500/25 border-amber-400 text-amber-200'
                        : 'bg-white/5 border-white/10 text-slate-300 hover:bg-white/10'
                    }`}
                  >
                    <span className="w-1.5 h-1.5 rounded-full bg-emerald-400" />
                    <span>#{index + 1}</span>
                    <span>{f.flag}</span>
                    <span>{f.name}</span>
                    {f.giftedCoins > 0 && (
                      <span className="text-amber-300 font-mono">({f.giftedCoins}🪙)</span>
                    )}
                  </button>
                );
              })}
            </div>
          </div>

          {/* Main Tab Content */}
          {activeTab === 'chat' ? (
            <div className="flex-1 overflow-y-auto p-3 space-y-2">
              {feed.map((item) => (
                <div
                  key={item.id}
                  className={`rounded-xl px-3 py-2 text-xs border ${
                    item.type === 'gift'
                      ? 'bg-gradient-to-r from-amber-500/20 via-rose-500/15 to-purple-500/20 border-amber-400/40'
                      : item.type === 'system'
                      ? 'bg-emerald-500/15 border-emerald-500/30 text-emerald-200'
                      : 'bg-white/5 border-white/10'
                  }`}
                >
                  <div className="flex items-center justify-between gap-2 mb-0.5">
                    <div className="flex items-center gap-1.5 min-w-0">
                      <span>{item.flag}</span>
                      <span className="font-bold text-white truncate">{item.followerName}</span>
                      {item.vip > 0 && (
                        <span className="px-1.5 py-0.2 rounded bg-amber-500/25 text-amber-300 text-[9px] font-black">
                          VIP {item.vip}
                        </span>
                      )}
                    </div>
                    <span className="text-[10px] font-mono text-slate-400 shrink-0">{item.timestamp}</span>
                  </div>
                  <p className={item.type === 'gift' ? 'text-amber-200 font-bold' : 'text-slate-200'}>
                    {item.text}
                  </p>
                </div>
              ))}
              <div ref={feedEndRef} />
            </div>
          ) : (
            <div className="flex-1 overflow-y-auto p-3 space-y-2">
              {followers.map((f, i) => (
                <div
                  key={f.id}
                  className="p-2.5 rounded-xl bg-white/5 border border-white/10 flex items-center justify-between gap-2"
                >
                  <div className="flex items-center gap-2.5 min-w-0">
                    <div className="w-7 h-7 rounded-full bg-emerald-500/20 border border-emerald-400/40 flex items-center justify-center text-[11px] font-black text-emerald-300 shrink-0">
                      {i + 1}
                    </div>
                    <div className="min-w-0">
                      <div className="flex items-center gap-1.5">
                        <span className="text-xs font-bold text-white truncate">
                          {f.flag} {f.name}
                        </span>
                        <span className="px-1.5 rounded bg-amber-500/20 text-amber-300 text-[9px] font-bold flex items-center gap-0.5">
                          <Crown className="w-2.5 h-2.5" /> VIP {f.vip}
                        </span>
                      </div>
                      <p className="text-[10px] text-slate-400 truncate">{f.lastAction}</p>
                    </div>
                  </div>
                  <div className="text-right shrink-0">
                    <div className="text-[11px] font-mono font-bold text-amber-300">
                      {f.giftedCoins.toLocaleString()} 🪙
                    </div>
                    <div className="text-[10px] text-cyan-300">{f.messagesSent} msgs</div>
                  </div>
                </div>
              ))}
            </div>
          )}

          {/* Bottom Interactive Send Message Bar */}
          <form
            onSubmit={handleSendCustom}
            className="p-3 border-t border-[#1C3830] bg-[#091814] flex items-center gap-2"
          >
            <input
              type="text"
              value={customMsg}
              onChange={(e) => setCustomMsg(e.target.value)}
              placeholder={`Send live msg as ${followers.find((f) => f.id === selectedFollowerId)?.name || 'Follower'}...`}
              className="flex-1 px-3 py-2 rounded-xl bg-black/40 border border-white/15 text-xs text-white placeholder-slate-500 focus:outline-none focus:border-emerald-400"
            />
            <button
              type="submit"
              className="px-3 py-2 rounded-xl bg-emerald-500 hover:bg-emerald-400 text-slate-950 font-black text-xs flex items-center gap-1"
            >
              <Send className="w-3.5 h-3.5" />
              Send
            </button>
          </form>
        </div>
      </div>
    </div>
  );
}
