import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { CheckIcon } from '@/components/Icons'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getLegalContent, getUi } from '@/i18n/loader'
import { getLocalizedLegalApps } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.privacyPage.seo.title,
    description: ui.privacyPage.seo.description,
    barePath: '/privacy',
    locale,
  })
}

export default async function StudioPrivacyPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const [ui, legal] = await Promise.all([getUi(locale), getLegalContent(locale)])
  const apps = getLocalizedLegalApps(ui, locale, legal)
  const [secWeb, secEmail, secApps] = ui.privacyPage.sections

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.privacyPage.seo.title} description={ui.privacyPage.seo.description} barePath="/privacy" locale={locale} />
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          ariaLabel={ui.common.breadcrumbAria}
          items={[
            { label: ui.common.home, href: localePath('/', locale) },
            { label: ui.common.privacy, href: localePath('/privacy', locale) },
          ]}
        />

        <div className="mt-10 max-w-[760px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.privacyPage.eyebrow}</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            {ui.privacyPage.title}
          </h1>
          <p className="mt-4 text-[18px] leading-relaxed text-ink-soft">
            {ui.privacyPage.intro}
          </p>
        </div>

        <ul className="mt-8 grid max-w-[820px] gap-3 rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:grid-cols-3">
          {ui.privacyPage.badges.map((item) => (
            <li key={item} className="flex items-start gap-2.5 text-[14px] font-medium text-ink">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-savings-soft text-savings">
                <CheckIcon width={12} height={12} strokeWidth={3} />
              </span>
              {item}
            </li>
          ))}
        </ul>

        <article className="mt-12 max-w-[720px] space-y-8">
          <section>
            <h2 id="website-privacy" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">{secWeb.title}</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">{secWeb.body}</p>
          </section>

          <section>
            <h2 id="email-privacy" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">{secEmail.title}</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">{secEmail.body}</p>
          </section>

          <section>
            <h2 id="app-privacy" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">{secApps.title}</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">{secApps.body}</p>
            <ul className="mt-5 grid gap-3">
              {apps.map((a) => (
                <li key={a.slug}>
                  <Link
                    href={localePath(`/apps/${a.slug}/privacy`, locale)}
                    className="flex items-center gap-4 rounded-2xl bg-white p-4 ring-1 ring-line transition-colors hover:ring-line-strong"
                  >
                    <AppIcon app={a} size={40} />
                    <div>
                      <p className="text-[15px] font-semibold text-ink">{interpolate(ui.common.appPrivacyPolicy, { name: a.name })}</p>
                      <p className="text-[13px] text-ink-muted">{localePath(`/apps/${a.slug}/privacy`, locale)}</p>
                    </div>
                  </Link>
                </li>
              ))}
            </ul>
          </section>
        </article>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
