import AppIcon from '../AppIcon'
import AppStoreBadge from '../AppStoreBadge'
import type { AppInfo } from '../data'

type Props = { app: AppInfo; title: string; body: string; points?: string[] }

/** Low-key app promotion card placed after a tool's result. */
export default function SoftCta({ app, title, body, points }: Props) {
  return (
    <aside aria-label={`Get ${app.name}`} className="@container mt-5 rounded-[24px] p-6 @3xl:p-8" style={{ background: app.accentSoft }}>
      <div className="flex flex-col gap-6 @3xl:flex-row @3xl:items-center @3xl:gap-8">
        <AppIcon app={app} size={64} />
        <div className="flex-1">
          <p className="text-[13px] font-semibold tracking-[0.06em] uppercase" style={{ color: app.accent }}>
            {app.name} for iPhone
          </p>
          <p className="mt-1.5 text-[22px] leading-snug font-semibold tracking-[-0.02em] text-balance text-ink">{title}</p>
          <p className="mt-2 max-w-[560px] text-[16px] leading-relaxed text-ink-soft">{body}</p>
          {points && (
            <p className="mt-3 text-[14px] text-ink-muted">
              {points.map((p, i) => (
                <span key={p}>
                  {i > 0 && <span aria-hidden className="mx-2 text-line-strong">·</span>}
                  {p}
                </span>
              ))}
            </p>
          )}
        </div>
        <AppStoreBadge href={app.appStoreUrl} appName={app.name} size="lg" />
      </div>
    </aside>
  )
}
