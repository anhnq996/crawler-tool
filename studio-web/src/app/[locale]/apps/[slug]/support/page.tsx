import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import FaqAccordion from '@/components/FaqAccordion'
import { LANDING_CONTENT, SUPPORT_DOCS } from '@/content'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getLocalizedSupportDoc } from '@/i18n/builders'

export function generateStaticParams() {
  return Object.keys(SUPPORT_DOCS).map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const data = await getLocalizedSupportDoc(slug, locale)
  if (!data) return {}
  return buildPageMetadata({
    title: interpolate(data.ui.common.appSupportFaq, { name: data.doc.app.name }),
    description: data.doc.intro,
    barePath: `/apps/${slug}/support`,
    locale,
  })
}

export default async function AppSupportPage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()
  const data = await getLocalizedSupportDoc(slug, locale)
  if (!data) notFound()

  const { doc, ui } = data
  const hasLanding = Boolean(LANDING_CONTENT[slug])
  const breadcrumbItems = hasLanding
    ? [
        { label: ui.common.home, href: localePath('/', locale) },
        { label: ui.common.apps, href: localePath('/apps', locale) },
        { label: doc.app.name, href: localePath(`/apps/${slug}`, locale) },
        { label: ui.common.support, href: localePath(`/apps/${slug}/support`, locale) },
      ]
    : [
        { label: ui.common.home, href: localePath('/', locale) },
        { label: ui.common.apps, href: localePath('/apps', locale) },
        { label: interpolate(ui.common.appSupport, { name: doc.app.name }), href: localePath(`/apps/${slug}/support`, locale) },
      ]

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema
        title={interpolate(ui.common.appSupportFaq, { name: doc.app.name })}
        description={doc.intro}
        barePath={`/apps/${slug}/support`}
        locale={locale}
      />
      <Header current="Apps" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-12 @3xl:px-10 @3xl:pt-8">
          <Breadcrumb ariaLabel={ui.common.breadcrumbAria} items={breadcrumbItems} />

          <div className="mt-10 grid gap-8 @5xl:grid-cols-[minmax(0,1fr)_340px] @5xl:items-start @3xl:mt-14">
            <div className="max-w-[700px]">
              <div className="flex items-center gap-3">
                <AppIcon app={doc.app} size={40} />
                <span className="text-[14px] font-medium text-ink-muted">{doc.app.name}</span>
              </div>
              <h1 className="mt-5 text-[36px] leading-[1.08] font-semibold tracking-[-0.035em] text-ink @3xl:text-[52px]">
                {interpolate(ui.common.appSupport, { name: doc.app.name })}
              </h1>
              <p className="mt-4 text-[18px] leading-relaxed text-ink-soft">{doc.intro}</p>
            </div>

            <aside className="rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:p-7">
              <h2 id="support-contact" className="text-[18px] font-semibold text-ink">{ui.contactPage.needHelpTitle}</h2>
              <p className="mt-2 text-[15px] leading-relaxed text-ink-soft">
                {ui.contactPage.needHelpBody}
              </p>
              <a
                href={`mailto:${doc.email}?subject=${encodeURIComponent(`${doc.app.name} Support`)}`}
                className="mt-5 inline-flex h-11 items-center justify-center rounded-xl bg-ink px-5 text-[14px] font-medium text-white transition-colors hover:bg-[#1e293b]"
              >
                {interpolate(ui.contactPage.emailSupportBtn, { email: doc.email })}
              </a>
              <p className="mt-4 border-t border-line pt-4 text-[13px] text-ink-muted">
                {ui.contactPage.lookingForPrivacy}{' '}
                <Link href={localePath(`/apps/${slug}/privacy`, locale)} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
                  {interpolate(ui.common.readAppPrivacy, { name: doc.app.name })}
                </Link>
              </p>
            </aside>
          </div>
        </section>

        <div className="border-t border-line bg-white">
          {doc.groups.map((g, i) => (
            <div key={g.title} className={i > 0 ? 'border-t border-line' : undefined}>
              <FaqAccordion title={g.title} items={g.items} withSchema={i === 0} />
            </div>
          ))}
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
