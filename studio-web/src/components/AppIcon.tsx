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
        {app.glyph === 'subward' && (
          <>
            <path d="M24 8l13 5v10c0 8.5-5.5 14.5-13 17.5C16.5 37.5 11 31.5 11 23V13l13-5z" />
            <circle cx="34" cy="14" r="4.5" fill={green} stroke="white" strokeWidth={2.5} />
            <path d="M19 24l3.5 3.5L30 20" />
          </>
        )}
        {app.glyph === 'wave' && (
          <>
            <path d="M8 21c4-4 8-4 12 0s8 4 12 0 6-3 8-1" />
            <path d="M8 30c4-4 8-4 12 0s8 4 12 0 6-3 8-1" />
            <circle cx="36" cy="12" r="3" fill="white" stroke="none" />
          </>
        )}
      </svg>
    </span>
  )
}
