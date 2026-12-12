import type { ReactNode } from 'react'

/**
 * SubWard UI mockups in HTML/CSS using `em` units so they scale cleanly with DeviceFrame.
 * Calm fintech palette: #F6F8FB canvas, #1D4ED8 blue, #059669 money saved, #DC2626 urgent trial banner.
 */
const ACCENT = '#1D4ED8'
const SOFT = '#EFF6FF'
const BG = '#F6F8FB'
const INK = '#0F172A'
const MUTED = '#475569'
const RED = '#DC2626'
const RED_BG = '#FEF2F2'
const AMBER = '#D97706'
const AMBER_BG = '#FFFBEB'
const GREEN = '#059669'
const GREEN_BG = '#ECFDF5'

const Card = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <div className={`rounded-[1em] bg-white p-[0.8em] shadow-[0_0.1em_0.4em_rgba(15,23,42,0.06)] ring-1 ring-[#0F172A]/6 ${className}`}>
    {children}
  </div>
)

const Title = ({ kicker, title }: { kicker: string; title: string }) => (
  <div className="px-[1.15em] pt-[0.25em] pb-[0.55em]">
    <p className="text-[0.68em] font-medium" style={{ color: MUTED }}>
      {kicker}
    </p>
    <p className="mt-[0.1em] text-[1.8em] leading-none font-bold tracking-[-0.03em]" style={{ color: INK }}>
      {title}
    </p>
  </div>
)

function BrandDot({ letter, bg }: { letter: string; bg: string }) {
  return (
    <span
      className="grid size-[2em] shrink-0 place-items-center rounded-[0.55em] text-[0.78em] font-bold text-white"
      style={{ background: bg }}
    >
      {letter}
    </span>
  )
}

export function RadarScreen() {
  const subs = [
    { l: 'N', bg: '#E50914', name: 'Netflix', cycle: 'Monthly', price: '$15.49', pill: '4d', pillBg: SOFT, pillColor: ACCENT },
    { l: 'S', bg: '#1DB954', name: 'Spotify', cycle: 'Monthly', price: '$11.99', pill: '2d', pillBg: AMBER_BG, pillColor: AMBER },
    { l: 'G', bg: '#10A37F', name: 'ChatGPT Plus', cycle: 'Monthly', price: '$20.00', pill: '11d', pillBg: GREEN_BG, pillColor: GREEN },
    { l: 'i', bg: '#0284C7', name: 'iCloud+', cycle: 'Monthly', price: '$2.99', pill: '19d', pillBg: GREEN_BG, pillColor: GREEN },
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: BG }}>
      <div className="flex items-end justify-between pr-[1.1em]">
        <Title kicker="December 2026" title="Radar" />
        <span
          className="mb-[0.6em] rounded-full px-[0.6em] py-[0.2em] text-[0.6em] font-semibold"
          style={{ background: SOFT, color: ACCENT }}
        >
          4 / 5 Free
        </span>
      </div>
      <div className="flex flex-col gap-[0.55em] px-[0.9em]">
        <Card className="p-[0.85em]">
          <div className="flex items-center justify-between">
            <span className="text-[0.66em] font-medium" style={{ color: MUTED }}>
              Monthly recurring
            </span>
            <span className="rounded-full bg-[#ECEFF5] px-[0.55em] py-[0.15em] text-[0.58em] font-semibold" style={{ color: INK }}>
              $1,037/yr
            </span>
          </div>
          <p className="mt-[0.15em] text-[2.1em] leading-none font-bold tracking-[-0.04em] tabular-nums" style={{ color: INK }}>
            $86.47
          </p>
          <p className="mt-[0.35em] text-[0.64em]" style={{ color: MUTED }}>
            7 active · 2 free trials
          </p>
        </Card>

        <div className="rounded-[1em] p-[0.75em] ring-1 ring-[#DC2626]/20" style={{ background: RED_BG }}>
          <div className="flex items-center gap-[0.55em]">
            <BrandDot letter="C" bg="#D97757" />
            <div className="min-w-0 flex-1">
              <p className="truncate text-[0.78em] font-bold" style={{ color: INK }}>
                Claude Pro trial ends in 18h
              </p>
              <p className="text-[0.62em] font-medium" style={{ color: RED }}>
                Would charge $20.00/mo
              </p>
            </div>
          </div>
          <span
            className="mt-[0.55em] flex h-[2.1em] items-center justify-center rounded-[0.65em] text-[0.68em] font-semibold text-white"
            style={{ background: RED }}
          >
            Open Cancel Guide
          </span>
        </div>

        <div className="space-y-[0.42em]">
          {subs.map((s) => (
            <Card key={s.name} className="flex items-center gap-[0.6em] p-[0.6em]">
              <BrandDot letter={s.l} bg={s.bg} />
              <span className="min-w-0 flex-1">
                <span className="block truncate text-[0.76em] font-semibold" style={{ color: INK }}>
                  {s.name}
                </span>
                <span className="block text-[0.58em]" style={{ color: MUTED }}>
                  {s.cycle}
                </span>
              </span>
              <span className="text-[0.76em] font-semibold tabular-nums" style={{ color: INK }}>
                {s.price}
              </span>
              <span
                className="rounded-full px-[0.5em] py-[0.15em] text-[0.58em] font-semibold tabular-nums"
                style={{ background: s.pillBg, color: s.pillColor }}
              >
                {s.pill}
              </span>
            </Card>
          ))}
        </div>
      </div>
    </div>
  )
}

