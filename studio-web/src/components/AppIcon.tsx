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
        {app.glyph === 'spark' && (
          <>
            <rect x="9" y="13" width="23" height="23" rx="4" />
            <path d="M13.5 31l5.5-5.5 4.5 4.5 3-3 5.5 5" />
            <path d="M36 8v8M32 12h8" />
          </>
        )}
        {app.glyph === 'scan' && (
          <>
            <path d="M10 16v-3a4 4 0 014-4h3M31 9h3a4 4 0 014 4v3M38 32v3a4 4 0 01-4 4h-3M17 39h-3a4 4 0 01-4-4v-3" />
            <path d="M12 24h24" />
            <path d="M17 17h14M17 31h10" />
          </>
        )}
        {app.glyph === 'remote' && (
          <>
            <rect x="8" y="11" width="32" height="22" rx="4" />
            <path d="M18 38h12" />
            <path d="M18 24a8.5 8.5 0 0112 0M21.5 27.5a3.5 3.5 0 015 0" />
          </>
        )}
        {app.glyph === 'radar' && (
          <>
            <circle cx="24" cy="24" r="3.5" fill="white" stroke="none" />
            <circle cx="24" cy="24" r="9.5" />
            <path d="M24 8a16 16 0 0116 16M24 40a16 16 0 01-16-16" />
          </>
        )}
        {app.glyph === 'decibel' && <path d="M10 28v-8M17 33V15M24 37V11M31 32V16M38 27v-6" />}
        {app.glyph === 'clip' && (
          <>
            <rect x="13" y="13" width="22" height="22" rx="4" />
            <path d="M5 24h8m-3-3l3 3-3 3M43 24h-8m3-3l-3 3 3 3" />
            <polygon points="21,19 29,24 21,29" fill="white" stroke="none" />
          </>
        )}
        {app.glyph === 'wave' && (
          <>
            <path d="M8 21c4-4 8-4 12 0s8 4 12 0 6-3 8-1" />
            <path d="M8 30c4-4 8-4 12 0s8 4 12 0 6-3 8-1" />
            <circle cx="36" cy="12" r="3" fill="white" stroke="none" />
          </>
        )}
        {app.glyph === 'clock' && (
          <>
            <circle cx="24" cy="26" r="13.5" />
            <path d="M24 18v8l5 3M20 8h8M24 8v4" />
          </>
        )}
        {app.glyph === 'crib' && (
          <>
            <path d="M31 31.5A12.5 12.5 0 0118.5 11a12.5 12.5 0 1018.5 18.5 12 12 0 01-6 2z" />
            <path d="M34 11v6M31 14h6" />
          </>
        )}
        {app.glyph === 'shield' && (
          <>
            <path d="M24 8l13 5v10c0 9-5.5 15-13 18-7.5-3-13-9-13-18V13l13-5z" />
            <circle cx="24" cy="22" r="3" fill="white" stroke="none" />
            <path d="M24 25v5" />
          </>
        )}
        {app.glyph === 'lens' && (
          <>
            <rect x="8" y="12" width="32" height="24" rx="5" />
            <circle cx="24" cy="24" r="6" />
            <path d="M13 18h4M13 30h4" />
          </>
        )}
      </svg>
    </span>
  )
}
