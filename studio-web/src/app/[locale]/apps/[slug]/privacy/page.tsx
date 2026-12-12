import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { CheckIcon } from '@/components/Icons'
import { LANDING_CONTENT, PRIVACY_DOCS } from '@/content'
import { buildPageMetadata, interpolate, isValidLocale, localePath } from '@/i18n/config'
import { getLocalizedPrivacyDoc } from '@/i18n/builders'

export function generateStaticParams() {
  return Object.keys(PRIVACY_DOCS).map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const data = await getLocalizedPrivacyDoc(slug, locale)
  if (!data) return {}
  return buildPageMetadata({
    title: interpolate(data.ui.common.appPrivacyPolicy, { name: data.doc.app.name }),
    description: `${interpolate(data.ui.common.appPrivacyPolicy, { name: data.doc.app.name })}: ${data.doc.summary.join(', ')}.`,
    barePath: `/apps/${slug}/privacy`,
    locale,
  })
}

export default async function AppPrivacyPage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()
  const data = await getLocalizedPrivacyDoc(slug, locale)
  if (!data) notFound()

  const { doc, ui } = data
  const hasLanding = Boolean(LANDING_CONTENT[slug])
  const breadcrumbItems = hasLanding
    ? [
        { label: ui.common.home, href: localePath('/', locale) },
        { label: ui.common.apps, href: localePath('/apps', locale) },
        { label: doc.app.name, href: localePath(`/apps/${slug}`, locale) },
        { label: ui.common.privacy, href: localePath(`/apps/${slug}/privacy`, locale) },
      ]
    : [
        { label: ui.common.home, href: localePath('/', locale) },
        { label: ui.common.privacy, href: localePath('/privacy', locale) },
        { label: doc.app.name, href: localePath(`/apps/${slug}/privacy`, locale) },
      ]

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema
        title={interpolate(ui.common.appPrivacyPolicy, { name: doc.app.name })}
        description={`${interpolate(ui.common.appPrivacyPolicy, { name: doc.app.name })}: ${doc.summary.join(', ')}.`}
        barePath={`/apps/${slug}/privacy`}
        locale={locale}
      />
      <Header current="Apps" />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb ariaLabel={ui.common.breadcrumbAria} items={breadcrumbItems} />

        <header className="mt-10 max-w-[720px] @3xl:mt-14">
          <div className="flex items-center gap-3">
            <AppIcon app={doc.app} size={40} />
            <span className="text-[14px] font-medium text-ink-muted">{doc.app.name}</span>
          </div>
          <h1 className="mt-5 text-[36px] leading-[1.08] font-semibold tracking-[-0.035em] text-ink @3xl:text-[52px]">
            {interpolate(ui.common.appPrivacyPolicy, { name: doc.app.name })}
          </h1>
          <p className="mt-3 text-[14px] text-ink-muted">{interpolate(ui.common.lastUpdated, { date: doc.updated })}</p>
        </header>

        <ul className="mt-8 grid max-w-[780px] gap-3 rounded-[24px] bg-white p-5 ring-1 ring-line @xl:grid-cols-3 @3xl:p-6">
          {doc.summary.map((item) => (
            <li key={item} className="flex items-start gap-2.5 text-[14px] font-medium text-ink">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-savings-soft text-savings">
                <CheckIcon width={12} height={12} strokeWidth={3} />
              </span>
              {item}
            </li>
          ))}
        </ul>

        <div className="mt-12 grid gap-10 @5xl:grid-cols-[240px_minmax(0,720px)] @5xl:gap-16">
          <aside className="@5xl:sticky @5xl:top-28 @5xl:self-start">
            <nav aria-label={ui.common.onThisPage}>
              <p className="mb-3 text-[12px] font-semibold tracking-[0.08em] text-ink uppercase">{ui.common.onThisPage}</p>
              <ol className="space-y-1">
                {doc.sections.map((s) => (
                  <li key={s.id}>
                    <a
                      href={`#${s.id}`}
                      className="block rounded-lg px-2.5 py-1.5 text-[14px] text-ink-muted transition-colors hover:bg-white hover:text-ink"
                    >
                      {s.title}
                    </a>
                  </li>
                ))}
              </ol>
            </nav>
          </aside>

          <article className="space-y-10">
            {doc.sections.map((s) => (
              <section key={s.id} id={s.id} className="scroll-mt-28">
                <h2 id={`${s.id}-heading`} className="text-[22px] font-semibold tracking-[-0.02em] text-ink">{s.title}</h2>
                {s.body.map((p) => (
                  <p key={p} className="mt-3 text-[17px] leading-[1.7] text-ink-soft">
                    {p}
                  </p>
                ))}
              </section>
            ))}

            <div className="border-t border-line pt-8 text-[15px] text-ink-muted">
              {hasLanding ? (
                <Link href={localePath(`/apps/${slug}`, locale)} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
                  &larr; {interpolate(ui.common.backToApp, { name: doc.app.name })}
                </Link>
              ) : (
                <Link href={localePath('/privacy', locale)} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
                  &larr; {ui.privacyPage.title}
                </Link>
              )}
              <span aria-hidden className="mx-3 text-line-strong">
                &middot;
              </span>
              <Link href={localePath(`/apps/${slug}/support`, locale)} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
                {interpolate(ui.common.visitAppSupport, { name: doc.app.name })}
              </Link>
            </div>
          </article>
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
