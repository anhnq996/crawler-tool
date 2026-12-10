import type { ReactNode } from 'react'

/**
 * PulseLog UI mockups, built in HTML/CSS. All sizes are in `em`, so they scale with DeviceFrame.
 * Swap for optimized AVIF/WebP App Store screenshots when available.
 */
const A = '#1D4ED8'
const SOFT = '#E8EEFC'
const GREEN = '#15803D'

const Card = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <div className={`rounded-[1.1em] bg-white p-[0.95em] shadow-[0_0.1em_0.4em_rgba(15,23,42,0.06)] ${className}`}>{children}</div>
)
const Muted = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <p className={`text-[0.72em] font-medium text-[#64748B] ${className}`}>{children}</p>
)
const Heart = () => (
  <svg viewBox="0 0 24 24" className="inline size-[1em]" fill="#E11D48">
    <path d="M12 20.5s-7.5-4.6-7.5-10.2A4.3 4.3 0 0112 7.6a4.3 4.3 0 017.5 2.7c0 5.6-7.5 10.2-7.5 10.2z" />
  </svg>
)
const Title = ({ kicker, title }: { kicker: string; title: string }) => (
  <div className="px-[1.2em] pt-[0.3em] pb-[0.7em]">
    <Muted>{kicker}</Muted>
    <p className="mt-[0.1em] text-[1.9em] leading-none font-bold tracking-[-0.03em]">{title}</p>
  </div>
)

export function TodayScreen() {
  const week = [
    [124, 80],
    [119, 77],
    [127, 82],
    [121, 78],
    [118, 76],
    [123, 79],
    [118, 76],
  ]
  return (
    <div className="flex h-full flex-col">
      <div className="flex items-end justify-between pr-[1.2em]">
        <Title kicker="Tuesday, May 13" title="Today" />
        <span className="mb-[0.7em] grid size-[2.2em] place-items-center rounded-full text-[0.85em] font-semibold text-white" style={{ background: A }}>
          Me
        </span>
      </div>
      <div className="flex flex-col gap-[0.65em] px-[0.9em]">
        <Card>
          <div className="flex items-center justify-between">
            <Muted>Latest · 7:12 AM</Muted>
            <span className="rounded-full px-[0.6em] py-[0.15em] text-[0.68em] font-semibold" style={{ background: '#E6F4EA', color: GREEN }}>
              Normal
            </span>
          </div>
          <p className="mt-[0.25em] flex items-baseline gap-[0.3em]">
            <span className="text-[2.7em] leading-none font-semibold tracking-[-0.04em] tabular-nums">118/76</span>
            <span className="text-[0.75em] text-[#64748B]">mmHg</span>
          </p>
          <p className="mt-[0.45em] flex items-center gap-[0.35em] text-[0.78em] text-[#475569]">
            <Heart /> 64 bpm <span className="text-[#cbd5e1]">·</span> Left arm, seated
          </p>
        </Card>
        <div className="grid grid-cols-2 gap-[0.65em]">
          {[
            ['Morning avg', '119/77'],
            ['Evening avg', '123/79'],
          ].map(([l, v]) => (
            <Card key={l} className="p-[0.8em]">
              <Muted>{l}</Muted>
              <p className="mt-[0.2em] text-[1.25em] font-semibold tracking-[-0.02em] tabular-nums">{v}</p>
            </Card>
          ))}
        </div>
        <Card>
          <div className="flex items-center justify-between">
            <p className="text-[0.82em] font-semibold">Last 7 days</p>
            <Muted>mmHg</Muted>
          </div>
          <div className="mt-[0.7em] flex h-[5.5em] items-end gap-[0.45em]">
            {week.map(([s, d], i) => (
              <div key={i} className="relative flex-1" style={{ height: '100%' }}>
                <div
                  className="absolute inset-x-0 rounded-full"
                  style={{ bottom: `${(d - 60) * 1.4}%`, height: `${(s - d) * 1.4}%`, background: i === 6 ? A : SOFT }}
                />
              </div>
            ))}
          </div>
          <div className="mt-[0.4em] flex justify-between text-[0.6em] text-[#94A3B8]">
            {['W', 'T', 'F', 'S', 'S', 'M', 'T'].map((d, i) => (
              <span key={i} className="flex-1 text-center">
                {d}
              </span>
            ))}
          </div>
        </Card>
      </div>
      <div className="mt-auto flex gap-[0.6em] px-[0.9em] pb-[0.6em]">
        <span className="flex h-[3em] flex-1 items-center justify-center rounded-[0.95em] text-[0.9em] font-semibold text-white" style={{ background: A }}>
          + Add reading
        </span>
        <span className="grid size-[3em] place-items-center rounded-[0.95em] text-[0.9em]" style={{ background: SOFT, color: A }}>
          <svg viewBox="0 0 24 24" className="size-[1.4em]" fill="none" stroke="currentColor" strokeWidth={2}>
            <path d="M4 8V5.5A1.5 1.5 0 015.5 4H8M16 4h2.5A1.5 1.5 0 0120 5.5V8M20 16v2.5a1.5 1.5 0 01-1.5 1.5H16M8 20H5.5A1.5 1.5 0 014 18.5V16" />
          </svg>
        </span>
      </div>
    </div>
  )
}

