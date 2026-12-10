import AppIcon from '../AppIcon'
import type { AppInfo } from '../data'

export type Competitor = { name: string; monogram: string; maker?: string }

/** Neutral monogram tile for third-party apps; we never reproduce competitor logos. */
export function CompetitorTile({ c, size = 44 }: { c: Competitor; size?: number }) {
  return (
    <span
      aria-hidden
      className="grid shrink-0 place-items-center bg-gradient-to-b from-[#f8fafc] to-[#e2e8f0] font-semibold tracking-[-0.03em] text-ink-muted ring-1 ring-line-strong/70"
      style={{ width: size, height: size, borderRadius: size * 0.235, fontSize: size * 0.34 }}
    >
      {c.monogram}
    </span>
  )
}

export function ContenderName({ app, competitor, size = 40 }: { app?: AppInfo; competitor?: Competitor; size?: number }) {
  return (
    <span className="flex items-center gap-3">
      {app ? <AppIcon app={app} size={size} /> : competitor && <CompetitorTile c={competitor} size={size} />}
      <span className="flex flex-col leading-tight">
        <span className="text-[17px] font-semibold tracking-[-0.01em] text-ink">{app?.name ?? competitor?.name}</span>
        <span className="text-[13px] text-ink-muted">{app ? `by Kanso Studio` : competitor?.maker}</span>
      </span>
    </span>
  )
}
