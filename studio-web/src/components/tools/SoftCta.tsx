import AppIcon from '../AppIcon'
import AppStoreBadge from '../AppStoreBadge'
import type { AppInfo } from '../data'
import { interpolate } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = { app: AppInfo; title: string; body: string; points?: string[]; ui?: UiMessages }

/** Low-key app promotion card placed after a tool's result. */
export default function SoftCta({ app, title, body, points, ui = enUi }: Props) {
  return (
    <aside aria-label={interpolate(ui.common.getAppAria, { name: app.name })} className="@container mt-5 rounded-[24px] p-6 @3xl:p-8" style={{ background: app.accentSoft }}>
      <div className="flex flex-col gap-6 @3xl:flex-row @3xl:items-center @3xl:gap-8">
        <AppIcon app={app} size={64} />
        <div className="flex-1">
          <p className="text-[13px] font-semibold tracking-[0.06em] uppercase" style={{ color: app.accent }}>
            {interpolate(ui.common.appForIphone, { name: app.name })}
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
        <AppStoreBadge href={app.appStoreUrl} appName={app.name} size="lg" ui={ui} />
      </div>
    </aside>
  )
}
