import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import AppCard from '@/components/AppCard'
import AppIcon from '@/components/AppIcon'
import SectionHeader from '@/components/SectionHeader'
import ToolCard from '@/components/ToolCard'
import PostCard from '@/components/PostCard'
import FaqAccordion from '@/components/FaqAccordion'
import { HomeHeroPhones, Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { ArrowRightIcon, CheckIcon, ShieldIcon, TagIcon, TargetIcon } from '@/components/Icons'
import { getAllPosts } from '@/lib/posts'
import {
  LANGUAGES,
  SITE_LAST_MODIFIED,
  SITE_URL,
  buildPageMetadata,
  fullCanonicalUrl,
  getLanguageOption,
  isValidLocale,
  localePath,
} from '@/i18n/config'
import { getUi } from '@/i18n/loader'
import { getLocalizedApps, getLocalizedTools } from '@/i18n/builders'

export const revalidate = 300

const PILLAR_ICONS = [ShieldIcon, TagIcon, TargetIcon] as const

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.home.seo.title,
    description: ui.home.seo.description,
    barePath: '/',
    locale,
  })
}

export default async function HomePage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const langOpt = getLanguageOption(locale)
  const apps = getLocalizedApps(ui, locale)
  const tools = getLocalizedTools(ui, locale)
  const pulse = apps.find((a) => a.slug === 'pulselog') ?? apps[0]
  const subward = apps.find((a) => a.slug === 'subward') ?? apps[1]
  const stillhum = apps.find((a) => a.slug === 'stillhum') ?? apps[2]
  const posts = getAllPosts(locale).slice(0, 3)
  const canonical = fullCanonicalUrl('/', locale)

  const homeFaq = [
    {
      q: 'What iOS apps does HelpfulBench make?',
      a: 'HelpfulBench builds three local-first iPhone apps in 23 languages: PulseLog: Blood Pressure Log, SubWard: Subscription Tracker (zero bank logins), and StillHum: White Noise Machine (25 offline sleep sounds).',
    },
    {
      q: 'Do HelpfulBench apps require an account or display ads?',
      a: 'No. Every HelpfulBench app opens immediately without sign-up, contains zero ads and zero third-party analytics SDKs, and keeps all personal data privately on your iPhone.',
    },
    {
      q: 'How does HelpfulBench pricing work?',
      a: 'Each app ships with a practical $0 Free tier, an optional Annual Pro plan (PulseLog $6.99/yr, SubWard $10.00/yr, StillHum $8.99/yr with a 7-day free trial), and a pay-once Lifetime Pro unlock with Apple Family Sharing ($12.99 for PulseLog, $14.99 for SubWard, and $14.99 for StillHum).',
    },
  ]

  const orgSchema = {
    '@context': 'https://schema.org',
    '@graph': [
      {
        '@type': 'Organization',
        '@id': `${SITE_URL}/#organization`,
        name: 'HelpfulBench',
        url: SITE_URL,
        logo: {
          '@type': 'ImageObject',
          url: `${SITE_URL}/favicon.png`,
        },
        email: 'support@helpfulbench.com',
        foundingDate: '2025',
        sameAs: ['https://apps.apple.com', 'https://github.com/helpfulbench'],
        description:
          'HelpfulBench is an independent iOS app studio making calm, private, local-first utility apps (PulseLog, SubWard, StillHum) with zero ads, zero mandatory accounts, and pay-once Lifetime Pro options.',
        knowsAbout: [
          'Blood pressure tracking',
          'Subscription & trial tracking',
          'Offline white noise & sleep soundscapes',
          'Local-first iOS apps',
          'Privacy-focused utility software',
        ],
        contactPoint: [
          {
            '@type': 'ContactPoint',
            contactType: 'customer support',
            email: 'support@helpfulbench.com',
            availableLanguage: LANGUAGES.map((l) => l.englishName),
          },
        ],
      },
      {
        '@type': 'WebSite',
        '@id': `${SITE_URL}/#website`,
        url: SITE_URL,
        name: 'HelpfulBench',
        publisher: { '@id': `${SITE_URL}/#organization` },
        inLanguage: langOpt.hreflang,
        potentialAction: {
          '@type': 'SearchAction',
          target: `${SITE_URL}/blog?q={search_term_string}`,
          'query-input': 'required name=search_term_string',
        },
      },
      {
        '@type': 'WebPage',
        '@id': `${canonical}#webpage`,
        url: canonical,
        name: ui.home.seo.title,
        description: ui.home.seo.description,
        isPartOf: { '@id': `${SITE_URL}/#website` },
        about: { '@id': `${SITE_URL}/#organization` },
        author: { '@id': `${SITE_URL}/#organization` },
        datePublished: '2026-12-01',
        dateModified: SITE_LAST_MODIFIED,
        inLanguage: langOpt.hreflang,
      },
      {
        '@type': 'ItemList',
        '@id': `${SITE_URL}/#apps-list`,
        name: 'HelpfulBench iOS Apps & Browser Utilities',
        itemListElement: [
          ...apps.map((a, idx) => ({
            '@type': 'ListItem',
            position: idx + 1,
            item: {
              '@type': 'SoftwareApplication',
              name: a.name,
              operatingSystem: 'iOS 17+',
              applicationCategory: `${a.category}Application`,
              url: `${SITE_URL}${a.href}`,
              description: a.description,
            },
          })),
          ...tools.map((t, idx) => ({
            '@type': 'ListItem',
            position: apps.length + idx + 1,
            item: {
              '@type': 'WebApplication',
              name: t.title,
              operatingSystem: 'Any (web browser)',
              applicationCategory: 'UtilitiesApplication',
              isAccessibleForFree: true,
              url: `${SITE_URL}${t.href}`,
              description: t.body,
            },
          })),
        ],
      },
    ],
  }

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(orgSchema) }} />

      <Header />

      <main>
        {/* Hero */}
        <section aria-labelledby="hero-title" className="mx-auto max-w-[1200px] px-5 pt-14 @3xl:px-10 @3xl:pt-24">
          <div className="mx-auto flex max-w-[920px] flex-col items-center text-center">
            <Reveal immediate y={14} duration={0.52}>
              <p className="inline-flex items-center gap-2.5 rounded-full bg-white py-1.5 pr-4 pl-1.5 text-[13px] font-medium text-ink-soft shadow-[0_2px_12px_-6px_rgba(15,23,42,0.12)] ring-1 ring-line">
                <span className="flex -space-x-1.5">
                  {apps.map((a) => (
                    <AppIcon key={a.slug} app={a} size={22} className="ring-2 ring-white" />
                  ))}
                </span>
                {ui.home.heroBadge}
              </p>
            </Reveal>

            <Reveal immediate delay={0.07} y={20} duration={0.64}>
              <h1
                id="hero-title"
                className="mt-7 text-[44px] leading-[1.03] font-semibold tracking-[-0.045em] text-balance text-ink @3xl:mt-8 @3xl:text-[76px] @3xl:leading-[0.98]"
              >
                {ui.home.heroTitle}
              </h1>
            </Reveal>

            <Reveal immediate delay={0.14} y={16} duration={0.58}>
              <p className="mt-5 max-w-[680px] text-[19px] leading-relaxed text-ink-soft @3xl:mt-7 @3xl:text-[21px]">
                {ui.home.heroSubtitle}
              </p>
            </Reveal>

            <Reveal immediate delay={0.2} y={16} duration={0.58}>
              <div className="mt-8 flex flex-wrap items-center justify-center gap-4 @3xl:mt-10">
                <a
                  href="#apps"
                  className="hb-btn-sheen group inline-flex h-14 items-center gap-2 rounded-full bg-ink px-7 text-[16px] font-medium text-white hover:bg-[#1e293b] hover:shadow-[0_14px_28px_-14px_rgba(15,23,42,0.5)]"
                >
                  {ui.home.seeOurApps}
                  <ArrowRightIcon width={18} height={18} className="transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1" />
                </a>
                <Link
                  href={localePath('/about', locale)}
                  className="hb-btn-sheen inline-flex h-14 items-center rounded-full bg-white px-6 text-[15px] font-medium text-ink ring-1 ring-line hover:ring-line-strong"
                >
                  {ui.home.whyWeBuild}
                </Link>
              </div>
            </Reveal>
          </div>
          <div className="mt-12 @3xl:mt-20">
            <HomeHeroPhones
              stillhum={{ name: stillhum.appStoreTitle ?? stillhum.name, href: stillhum.href, accent: stillhum.accent, accentSoft: stillhum.accentSoft }}
              subward={{ name: subward.appStoreTitle ?? subward.name, href: subward.href, accent: subward.accent, accentSoft: subward.accentSoft }}
              pulse={{ name: pulse.appStoreTitle ?? pulse.name, href: pulse.href, accent: pulse.accent, accentSoft: pulse.accentSoft }}
            />
          </div>
        </section>

        {/* Apps */}
        <section id="apps" aria-labelledby="apps-title" className="mx-auto max-w-[1200px] scroll-mt-20 px-5 py-20 @3xl:px-10 @3xl:py-32">
          <SectionHeader
            id="apps-title"
            eyebrow={ui.home.appsSection.eyebrow}
            title={ui.home.appsSection.title}
            intro={ui.home.appsSection.intro}
            action={{ label: ui.home.appsSection.action, href: localePath('/apps', locale) }}
          />
          <StaggerGroup className="grid gap-5 @3xl:grid-cols-2 @5xl:grid-cols-3">
            {apps.map((a) => (
              <StaggerItem key={a.slug} className="h-full">
                <AppCard app={a} locale={locale} ui={ui} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        {/* Why our apps */}
        <section aria-labelledby="why-title" className="border-y border-line bg-white">
          <div className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10 @3xl:py-32">
            <SectionHeader
              id="why-title"
              align="center"
              eyebrow={ui.home.whySection.eyebrow}
              title={ui.home.whySection.title}
              intro={ui.home.whySection.intro}
            />
            <StaggerGroup className="grid gap-12 @3xl:grid-cols-3 @3xl:gap-0 @3xl:divide-x @3xl:divide-line">
              {ui.home.whySection.pillars.map((pillar, i) => {
                const Icon = PILLAR_ICONS[i] ?? ShieldIcon
                return (
                  <StaggerItem key={pillar.title} className="group @3xl:px-10 @3xl:first:pl-0 @3xl:last:pr-0">
                    <div className="flex items-center justify-between">
                      <span className="grid size-12 place-items-center rounded-2xl bg-ink text-white transition-transform duration-400 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-108 group-hover:-rotate-3">
                        <Icon width={22} height={22} />
                      </span>
                      <span aria-hidden className="font-mono text-[13px] text-line-strong">
                        0{i + 1}
                      </span>
                    </div>
                    <h3 id={`pillar-${i + 1}`} className="mt-7 text-[22px] font-semibold tracking-[-0.02em] text-ink">
                      {pillar.title}
                    </h3>
                    <p className="mt-3 text-[16px] leading-relaxed text-ink-soft">{pillar.body}</p>
                    <ul className="mt-6 space-y-2.5">
                      {pillar.points.map((p) => (
                        <li key={p} className="flex items-center gap-2.5 text-[15px] text-ink">
                          <CheckIcon width={16} height={16} strokeWidth={2.5} className="shrink-0 text-savings" />
                          {p}
                        </li>
                      ))}
                    </ul>
                  </StaggerItem>
                )
              })}
            </StaggerGroup>
          </div>
        </section>

        {/* Browser tools */}
        <section aria-labelledby="tools-title" className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10 @3xl:py-32">
          <SectionHeader
            id="tools-title"
            eyebrow={ui.home.toolsSection.eyebrow}
            title={ui.home.toolsSection.title}
            intro={ui.home.toolsSection.intro}
            action={{ label: ui.home.toolsSection.action, href: localePath('/tools', locale) }}
          />
          <StaggerGroup stagger={0.07} className="grid gap-4 @xl:grid-cols-2 @5xl:grid-cols-4">
            {tools.map((t) => (
              <StaggerItem key={t.slug} className="h-full">
                <ToolCard tool={t} locale={locale} ui={ui} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        {/* Blog */}
        <section aria-labelledby="blog-title" className="mx-auto max-w-[1200px] px-5 pb-20 @3xl:px-10 @3xl:pb-28">
          <SectionHeader
            id="blog-title"
            eyebrow={ui.home.blogSection.eyebrow}
            title={ui.home.blogSection.title}
            action={{ label: ui.home.blogSection.action, href: localePath('/blog', locale) }}
          />
          <StaggerGroup className="grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
            {posts.map((p) => (
              <StaggerItem key={p.slug} className="h-full">
                <PostCard post={p} locale={locale} ui={ui} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        {/* Studio FAQ */}
        <div className="border-t border-line bg-white">
          <FaqAccordion id="studio-faq" title="HelpfulBench questions, answered" items={homeFaq} />
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
