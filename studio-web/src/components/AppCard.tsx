import Link from 'next/link'
import type { CSSProperties } from 'react'
import AppIcon from './AppIcon'
import AppStoreBadge from './AppStoreBadge'
import StarRating from './StarRating'
import { ArrowRightIcon } from './Icons'
import type { AppInfo } from './data'
import { DEFAULT_LOCALE, interpolate, localePath, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = {
  app: AppInfo
  headingLevel?: 'h2' | 'h3'
  /** Show the App Store badge next to "Learn more". */
  showBadge?: boolean
  showRating?: boolean
  locale?: Locale
  ui?: UiMessages
}

/** Adapts to its own width: stacked in a grid, horizontal when wide (featured use). */
export default function AppCard({
  app,
  headingLevel = 'h3',
  showBadge = true,
  showRating = true,
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: Props) {
  const H = headingLevel
  const vars = { '--accent': app.accent, '--accent-soft': app.accentSoft } as CSSProperties
  const href = localePath(app.href, locale)
  return (
    <article style={vars} className="@container group h-full">
      <div className="hb-card-lift relative flex h-full flex-col gap-6 overflow-hidden rounded-[24px] bg-white p-6 shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_24px_48px_-24px_rgba(15,23,42,0.22)] @xl:flex-row @xl:items-center @xl:gap-10 @xl:p-10">
        <div className="flex items-start justify-between @xl:order-2 @xl:w-[40%] @xl:shrink-0 @xl:justify-center @xl:self-stretch @xl:rounded-[20px] @xl:bg-(--accent-soft) @xl:py-14">
          <div className="transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:-translate-y-1 group-hover:scale-[1.06] group-hover:-rotate-[2deg]">
            <AppIcon app={app} size={64} className="@xl:scale-[1.6]" />
          </div>
          <span className="rounded-full bg-(--accent-soft) px-3 py-1 text-[12px] font-medium text-(--accent) @xl:hidden">
            {app.category}
          </span>
        </div>

        <div className="flex flex-1 flex-col @xl:order-1">
          <p className="mb-2 hidden text-[13px] font-medium tracking-wide text-(--accent) uppercase @xl:block">{app.category}</p>
          <H id={`app-${app.slug}`} className="text-[22px] leading-tight font-semibold tracking-[-0.02em] text-ink @xl:text-[32px]">
            <Link href={href} className="transition-colors duration-200 hover:text-(--accent)">
              {app.name}
            </Link>
            <span className="mt-1 block text-[14px] font-medium tracking-normal text-ink-muted @xl:text-[15px]">{app.short}</span>
          </H>
          <p className="mt-3 text-[16px] leading-relaxed text-ink-soft @xl:text-[18px]">{app.tagline}</p>
          {showRating && <StarRating rating={app.rating} count={app.ratingCount} className="mt-4" ui={ui} />}

          <ul className="mt-5 flex flex-wrap gap-2" aria-label={interpolate(ui.common.principlesAria, { name: app.name })}>
            {[ui.common.noAds, ui.common.noAccount, ui.common.onDevice].map((t) => (
              <li
                key={t}
                className="rounded-full border border-line px-2.5 py-1 text-[12px] font-medium text-ink-soft transition-colors duration-200 group-hover:border-line-strong"
              >
                {t}
              </li>
            ))}
            {app.highlight && (
              <li className="rounded-full px-2.5 py-1 text-[12px] font-medium" style={{ background: app.highlight.soft, color: app.highlight.color }}>
                {app.highlight.label}
              </li>
            )}
          </ul>

          <div className="mt-auto pt-7">
            <p className="mb-4 border-t border-line pt-5 text-[14px] text-ink-muted">
              {app.freeTier ? ui.common.freeProOnce : ui.common.payOnce}{' '}
              <span className="ml-1 text-[16px] font-semibold text-ink">{app.price}</span>
              <span className="ml-1.5">&middot; {ui.common.familySharing}</span>
            </p>
            <div className="flex flex-wrap items-center gap-x-5 gap-y-3">
              {showBadge && <AppStoreBadge href={app.appStoreUrl} appName={app.name} ui={ui} />}
              <Link href={href} className="inline-flex items-center gap-1.5 text-[15px] font-medium text-(--accent)">
                {ui.common.learnMore}
                <span className="sr-only"> {interpolate(ui.common.learnMoreAbout, { name: app.name })}</span>
                <ArrowRightIcon width={16} height={16} className="transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1" />
              </Link>
            </div>
          </div>
        </div>
      </div>
    </article>
  )
}
