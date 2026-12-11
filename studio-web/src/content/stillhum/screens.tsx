import type { ReactNode } from 'react'

/**
 * StillHum UI mockups in HTML/CSS using `em` units so they scale cleanly with DeviceFrame.
 * Nocturnal Acoustic Sanctuary palette: #0F172A deep slate, #1E293B surface, #94A3B8 mist, #38BDF8 moonlit accent.
 */
const NIGHT = '#0B1120'
const SURFACE = '#162033'
const CARD_LIGHT = '#FFFFFF'
const BG_LIGHT = '#F6F8FB'
const INK = '#0F172A'
const MUTED = '#475569'
const SLATE = '#334155'
const SKY = '#38BDF8'
const INDIGO = '#818CF8'
const EMERALD = '#34D399'

const NightCard = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <div className={`rounded-[1em] p-[0.8em] ring-1 ring-white/10 ${className}`} style={{ background: SURFACE }}>
    {children}
  </div>
)

export function MixerScreen() {
  const channels = [
    { name: 'Pink Noise', badge: 'DSP', pct: '74%', color: SKY },
    { name: 'Rain on Roof', badge: 'Field', pct: '58%', color: INDIGO },
    { name: 'Box Fan', badge: 'DSP', pct: '36%', color: EMERALD },
  ]
  return (
    <div className="flex h-full flex-col text-white" style={{ background: NIGHT }}>
      <div className="flex items-center justify-between px-[1.15em] pt-[0.35em] pb-[0.55em]">
        <div>
          <p className="text-[0.64em] font-medium text-white/55">Active soundscape</p>
          <p className="mt-[0.1em] text-[1.65em] leading-none font-bold tracking-[-0.03em]">StillHum</p>
        </div>
        <span className="rounded-full bg-[#38BDF8]/15 px-[0.65em] py-[0.22em] text-[0.6em] font-semibold text-[#7DD3FC]">
          Offline · 0 ads
        </span>
      </div>

      <div className="flex flex-1 flex-col gap-[0.55em] px-[0.9em]">
        <NightCard className="p-[0.9em]">
          <div className="flex items-center justify-between">
            <span className="text-[0.64em] font-semibold tracking-wider text-white/60 uppercase">Deep Rain Mix</span>
            <span className="text-[0.66em] font-semibold text-[#38BDF8] tabular-nums">45:00 fade</span>
          </div>
          <div className="mt-[0.6em] flex h-[2.6em] items-end gap-[0.22em]">
            {[35, 58, 44, 76, 62, 85, 54, 70, 48, 82, 60, 42, 68, 50].map((h, i) => (
              <span
                key={i}
                className="flex-1 rounded-full"
                style={{ height: `${h}%`, background: i % 3 === 0 ? SKY : i % 3 === 1 ? INDIGO : '#475569' }}
              />
            ))}
          </div>
          <p className="mt-[0.5em] text-[0.62em] text-white/60">3 of 6 active channels · Seamless loop</p>
        </NightCard>

        <div className="space-y-[0.45em]">
          {channels.map((ch) => (
            <NightCard key={ch.name} className="p-[0.65em]">
              <div className="flex items-center justify-between text-[0.72em]">
                <span className="font-semibold">{ch.name}</span>
                <span className="flex items-center gap-[0.4em]">
                  <span className="rounded-full bg-white/10 px-[0.45em] py-[0.1em] text-[0.76em] text-white/75">{ch.badge}</span>
                  <span className="font-semibold text-white/80 tabular-nums">{ch.pct}</span>
                </span>
              </div>
              <div className="mt-[0.45em] h-[0.38em] rounded-full bg-white/10">
                <div className="h-full rounded-full" style={{ width: ch.pct, background: ch.color }} />
              </div>
            </NightCard>
          ))}
        </div>

        <span className="mt-auto mb-[0.6em] flex h-[2.6em] items-center justify-center rounded-[0.85em] bg-[#38BDF8] text-[0.78em] font-bold text-[#0B1120]">
          ❚❚ Playing smoothly
        </span>
      </div>
    </div>
  )
}

