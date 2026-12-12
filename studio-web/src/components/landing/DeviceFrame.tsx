import type { ReactNode } from 'react'
import { ParallaxStage } from '../MotionPrimitives'

type FrameProps = { children: ReactNode; className?: string; dark?: boolean }

/**
 * iPhone-style titanium bezel frame.
 * Real iPhone 6.9" app screenshots already include the native iOS status bar,
 * Dynamic Island, and home indicator, so children render edge-to-edge inside the screen glass.
 */
export default function DeviceFrame({ children, className = 'w-[280px]', dark = false }: FrameProps) {
  return (
    <div
      className={`relative aspect-[9/19.5] shrink-0 bg-[#0B1220] p-[3.2%] shadow-[0_50px_80px_-40px_rgba(15,23,42,0.55),inset_0_0_0_1.5px_#2a3346] ${className}`}
      style={{ borderRadius: '15% / 7%' }}
    >
      <div
        className={`relative h-full w-full overflow-hidden ${dark ? 'bg-[#0B1120] text-white' : 'bg-canvas text-ink'}`}
        style={{ borderRadius: '12.5% / 5.8%' }}
      >
        {children}
      </div>
    </div>
  )
}

type StageProps = { children: ReactNode; accent: string; accentSoft: string; className?: string }

/** Soft accent panel with a scroll-parallax phone rising from the bottom edge. Used by feature rows. */
export function DeviceStage({ children, accent, accentSoft, className = '' }: StageProps) {
  return (
    <div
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
