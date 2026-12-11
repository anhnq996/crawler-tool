import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { FeatureGrid } from '@/components/FeatureRow'
import CtaBand from '@/components/CtaBand'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { buildPageMetadata, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedApps } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.aboutPage.seo.title,
    description: ui.aboutPage.seo.description,
    barePath: '/about',
    locale,
  })
}

export default async function AboutPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const apps = getLocalizedApps(ui, locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.aboutPage.seo.title} description={ui.aboutPage.seo.description} barePath="/about" locale={locale} />
      <Header />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-16 @3xl:px-10 @3xl:pt-8 @3xl:pb-24">
          <Breadcrumb
            ariaLabel={ui.common.breadcrumbAria}
            items={[
              { label: ui.common.home, href: localePath('/', locale) },
              { label: ui.common.about, href: localePath('/about', locale) },
            ]}
          />

          <Reveal immediate y={18} className="mt-10 max-w-[760px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.aboutPage.eyebrow}</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              {ui.aboutPage.title}
            </h1>
            <p className="mt-6 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              {ui.aboutPage.intro}
            </p>
          </Reveal>

          <StaggerGroup className="mt-12 grid gap-5 @3xl:grid-cols-3">
            {ui.aboutPage.steps.map((s) => (
              <StaggerItem key={s.step} className="h-full">
                <div className="hb-card-lift h-full rounded-[24px] bg-white p-7 shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_18px_36px_-22px_rgba(15,23,42,0.16)]">
                  <span className="font-mono text-[13px] text-ink-muted">{s.step}</span>
                  <h2 id={`about-step-${s.step}`} className="mt-4 text-[20px] font-semibold tracking-[-0.015em] text-ink">{s.title}</h2>
                  <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">{s.body}</p>
                </div>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <section className="border-y border-line bg-white py-20 @3xl:py-24">
          <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
            <Reveal y={18}>
              <h2 id="about-promises" className="mb-8 text-[28px] font-semibold tracking-[-0.025em] text-ink @3xl:text-[36px]">{ui.aboutPage.promisesTitle}</h2>
            </Reveal>
            <FeatureGrid ui={ui} />
          </div>
        </section>

        <section className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10">
          <Reveal y={16}>
            <h2 id="about-apps" className="text-[24px] font-semibold tracking-[-0.02em] text-ink">{ui.aboutPage.appsTitle}</h2>
          </Reveal>
          <StaggerGroup className="mt-6 grid gap-4 @3xl:grid-cols-3">
            {apps.map((a) => (
              <StaggerItem key={a.slug}>
                <Link
                  href={a.href}
                  className="hb-card-lift flex items-center gap-4 rounded-[20px] bg-white p-5 shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_16px_32px_-20px_rgba(15,23,42,0.16)]"
                >
                  <AppIcon app={a} size={48} />
                  <div>
                    <p className="text-[16px] font-semibold text-ink">{a.name}</p>
                    <p className="text-[14px] text-ink-muted">{a.short}</p>
                  </div>
                </Link>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title={ui.aboutPage.ctaTitle}
            body={ui.aboutPage.ctaBody}
            secondary={{ label: ui.aboutPage.ctaSecondary, href: localePath('/contact', locale) }}
            locale={locale}
            ui={ui}
          />
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
