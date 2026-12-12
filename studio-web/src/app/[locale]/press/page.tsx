import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import Logo from '@/components/Logo'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedApps } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.pressPage.seo.title,
    description: ui.pressPage.seo.description,
    barePath: '/press',
    locale,
  })
}

export default async function PressPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const apps = getLocalizedApps(ui, locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.pressPage.seo.title} description={ui.pressPage.seo.description} barePath="/press" locale={locale} />
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          ariaLabel={ui.common.breadcrumbAria}
          items={[
            { label: ui.common.home, href: localePath('/', locale) },
            { label: ui.common.pressKit, href: localePath('/press', locale) },
          ]}
        />

        <div className="mt-10 max-w-[760px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.pressPage.eyebrow}</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            {ui.pressPage.title}
          </h1>
          <p className="mt-5 text-[18px] leading-relaxed text-ink-soft">
            {ui.pressPage.introPrefix}{' '}
            <a href="mailto:press@helpfulbench.com" className="font-medium text-ink underline decoration-line-strong underline-offset-4">
              press@helpfulbench.com
            </a>{' '}
            {ui.pressPage.introSuffix}
          </p>
        </div>

        <section aria-labelledby="boilerplate" className="mt-12 rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:p-8">
          <h2 id="boilerplate" className="text-[20px] font-semibold text-ink">
            {ui.pressPage.boilerplateTitle}
          </h2>
          <p className="mt-3 max-w-[780px] text-[16px] leading-relaxed text-ink-soft">
            {ui.pressPage.boilerplateBody}
          </p>
        </section>

        <section aria-labelledby="facts" className="mt-12">
          <h2 id="facts" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">
            {ui.pressPage.factsTitle}
          </h2>
          <div className="mt-5 overflow-x-auto rounded-[24px] bg-white ring-1 ring-line">
            <table className="w-full min-w-[640px] border-collapse text-left text-[15px]">
              <thead>
                <tr className="border-b border-line text-[13px] text-ink-muted">
                  <th className="p-5 font-semibold">{ui.pressPage.tableHeaders.app}</th>
                  <th className="p-5 font-semibold">{ui.pressPage.tableHeaders.category}</th>
                  <th className="p-5 font-semibold">{ui.pressPage.tableHeaders.platform}</th>
                  <th className="p-5 font-semibold">{ui.pressPage.tableHeaders.pricing}</th>
                  <th className="p-5 font-semibold">{ui.pressPage.tableHeaders.highlights}</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line">
                {apps.map((a) => (
                  <tr key={a.slug}>
                    <td className="p-5">
                      <Link href={a.href} className="flex items-center gap-3 font-semibold text-ink hover:underline">
                        <AppIcon app={a} size={36} />
                        {a.appStoreTitle ?? a.name}
                      </Link>
                    </td>
                    <td className="p-5 text-ink-soft">{a.category}</td>
                    <td className="p-5 text-ink-soft">{ui.common.iosMinVersion}</td>
                    <td className="p-5 font-medium text-ink">
                      {interpolate(ui.common.freePlusLifetime, { price: a.price })}
                      {a.annualPrice ? ` · ${a.annualPrice}` : ''}
                    </td>
                    <td className="p-5 text-ink-soft">{a.short}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <section aria-labelledby="brand-marks" className="mt-12">
          <h2 id="brand-marks" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">
            {ui.pressPage.brandMarksTitle}
          </h2>
          <div className="mt-5 grid gap-5 @xl:grid-cols-2 @5xl:grid-cols-4">
            <div className="flex flex-col justify-between rounded-[24px] bg-white p-6 ring-1 ring-line">
              <Logo />
              <div className="mt-6">
                <p className="text-[14px] font-semibold text-ink">{ui.pressPage.wordmarkTitle}</p>
                <p className="font-mono text-[12px] text-ink-muted">{ui.pressPage.wordmarkTokens}</p>
              </div>
            </div>
            {apps.map((a) => (
              <div key={a.slug} className="flex flex-col justify-between rounded-[24px] bg-white p-6 ring-1 ring-line">
                <AppIcon app={a} size={64} />
                <div className="mt-6">
                  <p className="text-[14px] font-semibold text-ink">{interpolate(ui.pressPage.iconSuffix, { name: a.name })}</p>
                  <p className="font-mono text-[12px] text-ink-muted">{interpolate(ui.common.accentLabel, { accent: a.accent })}</p>
                </div>
              </div>
            ))}
          </div>
        </section>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
