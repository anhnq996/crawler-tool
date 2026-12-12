import type { AppInfo } from './data'

type Props = {
  app: Pick<AppInfo, 'accent' | 'glyph' | 'highlight'>
  size?: number
  className?: string
}

const ICON_SRC: Record<AppInfo['glyph'], string> = {
  pulse: '/app-icons/pulselog.png',
  subward: '/app-icons/subward.png',
  wave: '/app-icons/stillhum.png',
}

/** Real iOS app icon tile synced from each app's Xcode AppIcon asset catalog. */
export default function AppIcon({ app, size = 56, className = '' }: Props) {
  return (
    <span
      aria-hidden
      className={`relative inline-block shrink-0 overflow-hidden shadow-[0_1px_2px_rgba(15,23,42,0.08),0_6px_16px_-6px_rgba(15,23,42,0.18)] ${className}`}
      style={{
        width: size,
        height: size,
        borderRadius: size * 0.235,
        backgroundColor: app.accent,
      }}
    >
      <img
        src={ICON_SRC[app.glyph]}
        alt=""
        width={size}
        height={size}
        decoding="async"
        className="block h-full w-full object-cover"
      />
    </span>
  )
}