export function ScanScreen() {
  const corner = 'absolute size-[1.6em] border-white'
  return (
    <div className="relative flex h-full flex-col bg-[#0B1220] text-white">
      <div className="flex items-center justify-between px-[1.2em] pt-[0.3em]">
        <span className="text-[0.85em] text-white/70">Cancel</span>
        <span className="text-[0.95em] font-semibold">Scan monitor</span>
        <span className="w-[3em]" />
      </div>
      <div className="relative mx-[1.4em] mt-[2em] aspect-[4/3.6] rounded-[1.2em] bg-[#cfd6cf] p-[1.1em] shadow-[inset_0_0_0_0.5em_#e5e7eb]">
        <div className="flex h-full flex-col justify-center gap-[0.15em] rounded-[0.5em] bg-[#b7c4b4] px-[1em] font-mono text-[#1f2a1f]">
          {[
            ['SYS', '118'],
            ['DIA', '76'],
            ['PUL', '64'],
          ].map(([l, v]) => (
            <div key={l} className="flex items-baseline justify-between">
              <span className="text-[0.6em] font-bold opacity-60">{l}</span>
              <span className={`${l === 'PUL' ? 'text-[1.6em]' : 'text-[2.4em]'} leading-none font-bold tracking-[-0.04em]`}>{v}</span>
            </div>
          ))}
        </div>
        <span className={`${corner} -top-[0.6em] -left-[0.6em] rounded-tl-[0.6em] border-t-[0.2em] border-l-[0.2em]`} />
        <span className={`${corner} -top-[0.6em] -right-[0.6em] rounded-tr-[0.6em] border-t-[0.2em] border-r-[0.2em]`} />
        <span className={`${corner} -bottom-[0.6em] -left-[0.6em] rounded-bl-[0.6em] border-b-[0.2em] border-l-[0.2em]`} />
        <span className={`${corner} -right-[0.6em] -bottom-[0.6em] rounded-br-[0.6em] border-r-[0.2em] border-b-[0.2em]`} />
      </div>
      <p className="mt-[1.3em] text-center text-[0.75em] text-white/60">Hold steady over the display</p>
      <div className="mx-[0.9em] mt-auto mb-[0.6em] rounded-[1.2em] bg-white p-[1em] text-[#0F172A]">
        <div className="flex items-center gap-[0.4em]">
          <span className="grid size-[1.3em] place-items-center rounded-full text-[0.7em] text-white" style={{ background: GREEN }}>
            ✓
          </span>
          <Muted>Reading detected</Muted>
        </div>
        <p className="mt-[0.3em] text-[1.6em] font-semibold tracking-[-0.03em] tabular-nums">
          118/76 <span className="text-[0.5em] font-medium text-[#64748B]">· 64 bpm</span>
        </p>
        <span className="mt-[0.7em] flex h-[2.7em] items-center justify-center rounded-[0.85em] text-[0.85em] font-semibold text-white" style={{ background: A }}>
          Confirm & save
        </span>
      </div>
    </div>
  )
}

