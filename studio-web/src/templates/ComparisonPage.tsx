import type { ReactNode } from 'react'
import Header from '../components/Header'
import Footer from '../components/Footer'
import ComparisonTable, { type Column, type Row } from '../components/ComparisonTable'
import FaqAccordion, { type FaqItem } from '../components/FaqAccordion'
import CtaBand from '../components/CtaBand'
import type { Crumb } from '../components/Breadcrumb'
import type { AppInfo } from '../components/data'
import CompareHero from '../components/compare/CompareHero'
import VerdictBox, { type VerdictContent } from '../components/compare/VerdictBox'
import WhoShouldSwitch, { type SwitchContent } from '../components/compare/WhoShouldSwitch'
import ProsCons, { type ProsConsEntry } from '../components/compare/ProsCons'
import MigrationSteps, { type MigrationStep } from '../components/compare/MigrationSteps'
import Methodology, { type MethodologyContent } from '../components/compare/Methodology'
import type { Competitor } from '../components/compare/Contender'
import { DEFAULT_LOCALE, SITE_LAST_MODIFIED, SITE_URL, getLanguageOption, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

/** Builds the standard H1: "Best {A} Alternative in {year} — No Ads, Pay Once". */
export const comparisonTitle = (competitors: string[], year: number, promise = 'No Ads, Pay Once') =>
  `Best ${competitors.join(' & ')} Alternative in ${year} \u2014 ${promise}`

export type ComparisonContent = {
  app: AppInfo
  competitors: Competitor[]
  seo: { title: string; description: string; canonical: string }
  breadcrumb: Crumb[]
  hero: { eyebrow: string; title: string; intro: string; byline: string; updated: { iso: string; label: string } }
  verdict: VerdictContent
  table: { title: string; intro?: string; caption: string; columns: Column[]; rows: Row[]; footnote?: string }
  whoShouldSwitch?: { title: string; intro?: string } & SwitchContent
  prosCons?: { title: string; intro?: string; entries: ProsConsEntry[] }
  migration?: { title: string; intro?: string; steps: MigrationStep[] }
  methodology?: MethodologyContent
  faq?: { title?: string; items: FaqItem[] }
  cta: { title: string; body?: string; secondary?: { label: string; href: string } }
  trademarkNote?: string
}

function Block({ id, title, intro, children }: { id: string; title: string; intro?: string; children: ReactNode }) {
  return (
    <section id={id} aria-labelledby={`${id}-h`} className="scroll-mt-24">
      <h2 id={`${id}-h`} className="text-[26px] leading-[1.15] font-semibold tracking-[-0.025em] text-balance text-ink @3xl:text-[32px]">
        {title}
      </h2>
      {intro && <p className="mt-3 max-w-[640px] text-[17px] leading-relaxed text-ink-soft">{intro}</p>}
      <div className="mt-7">{children}</div>
    </section>
  )
}

export default function ComparisonPage({
  content: c,
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  content: ComparisonContent
  locale?: Locale
  ui?: UiMessages
}) {
  const toc = [
    { id: 'verdict', label: ui.common.shortVerdict },
    { id: 'comparison', label: c.table.title },
    c.whoShouldSwitch && { id: 'who-should-switch', label: c.whoShouldSwitch.title },
    c.prosCons && { id: 'pros-cons', label: c.prosCons.title },
    c.migration && { id: 'how-to-switch', label: c.migration.title },
    c.methodology && { id: 'methodology', label: ui.common.howWeCompared },
    c.faq && { id: 'faq', label: ui.common.faqTitle },
  ].filter(Boolean) as { id: string; label: string }[]

  const langOpt = getLanguageOption(locale)

  const schema = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'Article',
        headline: c.hero.title,
        description: c.seo.description,
        datePublished: c.hero.updated.iso,
        dateModified: SITE_LAST_MODIFIED,
        inLanguage: langOpt.hreflang,
        author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
        publisher: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
        mainEntityOfPage: c.seo.canonical,
      },
      {
        '@type': 'WebPage',
        name: c.hero.title,
        url: c.seo.canonical,
        description: c.seo.description,
        inLanguage: langOpt.hreflang,
        datePublished: c.hero.updated.iso,
        dateModified: SITE_LAST_MODIFIED,
      },
    ],
  }

  const TocLinks = () => (
    <ol className="space-y-0.5">
      {toc.map((t, i) => (
        <li key={t.id}>
          <a href={`#${t.id}`} className="flex gap-3 rounded-lg px-3 py-2 text-[14px] leading-snug text-ink-muted transition-colors hover:bg-white hover:text-ink">
            <span className="font-mono text-[12px] text-line-strong tabular-nums">{String(i + 1).padStart(2, '0')}</span>
            {t.label}
          </a>
        </li>
      ))}
    </ol>
  )

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />

      <Header current="Compare" />

      <main>
        <CompareHero app={c.app} competitors={c.competitors} breadcrumb={c.breadcrumb} {...c.hero} ui={ui} />

        <div className="mx-auto grid max-w-[1200px] gap-10 px-5 py-12 @3xl:px-10 @3xl:py-20 @5xl:grid-cols-[230px_minmax(0,1fr)] @5xl:gap-16">
          <aside className="@5xl:sticky @5xl:top-28 @5xl:self-start">
            <nav aria-label={ui.common.onThisPage} className="hidden @5xl:block">
              <p className="mb-3 px-3 text-[12px] font-semibold tracking-[0.08em] text-ink uppercase">{ui.common.onThisPage}</p>
              <TocLinks />
            </nav>
            <details className="group rounded-2xl bg-white ring-1 ring-line @5xl:hidden">
              <summary className="flex cursor-pointer items-center justify-between px-5 py-4 text-[15px] font-medium text-ink">
                {ui.common.onThisPage}
                <span aria-hidden className="text-ink-muted transition-transform group-open:rotate-45">
                  +
                </span>
              </summary>
              <nav aria-label={ui.common.onThisPage} className="border-t border-line p-2">
                <TocLinks />
              </nav>
            </details>
          </aside>

          <article className="@container flex max-w-[820px] min-w-0 flex-col gap-16 @3xl:gap-20">
            <VerdictBox id="verdict" content={c.verdict} ui={ui} />

            <Block id="comparison" title={c.table.title} intro={c.table.intro}>
              <ComparisonTable
                caption={c.table.caption}
                columns={c.table.columns}
                rows={c.table.rows}
                accent={c.app.accent}
                accentSoft={c.app.accentSoft}
                payOnceLabel={ui.common.payOnce}
              />
              {c.table.footnote && <p className="mt-4 text-[13px] leading-relaxed text-ink-muted">{c.table.footnote}</p>}
            </Block>

            {c.whoShouldSwitch && (
              <Block id="who-should-switch" title={c.whoShouldSwitch.title} intro={c.whoShouldSwitch.intro}>
                <WhoShouldSwitch content={c.whoShouldSwitch} />
              </Block>
            )}

            {c.prosCons && (
              <Block id="pros-cons" title={c.prosCons.title} intro={c.prosCons.intro}>
                <ProsCons entries={c.prosCons.entries} ui={ui} />
              </Block>
            )}

            {c.migration && (
              <Block id="how-to-switch" title={c.migration.title} intro={c.migration.intro}>
                <MigrationSteps steps={c.migration.steps} />
              </Block>
            )}

            {c.methodology && <Methodology id="methodology" content={c.methodology} ui={ui} />}

            {c.faq && <FaqAccordion id="faq" flush title={c.faq.title} items={c.faq.items} />}
          </article>
        </div>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            variant="ink"
            title={c.cta.title}
            body={c.cta.body}
            secondary={c.cta.secondary}
            appName={c.app.name}
            appStoreUrl={c.app.appStoreUrl}
            accent={c.app.accent}
            accentSoft={c.app.accentSoft}
            locale={locale}
            ui={ui}
          />
        </div>
      </main>

      <Footer disclaimer={c.trademarkNote ? { title: ui.common.trademarksTitle, body: c.trademarkNote } : undefined} locale={locale} ui={ui} />
    </div>
  )
}
