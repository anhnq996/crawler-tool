import type { CSSProperties, ReactNode } from 'react'
import { ParallaxStage } from '../MotionPrimitives'

type FrameProps = { children: ReactNode; className?: string; dark?: boolean }

/**
 * iPhone-style frame. The screen is a size container and its type is set in cqw,
 * so screen contents written in `em` scale with the phone at any width.
 */
export default function DeviceFrame({ children, className = 'w-[280px]', dark = false }: FrameProps) {
  return (
    <div
      aria-hidden
      className={`relative aspect-[9/19.5] shrink-0 bg-[#0B1220] p-[3.2%] shadow-[0_50px_80px_-40px_rgba(15,23,42,0.55),inset_0_0_0_1.5px_#2a3346] ${className}`}
      style={{ borderRadius: '15% / 7%' }}
    >
      <div
        className={`relative h-full overflow-hidden ${dark ? 'bg-[#0B1220] text-white' : 'bg-canvas text-ink'}`}
        style={{ borderRadius: '12.5% / 5.8%', containerType: 'inline-size' } as CSSProperties}
      >
        <div className="flex h-full flex-col" style={{ fontSize: '4.6cqw' }}>
          <div className="relative flex h-[3.2em] shrink-0 items-center justify-between px-[1.9em] pt-[0.4em] text-[0.95em] font-semibold">
            <span className="tabular-nums">9:41</span>
            <span className="absolute top-[0.75em] left-1/2 h-[1.9em] w-[6.6em] -translate-x-1/2 rounded-full bg-black" />
            <span className="flex items-center gap-[0.3em]">
              <span className="flex items-end gap-[0.12em]">
                {[0.35, 0.5, 0.65, 0.8].map((h) => (
                  <span key={h} className="w-[0.22em] rounded-[1px] bg-current" style={{ height: `${h}em` }} />
                ))}
              </span>
              <span className="relative ml-[0.2em] h-[0.85em] w-[1.7em] rounded-[0.25em] border border-current/40 p-[0.1em]">
                <span className="block h-full w-[80%] rounded-[0.12em] bg-current" />
              </span>
            </span>
          </div>
          <div className="flex min-h-0 flex-1 flex-col">{children}</div>
          <div className="flex h-[1.6em] shrink-0 items-center justify-center">
            <span className="h-[0.32em] w-[9em] rounded-full bg-current opacity-80" />
          </div>
        </div>
      </div>
    </div>
  )
}

type StageProps = { children: ReactNode; accent: string; accentSoft: string; className?: string }

/** Soft accent panel with a scroll-parallax phone rising from the bottom edge. Used by feature rows. */
export function DeviceStage({ children, accent, accentSoft, className = '' }: StageProps) {
  return (
    <div
      aria-hidden
      className={`group relative mx-auto flex aspect-[1/1] w-full max-w-[540px] items-start justify-center overflow-hidden rounded-[28px] pt-[9%] @3xl:aspect-[10/9] @3xl:rounded-[32px] ${className}`}
      style={{ background: accentSoft }}
    >
      <div className="hb-glow-orb absolute -top-1/4 left-1/2 size-[80%] -translate-x-1/2 rounded-full blur-3xl" style={{ background: accent, opacity: 0.14 }} />
      <ParallaxStage distance={20} className="relative w-[54%] max-w-[290px] min-w-[170px]">
        <div className="transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:-translate-y-2">
          {children}
        </div>
      </ParallaxStage>
    </div>
  )
}
