import Link from 'next/link'
import { useId } from 'react'
import Logo from './Logo'
import AppIcon from './AppIcon'
import { DEFAULT_LOCALE, SITE_LAST_MODIFIED, localePath, type Locale } from '@/i18n/config'
import { getLocalizedApps, getLocalizedTools } from '@/i18n/shared'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

/** `disclaimer` renders a legal / medical notice above the bottom bar. */
export default function Footer({
  disclaimer,
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  disclaimer?: { title: string; body: string }
  locale?: Locale
  ui?: UiMessages
}) {
  const uid = useId()
  const apps = getLocalizedApps(ui, locale)
  const tools = getLocalizedTools(ui, locale)

  const columns = [
    {
      idKey: 'free-tools',
      title: ui.footer.columns.freeTools,
      links: [...tools.map((t) => ({ label: t.title, href: t.href })), { label: ui.footer.allTools, href: localePath('/tools', locale) }],
    },
    {
      idKey: 'compare',
      title: ui.footer.columns.compare,
      links: [
        { label: ui.footer.compareLinks.subward, href: localePath('/compare/bobby-rocket-money-alternative', locale) },
        { label: ui.footer.compareLinks.pulselog, href: localePath('/compare/pulselog-vs-cloud-health-apps', locale) },
        { label: ui.footer.compareLinks.stillhum, href: localePath('/compare/stillhum-vs-subscription-white-noise-apps', locale) },
        { label: ui.footer.allComparisons, href: localePath('/compare', locale) },
      ],
    },
    {
      idKey: 'studio',
      title: ui.footer.columns.studio,
      links: [
        { label: ui.common.blog, href: localePath('/blog', locale) },
        { label: ui.common.about, href: localePath('/about', locale) },
        { label: ui.common.privacy, href: localePath('/privacy', locale) },
        { label: ui.common.pressKit, href: localePath('/press', locale) },
        { label: ui.common.contact, href: localePath('/contact', locale) },
        { label: ui.common.components, href: localePath('/components', locale) },
      ],
    },
  ]

  return (
    <footer className="mt-auto border-t border-line bg-white">
      <div className="mx-auto max-w-[1200px] px-5 pt-14 pb-10 @3xl:px-10 @3xl:pt-20">
        <div className="grid gap-12 @5xl:grid-cols-[1.1fr_2fr] @5xl:gap-20">
          <div>
            <Link href={localePath('/', locale)} aria-label={ui.nav.homeAria} className="inline-block rounded-md">
              <Logo />
            </Link>
            <p className="mt-4 max-w-[320px] text-[15px] leading-relaxed text-ink-muted">{ui.footer.tagline}</p>
          </div>

          <div className="grid grid-cols-1 gap-10 @xl:grid-cols-2 @3xl:grid-cols-4 @3xl:gap-8">
            <nav aria-labelledby={`${uid}-apps`}>
              <h2 id={`${uid}-apps`} className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">
                {ui.footer.columns.apps}
              </h2>
              <ul className="mt-4 space-y-3">
                {apps.map((a) => (
                  <li key={a.slug}>
                    <Link href={a.href} className="group flex items-center gap-3">
                      <AppIcon app={a} size={32} />
                      <span className="flex flex-col leading-tight">
                        <span className="text-[15px] font-medium text-ink group-hover:underline">{a.name}</span>
                        <span className="text-[13px] text-ink-muted">{a.short}</span>
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>
            {columns.map((col) => {
              const id = `${uid}-${col.idKey}`
              return (
                <nav key={col.idKey} aria-labelledby={id}>
                  <h2 id={id} className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">
                    {col.title}
                  </h2>
                  <ul className="mt-4 space-y-3">
                    {col.links.map((l) => (
                      <li key={l.href}>
                        <Link href={l.href} className="text-[15px] text-ink-muted transition-colors hover:text-ink">
                          {l.label}
                        </Link>
                      </li>
                    ))}
                  </ul>
                </nav>
              )
            })}
          </div>
        </div>

        {disclaimer && (
          <aside aria-label={ui.common.disclaimerAria} className="mt-14 rounded-2xl bg-canvas p-5 ring-1 ring-line @3xl:p-6">
            <p className="text-[13px] leading-relaxed text-ink-muted">
              <strong className="font-semibold text-ink-soft">{disclaimer.title} </strong>
              {disclaimer.body}
            </p>
          </aside>
        )}
        <div className="mt-14 flex flex-col gap-3 border-t border-line pt-6 text-[13px] text-ink-muted @3xl:flex-row @3xl:items-center @3xl:justify-between">
          <p>
            {ui.footer.copyright} &middot;{' '}
            <time dateTime={SITE_LAST_MODIFIED}>{SITE_LAST_MODIFIED}</time>
          </p>
          <p className="flex flex-wrap items-center gap-x-3 gap-y-1">
            <span>{ui.footer.noTrackers}</span>
            <span aria-hidden>&middot;</span>
            <a
              href="https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
              rel="noopener noreferrer"
              target="_blank"
              className="underline decoration-line-strong underline-offset-4 hover:text-ink"
            >
              Apple Standard EULA
            </a>
            <span aria-hidden>&middot;</span>
            <a
              href="https://www.heart.org/en/health-topics/high-blood-pressure"
              rel="noopener noreferrer"
              target="_blank"
              className="underline decoration-line-strong underline-offset-4 hover:text-ink"
            >
              ACC/AHA Reference
            </a>
          </p>
        </div>
      </div>
    </footer>
  )
}