export function ReportScreen() {
  return (
    <div className="flex h-full flex-col">
      <Title kicker="Apr 14 – May 13" title="Report" />
      <div className="mx-[0.9em] flex-1 rounded-[0.6em] bg-white p-[1em] shadow-[0_0.2em_1em_rgba(15,23,42,0.1)]">
        <div className="flex items-start justify-between">
          <div>
            <p className="text-[0.85em] font-bold">Blood pressure report</p>
            <p className="text-[0.62em] text-[#64748B]">Jordan Lee · 30 days · 56 readings</p>
          </div>
          <span className="size-[1.4em] rounded-[0.35em]" style={{ background: A }} />
        </div>
        <div className="mt-[0.8em] grid grid-cols-3 gap-[0.4em]">
          {[
            ['Average', '121/78'],
            ['Morning', '119/77'],
            ['Evening', '123/79'],
          ].map(([l, v]) => (
            <div key={l} className="rounded-[0.4em] p-[0.45em]" style={{ background: SOFT }}>
              <p className="text-[0.52em] text-[#475569]">{l}</p>
              <p className="text-[0.82em] font-semibold tabular-nums">{v}</p>
            </div>
          ))}
        </div>
        <svg viewBox="0 0 100 34" className="mt-[0.8em] w-full" fill="none">
          <path d="M0 12 L12 9 L24 14 L36 10 L48 13 L60 8 L72 11 L84 9 L100 10" stroke={A} strokeWidth="1.4" />
          <path d="M0 26 L12 24 L24 27 L36 25 L48 26 L60 23 L72 25 L84 24 L100 24" stroke={A} strokeOpacity=".4" strokeWidth="1.4" />
        </svg>
        <div className="mt-[0.6em] space-y-[0.35em]">
          {['May 13 · 7:12 AM', 'May 12 · 9:30 PM', 'May 12 · 7:05 AM', 'May 11 · 9:41 PM'].map((d, i) => (
            <div key={d} className="flex justify-between border-t border-[#eef2f6] pt-[0.35em] text-[0.58em] tabular-nums">
              <span className="text-[#64748B]">{d}</span>
              <span className="font-semibold">{['118/76', '123/80', '120/78', '124/79'][i]}</span>
            </div>
          ))}
        </div>
      </div>
      <div className="flex gap-[0.6em] px-[0.9em] pt-[0.8em] pb-[0.6em]">
        <span className="flex h-[3em] flex-1 items-center justify-center rounded-[0.95em] text-[0.9em] font-semibold text-white" style={{ background: A }}>
          Share PDF
        </span>
      </div>
    </div>
  )
}

export function TrendsScreen() {
  return (
    <div className="flex h-full flex-col">
      <Title kicker="Last 30 days" title="Trends" />
      <div className="mx-[0.9em] flex rounded-[0.8em] bg-[#e9edf3] p-[0.2em] text-[0.75em] font-semibold">
        <span className="flex-1 rounded-[0.6em] bg-white py-[0.45em] text-center shadow-sm">Morning vs evening</span>
        <span className="flex-1 py-[0.45em] text-center text-[#64748B]">All</span>
      </div>
      <Card className="mx-[0.9em] mt-[0.7em]">
        <div className="flex gap-[1em] text-[0.68em] font-medium">
          <span className="flex items-center gap-[0.35em]">
            <span className="size-[0.6em] rounded-full" style={{ background: '#F59E0B' }} /> Morning
          </span>
          <span className="flex items-center gap-[0.35em]">
            <span className="size-[0.6em] rounded-full" style={{ background: A }} /> Evening
          </span>
        </div>
        <svg viewBox="0 0 100 56" className="mt-[0.6em] w-full" fill="none">
          {[14, 28, 42].map((y) => (
            <path key={y} d={`M0 ${y}H100`} stroke="#eef2f6" strokeWidth=".6" />
          ))}
          <path d="M0 30 C12 26 20 32 32 28 S52 24 62 27 S84 22 100 24" stroke="#F59E0B" strokeWidth="1.8" strokeLinecap="round" />
          <path d="M0 22 C12 18 22 24 34 19 S54 14 66 18 S86 12 100 15" stroke={A} strokeWidth="1.8" strokeLinecap="round" />
          <circle cx="100" cy="15" r="2" fill={A} />
          <circle cx="100" cy="24" r="2" fill="#F59E0B" />
        </svg>
      </Card>
      <div className="mx-[0.9em] mt-[0.65em] grid grid-cols-2 gap-[0.65em]">
        <Card className="p-[0.8em]">
          <Muted>Morning avg</Muted>
          <p className="mt-[0.2em] text-[1.25em] font-semibold tabular-nums">119/77</p>
          <p className="text-[0.62em] font-medium" style={{ color: GREEN }}>
            ↓ 3 vs last month
          </p>
        </Card>
        <Card className="p-[0.8em]">
          <Muted>Evening avg</Muted>
          <p className="mt-[0.2em] text-[1.25em] font-semibold tabular-nums">123/79</p>
          <p className="text-[0.62em] font-medium text-[#64748B]">→ No change</p>
        </Card>
      </div>
      <Card className="mx-[0.9em] mt-[0.65em]">
        <p className="text-[0.75em] leading-snug text-[#475569]">Evening readings average 4 mmHg higher systolic than mornings.</p>
      </Card>
    </div>
  )
}