export function LibraryScreen() {
  const groups = [
    { title: 'Pure Procedural DSP (6)', items: ['White Noise', 'Pink Noise', 'Brown Noise', 'Green Noise', 'Box Fan', 'Womb & Heartbeat'] },
    { title: 'CC0 Field Recordings (19)', items: ['Heavy Rain', 'Ocean Surf', 'Crackling Fire', 'Pine Forest', 'Night Crickets', 'Cabin Drone'] },
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: BG_LIGHT }}>
      <div className="px-[1.15em] pt-[0.3em] pb-[0.5em]">
        <p className="text-[0.66em] font-medium" style={{ color: MUTED }}>
          25 bundled sounds
        </p>
        <p className="mt-[0.1em] text-[1.7em] leading-none font-bold tracking-[-0.03em]" style={{ color: INK }}>
          Sound Library
        </p>
      </div>
      <div className="space-y-[0.6em] px-[0.9em]">
        {groups.map((g) => (
          <div key={g.title} className="rounded-[1em] bg-white p-[0.75em] ring-1 ring-[#0F172A]/6">
            <p className="text-[0.62em] font-semibold tracking-wider uppercase" style={{ color: SLATE }}>
              {g.title}
            </p>
            <div className="mt-[0.5em] grid grid-cols-2 gap-[0.38em]">
              {g.items.map((item, idx) => (
                <div
                  key={item}
                  className="rounded-[0.65em] px-[0.55em] py-[0.45em] text-[0.64em] font-semibold"
                  style={
                    idx < 2
                      ? { background: '#E2E8F0', color: INK }
                      : { background: '#F8FAFC', color: MUTED }
                  }
                >
                  {item}
                </div>
              ))}
            </div>
          </div>
        ))}
        <div className="rounded-[0.9em] bg-[#0F172A] p-[0.7em] text-white">
          <p className="text-[0.64em] font-semibold text-[#38BDF8]">15-second live Pro previews</p>
          <p className="mt-[0.15em] text-[0.58em] text-white/70">Audition any Pro sound inside your active mix before unlocking.</p>
        </div>
      </div>
    </div>
  )
}

export function EqScreen() {
  const bands = [
    { label: 'Low Warmth (180 Hz)', val: '+3.5 dB', pct: '72%', color: SKY },
    { label: 'Mid Presence (1.2 kHz)', val: '-1.0 dB', pct: '45%', color: INDIGO },
    { label: 'High Air (6.5 kHz)', val: '-4.0 dB', pct: '28%', color: EMERALD },
  ]
  return (
    <div className="flex h-full flex-col text-white" style={{ background: NIGHT }}>
      <div className="px-[1.15em] pt-[0.35em] pb-[0.55em]">
        <p className="text-[0.64em] text-white/55">Per-channel RBJ Biquad</p>
        <p className="mt-[0.1em] text-[1.65em] leading-none font-bold tracking-[-0.03em]">3-Band Tone EQ</p>
      </div>
      <div className="space-y-[0.55em] px-[0.9em]">
        <NightCard className="p-[0.85em]">
          <p className="text-[0.66em] font-semibold text-[#7DD3FC]">Soften harsh hiss in real time</p>
          <p className="mt-[0.25em] text-[0.6em] leading-relaxed text-white/65">
            Shape each sound channel independently for tinnitus relief, baby nurseries, or airplane cabins.
          </p>
        </NightCard>
        {bands.map((b) => (
          <NightCard key={b.label} className="p-[0.72em]">
            <div className="flex justify-between text-[0.66em]">
              <span className="font-medium text-white/85">{b.label}</span>
              <span className="font-bold tabular-nums" style={{ color: b.color }}>
                {b.val}
              </span>
            </div>
            <div className="mt-[0.45em] h-[0.4em] rounded-full bg-white/10">
              <div className="h-full rounded-full" style={{ width: b.pct, background: b.color }} />
            </div>
          </NightCard>
        ))}
        <div className="grid grid-cols-3 gap-[0.4em] pt-[0.2em]">
          {['Warm', 'Balanced', 'Crisp'].map((preset, i) => (
            <span
              key={preset}
              className="rounded-[0.7em] py-[0.5em] text-center text-[0.64em] font-semibold"
              style={i === 0 ? { background: SKY, color: NIGHT } : { background: SURFACE, color: 'rgba(255,255,255,0.75)' }}
            >
              {preset}
            </span>
          ))}
        </div>
      </div>
    </div>
  )
}

