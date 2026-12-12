import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import ToolCard from '@/components/ToolCard'
import CtaBand from '@/components/CtaBand'
import { CheckIcon } from '@/components/Icons'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { buildPageMetadata, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedTools } from '@/i18n/builders'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.toolsPage.seo.title,
    description: ui.toolsPage.seo.description,
    barePath: '/tools',
    locale,
  })
}

export default async function ToolsIndexPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const tools = getLocalizedTools(ui, locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.toolsPage.seo.title} description={ui.toolsPage.seo.description} barePath="/tools" locale={locale} />
      <Header current="Free Tools" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            ariaLabel={ui.common.breadcrumbAria}
            items={[
              { label: ui.common.home, href: localePath('/', locale) },
              { label: ui.common.freeTools, href: localePath('/tools', locale) },
            ]}
          />

          <Reveal immediate y={18} className="mt-10 max-w-[760px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.toolsPage.eyebrow}</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              {ui.toolsPage.title}
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              {ui.toolsPage.intro}
            </p>
            <ul className="mt-6 flex flex-wrap gap-x-5 gap-y-2">
              {ui.toolsPage.badges.map((b) => (
                <li key={b} className="flex items-center gap-1.5 text-[14px] font-medium text-ink-soft">
                  <CheckIcon width={15} height={15} strokeWidth={2.5} className="text-savings" />
                  {b}
                </li>
              ))}
            </ul>
          </Reveal>

          <StaggerGroup className="mt-12 grid gap-5 @xl:grid-cols-2">
            {tools.map((t) => (
              <StaggerItem key={t.slug} className="h-full">
                <ToolCard tool={t} headingLevel="h2" locale={locale} ui={ui} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title={ui.toolsPage.ctaTitle}
            body={ui.toolsPage.ctaBody}
            secondary={{ label: ui.toolsPage.ctaSecondary, href: localePath('/apps', locale) }}
            locale={locale}
            ui={ui}
          />
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
