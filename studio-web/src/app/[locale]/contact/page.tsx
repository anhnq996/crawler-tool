import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedApps } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.contactPage.seo.title,
    description: ui.contactPage.seo.description,
    barePath: '/contact',
    locale,
  })
}

export default async function ContactPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const apps = getLocalizedApps(ui, locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.contactPage.seo.title} description={ui.contactPage.seo.description} barePath="/contact" locale={locale} />
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          ariaLabel={ui.common.breadcrumbAria}
          items={[
            { label: ui.common.home, href: localePath('/', locale) },
            { label: ui.common.contact, href: localePath('/contact', locale) },
          ]}
        />

        <div className="mt-10 max-w-[720px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.contactPage.eyebrow}</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            {ui.contactPage.title}
          </h1>
          <p className="mt-5 text-[18px] leading-relaxed text-ink-soft">
            {ui.contactPage.intro}
          </p>
        </div>

        <div className="mt-12 grid gap-6 @3xl:grid-cols-2">
          <section className="rounded-[24px] bg-white p-7 ring-1 ring-line @3xl:p-8">
            <h2 id="contact-support" className="text-[20px] font-semibold text-ink">{ui.contactPage.supportCard.title}</h2>
            <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">
              {ui.contactPage.supportCard.body}
            </p>
            <a
              href="mailto:support@helpfulbench.com"
              className="mt-6 inline-flex h-11 items-center rounded-xl bg-ink px-5 text-[14px] font-medium text-white transition-colors hover:bg-[#1e293b]"
            >
              {ui.contactPage.supportCard.cta}
            </a>
          </section>

          <section className="rounded-[24px] bg-white p-7 ring-1 ring-line @3xl:p-8">
            <h2 id="contact-press" className="text-[20px] font-semibold text-ink">{ui.contactPage.pressCard.title}</h2>
            <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">
              {ui.contactPage.pressCard.body}
            </p>
            <a
              href="mailto:press@helpfulbench.com"
              className="mt-6 inline-flex h-11 items-center rounded-xl bg-canvas px-5 text-[14px] font-medium text-ink ring-1 ring-line transition-colors hover:bg-white hover:ring-line-strong"
            >
              {ui.contactPage.pressCard.cta}
            </a>
          </section>
        </div>

        <section className="mt-14">
          <h2 id="contact-self-service" className="text-[20px] font-semibold text-ink">{ui.contactPage.selfServiceTitle}</h2>
          <ul className="mt-5 grid gap-4 @3xl:grid-cols-3">
            {apps.map((a) => (
              <li key={a.slug}>
                <Link
                  href={localePath(`/apps/${a.slug}/support`, locale)}
                  className="flex items-center gap-4 rounded-[20px] bg-white p-5 ring-1 ring-line transition-colors hover:ring-line-strong"
                >
                  <AppIcon app={a} size={44} />
                  <div>
                    <p className="text-[16px] font-semibold text-ink">{interpolate(ui.common.appSupport, { name: a.name })}</p>
                    <p className="text-[13px] text-ink-muted">{ui.common.faqBackupRestore}</p>
                  </div>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