export function TimerScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: BG_LIGHT }}>
      <div className="px-[1.15em] pt-[0.3em] pb-[0.5em]">
        <p className="text-[0.66em] font-medium" style={{ color: MUTED }}>
          S-curve fade out
        </p>
        <p className="mt-[0.1em] text-[1.7em] leading-none font-bold tracking-[-0.03em]" style={{ color: INK }}>
          Sleep Timer
        </p>
      </div>
      <div className="flex flex-1 flex-col gap-[0.6em] px-[0.9em]">
        <div className="flex flex-col items-center rounded-[1.1em] bg-white p-[1em] ring-1 ring-[#0F172A]/6">
          <div className="grid size-[6.2em] place-items-center rounded-full border-[0.38em] border-[#334155]">
            <div className="text-center">
              <p className="text-[1.45em] leading-none font-bold tabular-nums" style={{ color: INK }}>
                45:00
              </p>
              <p className="mt-[0.2em] text-[0.54em] font-medium" style={{ color: MUTED }}>
                3-min soft fade
              </p>
            </div>
          </div>
        </div>
        <div className="grid grid-cols-3 gap-[0.4em]">
          {['15m', '30m', '45m', '1h', '2h', 'All Night'].map((t, i) => (
            <span
              key={t}
              className="rounded-[0.75em] py-[0.55em] text-center text-[0.66em] font-semibold"
              style={i === 2 ? { background: INK, color: CARD_LIGHT } : { background: CARD_LIGHT, color: SLATE }}
            >
              {t}
            </span>
          ))}
        </div>
        <div className="rounded-[0.9em] bg-white p-[0.7em] ring-1 ring-[#0F172A]/6">
          <p className="text-[0.64em] font-semibold" style={{ color: INK }}>
            Interruption safe
          </p>
          <p className="mt-[0.15em] text-[0.58em]" style={{ color: MUTED }}>
            Auto-resumes after calls; pauses safely if headphones unplug.
          </p>
        </div>
      </div>
    </div>
  )
}

export function PresetsScreen() {
  const presets = [
    { name: 'Deep Rain & Brown', tag: 'Sleep', layers: '3 layers' },
    { name: 'Baby Nursery Womb', tag: 'Baby', layers: '2 layers · Warm EQ' },
    { name: 'Tinnitus Relief Pink', tag: 'Relief', layers: '2 layers · 3-Band EQ' },
    { name: 'Red-Eye Flight Cabin', tag: 'Travel', layers: '100% offline' },
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: BG_LIGHT }}>
      <div className="px-[1.15em] pt-[0.3em] pb-[0.5em]">
        <p className="text-[0.66em] font-medium" style={{ color: MUTED }}>
          12 curated mixes
        </p>
        <p className="mt-[0.1em] text-[1.7em] leading-none font-bold tracking-[-0.03em]" style={{ color: INK }}>
          Presets
        </p>
      </div>
      <div className="space-y-[0.5em] px-[0.9em]">
        {presets.map((p) => (
          <div key={p.name} className="rounded-[1em] bg-white p-[0.75em] ring-1 ring-[#0F172A]/6">
            <div className="flex items-center justify-between">
              <p className="text-[0.76em] font-semibold" style={{ color: INK }}>
                {p.name}
              </p>
              <span className="rounded-full bg-[#E2E8F0] px-[0.5em] py-[0.15em] text-[0.56em] font-semibold" style={{ color: SLATE }}>
                {p.tag}
              </span>
            </div>
            <p className="mt-[0.2em] text-[0.6em]" style={{ color: MUTED }}>
              {p.layers}
            </p>
          </div>
        ))}
      </div>
    </div>
  )
}

export function StillHumWidgetsScreen() {
  return (
    <div className="flex h-full flex-col px-[0.9em] pt-[0.6em] text-white" style={{ background: NIGHT }}>
      <p className="text-center text-[0.66em] font-medium text-white/60">Home &amp; Lock Screen Controls</p>
      <NightCard className="mt-[0.8em] p-[0.9em]">
        <div className="flex items-center justify-between">
          <span className="text-[0.62em] font-semibold text-[#7DD3FC] uppercase">Now Playing</span>
          <span className="text-[0.66em] text-white/70 tabular-nums">38m left</span>
        </div>
        <p className="mt-[0.35em] text-[0.95em] font-bold">Deep Rain &amp; Brown</p>
        <p className="mt-[0.15em] text-[0.62em] text-white/65">Background audio · S-curve fade</p>
      </NightCard>
      <div className="mt-[0.8em] grid grid-cols-2 gap-[0.6em]">
        <NightCard className="p-[0.75em]">
          <p className="text-[0.58em] text-white/60">Quick Launch</p>
          <p className="mt-[0.25em] text-[0.8em] font-bold">Brown Noise</p>
          <p className="mt-[0.2em] text-[0.62em] text-[#34D399]">1-tap start</p>
        </NightCard>
        <NightCard className="flex flex-col items-center justify-center p-[0.75em]">
          <div className="grid size-[2.8em] place-items-center rounded-full border-[0.2em] border-[#38BDF8] text-[0.74em] font-bold tabular-nums">
            45m
          </div>
          <p className="mt-[0.3em] text-[0.58em] text-white/70">Sleep timer</p>
        </NightCard>
      </div>
    </div>
  )
}
