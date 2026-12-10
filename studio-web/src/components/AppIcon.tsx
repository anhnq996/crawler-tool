import type { AppInfo } from './data'

type Props = {
  app: Pick<AppInfo, 'accent' | 'glyph' | 'highlight'>
  size?: number
  className?: string
}

/** Vector app icon tile — no raster images, scales crisply, ~0 bytes over the wire. */
export default function AppIcon({ app, size = 56, className = '' }: Props) {
  const green = app.highlight?.color ?? '#15803D'
  return (
    <span
      aria-hidden
      className={`relative inline-grid shrink-0 place-items-center overflow-hidden shadow-[0_1px_2px_rgba(15,23,42,0.08),0_6px_16px_-6px_rgba(15,23,42,0.18)] ${className}`}
      style={{
        width: size,
        height: size,
        borderRadius: size * 0.235,
        background: `linear-gradient(160deg, color-mix(in oklab, ${app.accent} 82%, white) 0%, ${app.accent} 70%)`,
      }}
    >
      <svg viewBox="0 0 48 48" width={size * 0.6} height={size * 0.6} fill="none" stroke="white" strokeWidth={3} strokeLinecap="round" strokeLinejoin="round">
        {app.glyph === 'pulse' && <path d="M6 26h8l4-10 7 18 5-12 3 4h9" />}
        {app.glyph === 'hanger' && (
          <>
            <path d="M24 14a4 4 0 114 4c-2 .6-4 1.6-4 4" />
            <path d="M24 22L7 33.5c-1.3.9-.7 2.5.8 2.5h32.4c1.5 0 2.1-1.6.8-2.5L24 22z" />
          </>
        )}
        {app.glyph === 'kanso' && (
          <>
            <path d="M35.5 15.5A15 15 0 1038 26" />
            <circle cx="37" cy="17" r="4.5" fill={green} stroke="white" strokeWidth={2.5} />
          </>
        )}
      </svg>
    </span>
  )
}
