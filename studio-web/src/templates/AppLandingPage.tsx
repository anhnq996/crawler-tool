import Link from 'next/link'
import type { ReactNode } from 'react'
import Header from '../components/Header'
import Footer from '../components/Footer'
import FeatureRow from '../components/FeatureRow'
import FaqAccordion, { type FaqItem } from '../components/FaqAccordion'
import CtaBand from '../components/CtaBand'
import SectionHeader from '../components/SectionHeader'
import type { Crumb } from '../components/Breadcrumb'
import type { AppInfo } from '../components/data'
import LandingHero, { type HeroContent } from '../components/landing/LandingHero'
import PainSolution, { type PainContent } from '../components/landing/PainSolution'
import ScreenshotCarousel, { type ScreenshotContent } from '../components/landing/ScreenshotCarousel'
import PricingBlock, { type PricingContent } from '../components/landing/PricingBlock'
import CompareStrip, { type CompareContent } from '../components/landing/CompareStrip'
import { DeviceStage } from '../components/landing/DeviceFrame'
import DeviceFrame from '../components/landing/DeviceFrame'
import { DEFAULT_LOCALE, SITE_LAST_MODIFIED, SITE_URL, getLanguageOption, interpolate, localePath, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type FeatureItem = {
  eyebrow?: string
  tag?: string
  title: string
  body: string
  points?: string[]
  screen: ReactNode
  darkScreen?: boolean
}

/** Everything an app landing page needs. Every section except hero is optional and renders only when present. */
export type LandingContent = {
  app: AppInfo
  seo: { title: string; description: string; canonical: string }
  breadcrumb: Crumb[]
  hero: HeroContent
  pain?: PainContent
  features?: { eyebrow?: string; title: string; intro?: string; items: FeatureItem[] }
  screenshots?: ScreenshotContent
  pricing?: PricingContent
  compare?: CompareContent
  faq?: { title?: string; intro?: string; items: FaqItem[] }
  cta?: { title: string; body?: string; secondary?: { label: string; href: string } }
  disclaimer?: { title: string; body: string }
  /** Extra JSON-LD, e.g. SoftwareApplication. */
  schema?: object
}

export default function AppLandingPage({
  content: c,
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  content: LandingContent
  locale?: Locale
  ui?: UiMessages
}) {
  const { app } = c
  const tone = { accent: app.accent, accentSoft: app.accentSoft }
  const langOpt = getLanguageOption(locale)
  const graphSchema = c.schema
    ? {
        '@context': 'https://schema.org',
        '@graph': [
          {
            ...(c.schema as Record<string, unknown>),
            '@context': undefined,
            author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
            dateModified: SITE_LAST_MODIFIED,
          },
          {
            '@type': 'WebPage',
            name: c.seo.title,
            url: c.seo.canonical,
            description: c.seo.description,
            inLanguage: langOpt.hreflang,
            datePublished: '2026-12-01',
            dateModified: SITE_LAST_MODIFIED,
            author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
          },
        ],
      }
    : null
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      {graphSchema && <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(graphSchema) }} />}

      <Header current="Apps" />

      <main>
        <LandingHero app={app} breadcrumb={c.breadcrumb} hero={c.hero} ui={ui} />

        {c.pain && <PainSolution content={c.pain} {...tone} ui={ui} />}

        {c.features && (
          <section aria-labelledby="features-title" className="pt-4 @3xl:pt-8">
            <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
              <SectionHeader id="features-title" align="center" eyebrow={c.features.eyebrow} title={c.features.title} intro={c.features.intro} />
            </div>
            {c.features.items.map((f, i) => (
              <FeatureRow
                key={f.title}
                headingLevel="h3"
                reverse={i % 2 === 1}
                eyebrow={f.eyebrow}
                tag={f.tag}
                title={f.title}
                body={f.body}
                points={f.points}
                {...tone}
                visual={
                  <DeviceStage {...tone}>
                    <DeviceFrame className="w-full" dark={f.darkScreen}>
                      {f.screen}
                    </DeviceFrame>
                  </DeviceStage>
                }
              />
            ))}
          </section>
        )}

        {c.screenshots && (
          <div className="mt-8 @3xl:mt-12">
            <ScreenshotCarousel content={c.screenshots} accentSoft={app.accentSoft} />
          </div>
        )}

        {c.pricing && <PricingBlock content={c.pricing} appName={app.name} appStoreUrl={app.appStoreUrl} {...tone} ui={ui} />}

        {c.compare && <CompareStrip content={c.compare} {...tone} ui={ui} />}

        {c.faq && <FaqAccordion items={c.faq.items} title={c.faq.title} intro={c.faq.intro} />}

        {c.cta && (
          <div className="pb-12 @3xl:pb-16">
            <CtaBand
              variant="accent"
              title={c.cta.title}
              body={c.cta.body}
              secondary={c.cta.secondary}
              appName={app.name}
              appStoreUrl={app.appStoreUrl}
              {...tone}
              locale={locale}
              ui={ui}
            />
          </div>
        )}

        <nav
          aria-label={interpolate(ui.common.resourcesAria, { name: app.name })}
          className="mx-auto flex max-w-[1200px] flex-wrap items-center justify-center gap-x-6 gap-y-2 px-5 pb-16 text-[14px] text-ink-muted @3xl:px-10 @3xl:pb-20"
        >
          <Link href={localePath(`/apps/${app.slug}/privacy`, locale)} className="underline decoration-line-strong underline-offset-4 transition-colors hover:text-ink">
            {interpolate(ui.common.appPrivacyPolicy, { name: app.name })}
          </Link>
          <span aria-hidden className="text-line-strong">&middot;</span>
          <Link href={localePath(`/apps/${app.slug}/support`, locale)} className="underline decoration-line-strong underline-offset-4 transition-colors hover:text-ink">
            {interpolate(ui.common.appSupportFaq, { name: app.name })}
          </Link>
        </nav>
      </main>

      <Footer disclaimer={c.disclaimer} locale={locale} ui={ui} />
    </div>
  )
}