export function ScanReceiptScreen() {
  return (
    <div className="flex h-full flex-col bg-[#0B1220] text-white">
      <div className="flex items-center justify-between px-[1.15em] pt-[0.25em] pb-[0.5em]">
        <span className="text-[0.75em] text-white/70">Cancel</span>
        <span className="text-[0.85em] font-semibold">Smart Scan</span>
        <span className="w-[2.5em]" />
      </div>
      <div className="mx-[1.1em] mt-[0.5em] rounded-[0.9em] bg-white p-[0.9em] text-[#0F172A]">
        <p className="text-[0.56em] font-semibold tracking-wider text-[#64748B] uppercase">Apple Receipt</p>
        <p className="mt-[0.3em] text-[0.82em] font-bold">Spotify Premium Individual</p>
        <div className="mt-[0.45em] space-y-[0.2em] border-t border-[#eef2f6] pt-[0.45em] text-[0.62em] text-[#475569]">
          <div className="flex justify-between">
            <span>Billing</span>
            <span className="font-semibold text-[#0F172A]">Monthly · $11.99</span>
          </div>
          <div className="flex justify-between">
            <span>Next renewal</span>
            <span className="font-semibold text-[#0F172A]">Jan 3, 2027</span>
          </div>
        </div>
      </div>
      <p className="mt-[0.7em] text-center text-[0.66em] text-white/60">Processed on your iPhone</p>
      <div className="mx-[0.9em] mt-auto mb-[0.6em] rounded-[1em] bg-white p-[0.9em] text-[#0F172A]">
        <div className="flex items-center justify-between">
          <span className="flex items-center gap-[0.35em] text-[0.7em] font-semibold" style={{ color: GREEN }}>
            <span className="grid size-[1.25em] place-items-center rounded-full text-[0.75em] text-white" style={{ background: GREEN }}>
              ✓
            </span>
            Detected
          </span>
          <span className="rounded-full px-[0.55em] py-[0.12em] text-[0.56em] font-semibold" style={{ background: SOFT, color: ACCENT }}>
            High match
          </span>
        </div>
        <p className="mt-[0.35em] text-[1.15em] font-bold">
          Spotify · <span className="tabular-nums">$11.99/mo</span>
        </p>
        <span
          className="mt-[0.65em] flex h-[2.7em] items-center justify-center rounded-[0.85em] text-[0.8em] font-semibold text-white"
          style={{ background: ACCENT }}
        >
          Confirm &amp; add
        </span>
      </div>
    </div>
  )
}

