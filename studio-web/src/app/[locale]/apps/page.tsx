import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppCard from '@/components/AppCard'
import { FeatureGrid } from '@/components/FeatureRow'
import CtaBand from '@/components/CtaBand'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedApps } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.appsPage.seo.title,
    description: ui.appsPage.seo.description,
    barePath: '/apps',
    locale,
  })
}

export default async function AppsIndexPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const apps = getLocalizedApps(ui, locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.appsPage.seo.title} description={ui.appsPage.seo.description} barePath="/apps" locale={locale} />
      <Header current="Apps" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-16 @3xl:px-10 @3xl:pt-8 @3xl:pb-24">
          <Breadcrumb
            ariaLabel={ui.common.breadcrumbAria}
            items={[
              { label: ui.common.home, href: localePath('/', locale) },
              { label: ui.common.apps, href: localePath('/apps', locale) },
            ]}
          />
          <Reveal immediate y={18} className="mt-10 max-w-[740px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.appsPage.eyebrow}</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              {ui.appsPage.title}
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">{ui.appsPage.intro}</p>
          </Reveal>

          <StaggerGroup className="mt-12 space-y-6 @3xl:mt-16">
            {apps.map((a) => (
              <StaggerItem key={a.slug}>
                <AppCard app={a} headingLevel="h2" showBadge locale={locale} ui={ui} />
                <div className="mt-2.5 flex flex-wrap gap-x-5 gap-y-1 px-4 text-[13px] text-ink-muted">
                  <Link href={localePath(`/apps/${a.slug}/privacy`, locale)} className="transition-colors hover:text-ink hover:underline">
                    {interpolate(ui.common.appPrivacyPolicy, { name: a.name })}
                  </Link>
                  <Link href={localePath(`/apps/${a.slug}/support`, locale)} className="transition-colors hover:text-ink hover:underline">
                    {interpolate(ui.common.appSupportFaq, { name: a.name })}
                  </Link>
                </div>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <section className="border-t border-line bg-white py-20 @3xl:py-24">
          <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
            <Reveal y={18} className="mb-10 max-w-[580px]">
              <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.appsPage.standardsEyebrow}</p>
              <h2 id="standards-title" className="mt-2 text-[28px] font-semibold tracking-[-0.025em] text-ink @3xl:text-[36px]">
                {ui.appsPage.standardsTitle}
              </h2>
            </Reveal>
            <FeatureGrid ui={ui} />
          </div>
        </section>

        <div className="py-20">
          <CtaBand
            title={ui.appsPage.ctaTitle}
            body={ui.appsPage.ctaBody}
            secondary={{ label: ui.appsPage.ctaSecondary, href: localePath('/tools', locale) }}
            locale={locale}
            ui={ui}
          />
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
