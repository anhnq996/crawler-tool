import type { ComponentType, CSSProperties } from 'react'
import Header from '../components/Header'
import Footer from '../components/Footer'
import Breadcrumb, { type Crumb } from '../components/Breadcrumb'
import AppIcon from '../components/AppIcon'
import FaqAccordion, { type FaqItem } from '../components/FaqAccordion'
import ToolCard from '../components/ToolCard'
import SoftCta from '../components/tools/SoftCta'
import { CheckIcon } from '../components/Icons'
import type { AppInfo } from '../components/data'
import { DEFAULT_LOCALE, SITE_LAST_MODIFIED, SITE_URL, getLanguageOption, interpolate, type Locale } from '@/i18n/config'
import { getLocalizedTools } from '@/i18n/shared'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type ToolContent = {
  slug: string
  app: AppInfo
  seo: { title: string; description: string; canonical: string }
  breadcrumb: Crumb[]
  title: string
  /** Muted continuation of the H1, e.g. "how much do you really spend?" */
  titleTail?: string
  intro: string
  /** Interactive widget: renders the tool panel and its insight card. */
  Tool: ComponentType
  cta: { title: string; body: string; points?: string[] }
  howTo: {
    title: string
    steps: { title: string; body: string }[]
    sections?: { title: string; paragraphs: string[]; list?: string[] }[]
  }
  faq: { title?: string; items: FaqItem[] }
  disclaimer?: { title: string; body: string }
  badges?: string[]
}

export default function ToolPage({
  content: c,
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  content: ToolContent
  locale?: Locale
  ui?: UiMessages
}) {
  const { app, Tool } = c
  const vars = { '--accent': app.accent, '--accent-soft': app.accentSoft } as CSSProperties
  const related = getLocalizedTools(ui, locale).filter((t) => t.slug !== c.slug)
  const badges = c.badges ?? ui.toolsPage.badges
  const langOpt = getLanguageOption(locale)

  const schema = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'WebApplication',
        name: c.title,
        url: c.seo.canonical,
        description: c.seo.description,
        inLanguage: langOpt.hreflang,
        applicationCategory: 'UtilitiesApplication',
        operatingSystem: 'Any (web browser)',
        isAccessibleForFree: true,
        dateModified: SITE_LAST_MODIFIED,
        offers: { '@type': 'Offer', price: '0', priceCurrency: 'USD' },
        author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
        publisher: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
      },
      {
        '@type': 'WebPage',
        name: c.title,
        url: c.seo.canonical,
        description: c.seo.description,
        inLanguage: langOpt.hreflang,
        datePublished: '2026-12-01',
        dateModified: SITE_LAST_MODIFIED,
        author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
      },
    ],
  }

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas" style={vars}>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />

      <Header current="Free Tools" />

      <main>
        {/* Above the fold: H1 + tool */}
        <section aria-labelledby="tool-title" className="mx-auto max-w-[1200px] px-5 pt-6 @3xl:px-10 @3xl:pt-8">
          <Breadcrumb items={c.breadcrumb} ariaLabel={ui.common.breadcrumbAria} />
          <div className="mt-8 flex flex-col gap-5 @3xl:mt-10 @5xl:flex-row @5xl:items-end @5xl:justify-between @5xl:gap-12">
            <div className="max-w-[760px]">
              <p className="inline-flex items-center gap-2 text-[13px] font-medium text-ink-muted">
                <AppIcon app={app} size={20} />
                {interpolate(ui.common.freeToolFrom, { name: app.name })}
              </p>
              <h1 id="tool-title" className="mt-4 text-[34px] leading-[1.06] font-semibold tracking-[-0.035em] text-balance text-ink @3xl:text-[50px]">
                {c.title}
                {c.titleTail && <span className="text-ink-muted"> &mdash; {c.titleTail}</span>}
              </h1>
              <p className="mt-4 text-[17px] leading-relaxed text-ink-soft @3xl:text-[18px]">{c.intro}</p>
            </div>
            <ul className="flex flex-wrap gap-x-4 gap-y-2 @5xl:shrink-0 @5xl:pb-1.5">
              {badges.map((b) => (
                <li key={b} className="flex items-center gap-1.5 text-[14px] font-medium text-ink-soft">
                  <CheckIcon width={15} height={15} strokeWidth={2.5} className="text-savings" />
                  {b}
                </li>
              ))}
            </ul>
          </div>

          <div className="mt-8 @3xl:mt-10">
            <Tool />
            <SoftCta app={app} title={c.cta.title} body={c.cta.body} points={c.cta.points} ui={ui} />
          </div>
        </section>

        {/* How-to content + related tools */}
        <div className="mx-auto grid max-w-[1200px] gap-14 px-5 py-20 @3xl:px-10 @3xl:py-28 @5xl:grid-cols-[minmax(0,1fr)_320px] @5xl:gap-20">
          <article className="max-w-[720px] min-w-0">
            <section aria-labelledby="howto-title">
              <h2 id="howto-title" className="text-[28px] leading-[1.15] font-semibold tracking-[-0.025em] text-ink @3xl:text-[34px]">
                {c.howTo.title}
              </h2>
              <ol className="mt-8 space-y-6">
                {c.howTo.steps.map((s, i) => (
                  <li key={s.title} className="grid grid-cols-[36px_1fr] gap-4">
                    <span className="grid size-9 place-items-center rounded-full bg-ink text-[14px] font-semibold text-white tabular-nums">{i + 1}</span>
                    <div className="pt-1">
                      <h3 id={`step-${i + 1}`} className="text-[18px] font-semibold tracking-[-0.01em] text-ink">{s.title}</h3>
                      <p className="mt-1.5 text-[16px] leading-relaxed text-ink-soft">{s.body}</p>
                    </div>
                  </li>
                ))}
              </ol>
            </section>
            {c.howTo.sections?.map((sec, i) => (
              <section key={sec.title} aria-labelledby={`sec-${i}`} className="mt-16">
                <h2 id={`sec-${i}`} className="text-[24px] leading-[1.2] font-semibold tracking-[-0.02em] text-ink @3xl:text-[28px]">
                  {sec.title}
                </h2>
                {sec.paragraphs.map((p) => (
                  <p key={p} className="mt-4 text-[17px] leading-[1.7] text-ink-soft">
                    {p}
                  </p>
                ))}
                {sec.list && (
                  <ul className="mt-5 space-y-2.5">
                    {sec.list.map((l) => (
                      <li key={l} className="flex gap-3 text-[16px] leading-relaxed text-ink-soft">
                        <span aria-hidden className="mt-[0.7em] size-1.5 shrink-0 rounded-full bg-(--accent)" />
                        {l}
                      </li>
                    ))}
                  </ul>
                )}
              </section>
            ))}
          </article>

          <aside aria-labelledby="more-tools" className="@5xl:sticky @5xl:top-28 @5xl:self-start">
            <h2 id="more-tools" className="text-[13px] font-semibold tracking-[0.08em] text-ink uppercase">
              {ui.common.moreFreeTools}
            </h2>
            <ul className="mt-4 grid gap-3 @xl:grid-cols-2 @5xl:grid-cols-1">
              {related.slice(0, 3).map((t) => (
                <li key={t.slug}>
                  <ToolCard tool={t} locale={locale} ui={ui} />
                </li>
              ))}
            </ul>
          </aside>
        </div>

        <div className="border-t border-line bg-white">
          <FaqAccordion title={c.faq.title} items={c.faq.items} />
        </div>
      </main>

      <Footer disclaimer={c.disclaimer} locale={locale} ui={ui} />
    </div>
  )
}