export function CancelGuideScreen() {
  const steps = [
    'Tap your name at the top of Settings',
    'Open Subscriptions',
    'Select Claude Pro',
    'Tap Cancel Free Trial before Dec 10',
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: BG }}>
      <Title kicker="Honest cancel guide" title="Claude Pro" />
      <div className="mx-[0.9em] rounded-[0.85em] p-[0.65em] ring-1 ring-[#1D4ED8]/15" style={{ background: SOFT }}>
        <p className="text-[0.62em] leading-snug font-medium" style={{ color: ACCENT }}>
          We open Apple&apos;s official Subscriptions page directly — no bank login, no fake auto-cancel.
        </p>
      </div>
      <Card className="mx-[0.9em] mt-[0.6em] space-y-[0.55em] p-[0.75em]">
        {steps.map((s, i) => (
          <div key={s} className="flex items-start gap-[0.5em]">
            <span
              className="grid size-[1.35em] shrink-0 place-items-center rounded-full text-[0.62em] font-bold text-white tabular-nums"
              style={{ background: i < 2 ? GREEN : ACCENT }}
            >
              {i < 2 ? '✓' : i + 1}
            </span>
            <p className="text-[0.68em] leading-snug" style={{ color: INK }}>
              {s}
            </p>
          </div>
        ))}
      </Card>
      <div className="mt-auto space-y-[0.45em] px-[0.9em] pb-[0.6em]">
        <span
          className="flex h-[2.6em] items-center justify-center rounded-[0.85em] text-[0.76em] font-semibold text-white"
          style={{ background: ACCENT }}
        >
          Open Apple Subscriptions ↗
        </span>
        <span
          className="flex h-[2.5em] items-center justify-center rounded-[0.85em] text-[0.74em] font-semibold"
          style={{ background: GREEN_BG, color: GREEN }}
        >
          I canceled it — save $240/yr
        </span>
      </div>
    </div>
  )
}

export function CalendarScreen() {
  const days = [
    ['7', []],
    ['8', ['#E50914']],
    ['9', []],
    ['10', ['#D97757', '#1DB954']],
    ['11', []],
    ['12', ['#10A37F']],
    ['13', []],
    ['14', []],
    ['15', ['#0284C7']],
    ['16', []],
    ['17', []],
    ['18', ['#E50914']],
    ['19', []],
    ['20', []],
  ] as [string, string[]][]
  return (
    <div className="flex h-full flex-col" style={{ background: BG }}>
      <Title kicker="Remaining $64.00" title="December" />
      <Card className="mx-[0.9em] p-[0.65em]">
        <div className="grid grid-cols-7 gap-y-[0.55em] text-center text-[0.62em] font-medium" style={{ color: MUTED }}>
          {['M', 'T', 'W', 'T', 'F', 'S', 'S'].map((d, i) => (
            <span key={i}>{d}</span>
          ))}
          {days.map(([day, dots]) => {
            const active = day === '10'
            return (
              <div key={day} className="flex flex-col items-center gap-[0.15em]">
                <span
                  className="grid size-[1.7em] place-items-center rounded-full tabular-nums"
                  style={active ? { background: ACCENT, color: 'white', fontWeight: 700 } : { color: INK }}
                >
                  {day}
                </span>
                <span className="flex h-[0.35em] gap-[0.15em]">
                  {dots.map((c, idx) => (
                    <span key={idx} className="size-[0.32em] rounded-full" style={{ background: c }} />
                  ))}
                </span>
              </div>
            )
          })}
        </div>
      </Card>
      <div className="mt-[0.6em] space-y-[0.45em] px-[0.9em]">
        <Card className="flex items-center justify-between p-[0.65em]">
          <div className="flex items-center gap-[0.5em]">
            <BrandDot letter="C" bg="#D97757" />
            <div>
              <p className="text-[0.74em] font-semibold" style={{ color: INK }}>
                Claude Pro
              </p>
              <p className="text-[0.56em] font-semibold" style={{ color: RED }}>
                Trial ends today
              </p>
            </div>
          </div>
          <span className="text-[0.76em] font-semibold tabular-nums" style={{ color: INK }}>
            $20.00
          </span>
        </Card>
        <Card className="flex items-center justify-between p-[0.65em]">
          <div className="flex items-center gap-[0.5em]">
            <BrandDot letter="S" bg="#1DB954" />
            <div>
              <p className="text-[0.74em] font-semibold" style={{ color: INK }}>
                Spotify
              </p>
              <p className="text-[0.56em]" style={{ color: MUTED }}>
                Auto-renewal
              </p>
            </div>
          </div>
          <span className="text-[0.76em] font-semibold tabular-nums" style={{ color: INK }}>
            $11.99
          </span>
        </Card>
      </div>
    </div>
  )
}