export function FamilyScreen() {
  const people = [
    { n: 'Me', name: 'Jordan', r: '118/76', t: 'Today, 7:12 AM', c: A },
    { n: 'M', name: 'Mom', r: '131/84', t: 'Today, 8:02 AM', c: '#9A4D32' },
    { n: 'D', name: 'Dad', r: '126/80', t: 'Yesterday', c: '#0F766E' },
  ]
  return (
    <div className="flex h-full flex-col">
      <Title kicker="3 profiles on this iPhone" title="Family" />
      <div className="flex flex-col gap-[0.6em] px-[0.9em]">
        {people.map((p, i) => (
          <Card key={p.name} className={`flex items-center gap-[0.8em] ${i === 0 ? 'ring-[0.12em] ring-[#1D4ED8]' : ''}`}>
            <span className="grid size-[2.6em] shrink-0 place-items-center rounded-full text-[0.85em] font-semibold text-white" style={{ background: p.c }}>
              {p.n}
            </span>
            <span className="flex-1">
              <span className="block text-[0.95em] font-semibold">{p.name}</span>
              <span className="block text-[0.68em] text-[#64748B]">{p.t}</span>
            </span>
            <span className="text-[1.05em] font-semibold tabular-nums">{p.r}</span>
          </Card>
        ))}
        <div className="flex h-[3.4em] items-center justify-center rounded-[1.1em] border-[0.1em] border-dashed border-[#cbd5e1] text-[0.82em] font-semibold" style={{ color: A }}>
          + Add profile
        </div>
      </div>
      <Card className="mx-[0.9em] mt-auto mb-[0.6em]">
        <p className="text-[0.72em] leading-snug text-[#475569]">Each profile keeps its own readings, reminders, and PDF reports.</p>
      </Card>
    </div>
  )
}

export function HealthScreen() {
  const Toggle = ({ on = true }: { on?: boolean }) => (
    <span className="relative h-[1.55em] w-[2.6em] rounded-full transition" style={{ background: on ? '#34C759' : '#e2e8f0' }}>
      <span className={`absolute top-[0.12em] size-[1.3em] rounded-full bg-white shadow ${on ? 'right-[0.12em]' : 'left-[0.12em]'}`} />
    </span>
  )
  return (
    <div className="flex h-full flex-col">
      <Title kicker="Settings" title="Apple Health" />
      <div className="mx-[0.9em] flex flex-col items-center rounded-[1.1em] bg-white px-[1em] py-[1.3em] text-center">
        <span className="grid size-[3.2em] place-items-center rounded-[0.85em] bg-white shadow-[0_0.1em_0.5em_rgba(15,23,42,0.12)]">
          <svg viewBox="0 0 24 24" className="size-[1.8em]" fill="#FF2D55">
            <path d="M12 20.5s-7.5-4.6-7.5-10.2A4.3 4.3 0 0112 7.6a4.3 4.3 0 017.5 2.7c0 5.6-7.5 10.2-7.5 10.2z" />
          </svg>
        </span>
        <p className="mt-[0.7em] text-[0.95em] font-semibold">Synced 2 min ago</p>
        <p className="mt-[0.2em] text-[0.68em] text-[#64748B]">You choose what PulseLog can read and write.</p>
      </div>
      <div className="mx-[0.9em] mt-[0.7em] divide-y divide-[#eef2f6] rounded-[1.1em] bg-white px-[0.95em]">
        {[
          ['Blood pressure', 'Read & write', true],
          ['Heart rate', 'Read & write', true],
          ['Medications', 'Read only', false],
        ].map(([l, s, on]) => (
          <div key={l as string} className="flex items-center justify-between py-[0.75em]">
            <span>
              <span className="block text-[0.85em] font-medium">{l}</span>
              <span className="block text-[0.64em] text-[#64748B]">{s}</span>
            </span>
            <Toggle on={on as boolean} />
          </div>
        ))}
      </div>
      <p className="mx-[1.4em] mt-[0.8em] text-[0.64em] leading-snug text-[#94A3B8]">Off by default. Data moves only between apps on your iPhone.</p>
    </div>
  )
}
