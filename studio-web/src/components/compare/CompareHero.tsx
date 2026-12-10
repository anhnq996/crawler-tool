import Breadcrumb, { type Crumb } from '../Breadcrumb'
import AppIcon from '../AppIcon'
import { CompetitorTile, type Competitor } from './Contender'
import type { AppInfo } from '../data'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = {
  app: AppInfo
  competitors: Competitor[]
  breadcrumb: Crumb[]
  eyebrow: string
  title: string
  intro: string
  updated: { iso: string; label: string }
  byline: string
  ui?: UiMessages
}

export default function CompareHero({ app, competitors, breadcrumb, eyebrow, title, intro, updated, byline, ui = enUi }: Props) {
  const [updBefore, updAfter] = ui.common.updated.split('{date}')
  return (
    <section aria-labelledby="hero-title" className="border-b border-line">
      <div className="mx-auto max-w-[1200px] px-5 pt-6 pb-14 @3xl:px-10 @3xl:pt-8 @3xl:pb-20">
        <Breadcrumb items={breadcrumb} ariaLabel={ui.common.breadcrumbAria} />
        <div className="mt-10 grid items-end gap-10 @3xl:mt-14 @5xl:grid-cols-[1fr_auto] @5xl:gap-16">
          <div className="max-w-[780px]">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-kanso uppercase">{eyebrow}</p>
            <h1
              id="hero-title"
              className="mt-4 text-[38px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px] @3xl:leading-[1.02]"
            >
              {title}
            </h1>
            <p className="mt-6 max-w-[640px] text-[18px] leading-relaxed text-ink-soft @3xl:text-[19px]">{intro}</p>
            <p className="mt-7 flex flex-wrap items-center gap-x-3 gap-y-1 text-[14px] text-ink-muted">
              <span>{byline}</span>
              <span aria-hidden className="text-line-strong">
                /
              </span>
              <span>
                {updBefore}
                <time dateTime={updated.iso}>{updated.label}</time>
                {updAfter ?? ''}
              </span>
            </p>
          </div>

          <div aria-hidden className="flex items-center gap-4 @5xl:pb-2">
            <span className="flex flex-col items-center gap-2.5">
              <AppIcon app={app} size={72} />
              <span className="text-[13px] font-medium text-ink">{app.name}</span>
            </span>
            <span className="mb-7 text-[13px] font-medium text-ink-muted">{ui.common.vs}</span>
            {competitors.map((c) => (
              <span key={c.name} className="flex flex-col items-center gap-2.5">
                <CompetitorTile c={c} size={72} />
                <span className="text-[13px] font-medium text-ink-muted">{c.name}</span>
              </span>
            ))}
          </div>
        </div>
      </div>
    </section>
  )
}