export function SubWardInsightsScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: BG }}>
      <Title kicker="Your savings & spend" title="Insights" />
      <div className="mx-[0.9em] rounded-[1em] p-[0.85em] ring-1 ring-[#059669]/20" style={{ background: GREEN_BG }}>
        <p className="text-[0.64em] font-semibold uppercase" style={{ color: GREEN }}>
          Saved from canceled trials
        </p>
        <p className="mt-[0.15em] text-[2em] leading-none font-bold tracking-[-0.04em] tabular-nums" style={{ color: INK }}>
          $240.00
        </p>
        <p className="mt-[0.3em] text-[0.64em]" style={{ color: GREEN }}>
          4 trials canceled on time this year
        </p>
      </div>
      <Card className="mx-[0.9em] mt-[0.6em] p-[0.75em]">
        <p className="text-[0.74em] font-semibold" style={{ color: INK }}>
          Monthly by category
        </p>
        <div className="mt-[0.55em] space-y-[0.45em]">
          {[
            ['AI & Dev', '$40.00', '46%', ACCENT],
            ['Streaming', '$29.48', '34%', '#E50914'],
            ['Music & Cloud', '$16.99', '20%', GREEN],
          ].map(([cat, amt, pct, color]) => (
            <div key={cat}>
              <div className="flex justify-between text-[0.64em]">
                <span style={{ color: INK }}>{cat}</span>
                <span className="font-semibold tabular-nums" style={{ color: INK }}>
                  {amt} <span style={{ color: MUTED }}>({pct})</span>
                </span>
              </div>
              <div className="mt-[0.2em] h-[0.35em] rounded-full bg-[#ECEFF5]">
                <div className="h-full rounded-full" style={{ width: pct, background: color }} />
              </div>
            </div>
          ))}
        </div>
      </Card>
    </div>
  )
}

export function WidgetsScreen() {
  return (
    <div className="flex h-full flex-col bg-[#0F172A] px-[0.9em] pt-[0.6em] text-white">
      <p className="text-center text-[0.66em] font-medium text-white/60">Home &amp; Lock Screen Widgets</p>
      <div className="mt-[0.8em] rounded-[1.1em] bg-white p-[0.85em] text-[#0F172A]">
        <div className="flex items-center justify-between">
          <span className="text-[0.65em] font-semibold uppercase" style={{ color: ACCENT }}>
            Next 3 renewals
          </span>
          <span className="text-[0.7em] font-bold tabular-nums">$86.47/mo</span>
        </div>
        <div className="mt-[0.55em] space-y-[0.4em]">
          {[
            ['Claude Pro', '18h', '$20.00', RED],
            ['Spotify', '2d', '$11.99', AMBER],
            ['Netflix', '4d', '$15.49', ACCENT],
          ].map(([name, t, p, c]) => (
            <div key={name} className="flex items-center justify-between text-[0.72em]">
              <span className="font-semibold">{name}</span>
              <span className="flex items-center gap-[0.4em]">
                <span className="font-semibold tabular-nums" style={{ color: c }}>
                  {t}
                </span>
                <span className="tabular-nums text-[#64748B]">{p}</span>
              </span>
            </div>
          ))}
        </div>
      </div>
      <div className="mt-[0.8em] grid grid-cols-2 gap-[0.6em]">
        <div className="rounded-[1em] bg-white/12 p-[0.75em] ring-1 ring-white/15">
          <p className="text-[0.58em] text-white/65">Next charge</p>
          <p className="mt-[0.2em] text-[0.85em] font-bold">Claude Pro</p>
          <p className="mt-[0.25em] text-[0.72em] font-semibold text-[#F87171]">Ends in 18h</p>
        </div>
        <div className="flex flex-col items-center justify-center rounded-[1em] bg-white/12 p-[0.75em] ring-1 ring-white/15">
          <div className="grid size-[2.8em] place-items-center rounded-full border-[0.2em] border-[#FBBF24] text-[0.78em] font-bold tabular-nums">
            2d
          </div>
          <p className="mt-[0.3em] text-[0.58em] text-white/70">Spotify</p>
        </div>
      </div>
    </div>
  )
}
