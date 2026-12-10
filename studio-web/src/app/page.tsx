import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import AppCard from '@/components/AppCard'
import AppIcon from '@/components/AppIcon'
import SectionHeader from '@/components/SectionHeader'
import ToolCard from '@/components/ToolCard'
import PostCard from '@/components/PostCard'
import { HomeHeroPhones, Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { ArrowRightIcon, CheckIcon, ShieldIcon, TagIcon, TargetIcon } from '@/components/Icons'
import { APPS, TOOLS, appBySlug } from '@/components/data'
import { getAllPosts } from '@/lib/posts'

export const revalidate = 300

export const metadata: Metadata = {
  title: 'HelpfulBench: calm, private iOS apps you pay for once',
  description:
    'HelpfulBench makes calm, private iPhone apps: PulseLog, ClosetCraft, and Kanso. No ads, no accounts, data stays on your device, and you pay once.',
  alternates: { canonical: '/' },
}

const PILLARS = [
  {
    title: 'Private by design',
    body: 'Your entries live on your iPhone. There is no account to create and no server of ours that ever sees your data.',
    points: ['No sign-up or email', 'No analytics or trackers', 'Optional Face ID lock'],
    Icon: ShieldIcon,
  },
  {
    title: 'Pay once',
    body: 'One honest price on the App Store. Every update is included, with free starter tiers and lifetime Pro options.',
    points: ['Family Sharing included', 'Free updates for life', 'No forced subscriptions'],
    Icon: TagIcon,
  },
  {
    title: 'Built for real problems',
    body: 'Each app starts from an everyday frustration we studied in thousands of user reviews, then stays focused on solving just that.',
    points: ['Log something in seconds', 'Works fully offline', 'Export your data anytime'],
    Icon: TargetIcon,
  },
]

const ORG_SCHEMA = {
  '@context': 'https://schema.org',
  '@graph': [
    {
      '@type': 'Organization',
      '@id': 'https://helpfulbench.com/#organization',
      name: 'HelpfulBench',
      url: 'https://helpfulbench.com',
      email: 'support@helpfulbench.com',
      description: 'Independent iOS app studio making calm, private, local-first utility apps with zero ads, zero mandatory accounts, and pay-once Lifetime Pro options.',
      knowsAbout: [
        'Blood pressure tracking',
        'Digital wardrobe & outfit planning',
        'Subscription & free trial tracking',
        'Local-first iOS apps',
        'Privacy-focused utility software',
      ],
      contactPoint: [
        {
          '@type': 'ContactPoint',
          contactType: 'customer support',
          email: 'support@helpfulbench.com',
          availableLanguage: ['English', 'Vietnamese'],
        },
      ],
    },
    {
      '@type': 'WebSite',
      '@id': 'https://helpfulbench.com/#website',
      url: 'https://helpfulbench.com',
      name: 'HelpfulBench',
      publisher: { '@id': 'https://helpfulbench.com/#organization' },
      inLanguage: 'en-US',
    },
    {
      '@type': 'ItemList',
      '@id': 'https://helpfulbench.com/#apps-list',
      name: 'HelpfulBench iOS Apps & Free Browser Tools',
      itemListElement: [
        ...APPS.map((a, idx) => ({
          '@type': 'ListItem',
          position: idx + 1,
          item: {
            '@type': 'SoftwareApplication',
            name: a.name,
            operatingSystem: 'iOS 17+',
            applicationCategory: `${a.category}Application`,
            url: `https://helpfulbench.com${a.href}`,
            description: a.description,
          },
        })),
        ...TOOLS.map((t, idx) => ({
          '@type': 'ListItem',
          position: APPS.length + idx + 1,
          item: {
            '@type': 'WebApplication',
            name: t.title,
            operatingSystem: 'Any (web browser)',
            applicationCategory: 'UtilitiesApplication',
            isAccessibleForFree: true,
            url: `https://helpfulbench.com${t.href}`,
            description: t.body,
          },
        })),
      ],
    },
  ],
}

export default function HomePage() {
  const pulse = appBySlug('pulselog')
  const closet = appBySlug('closetcraft')
  const kanso = appBySlug('kanso')
  const posts = getAllPosts().slice(0, 3)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(ORG_SCHEMA) }} />

      <Header />

      <main>
        {/* Hero */}
        <section aria-labelledby="hero-title" className="mx-auto max-w-[1200px] px-5 pt-14 @3xl:px-10 @3xl:pt-24">
          <div className="mx-auto flex max-w-[920px] flex-col items-center text-center">
            <Reveal immediate y={14} duration={0.52}>
              <p className="inline-flex items-center gap-2.5 rounded-full bg-white py-1.5 pr-4 pl-1.5 text-[13px] font-medium text-ink-soft shadow-[0_2px_12px_-6px_rgba(15,23,42,0.12)] ring-1 ring-line">
                <span className="flex -space-x-1.5">
                  {APPS.map((a) => (
                    <AppIcon key={a.slug} app={a} size={22} className="ring-2 ring-white" />
                  ))}
                </span>
                An independent iOS studio
              </p>
            </Reveal>

            <Reveal immediate delay={0.07} y={20} duration={0.64}>
              <h1
                id="hero-title"
                className="mt-7 text-[44px] leading-[1.03] font-semibold tracking-[-0.045em] text-balance text-ink @3xl:mt-8 @3xl:text-[80px] @3xl:leading-[0.98]"
              >
                Calm, private apps that respect you
              </h1>
            </Reveal>

            <Reveal immediate delay={0.14} y={16} duration={0.58}>
              <p className="mt-5 text-[19px] leading-relaxed text-ink-soft @3xl:mt-7 @3xl:text-[22px]">No ads. No accounts. Pay once.</p>
            </Reveal>

            <Reveal immediate delay={0.2} y={16} duration={0.58}>
              <div className="mt-8 flex flex-wrap items-center justify-center gap-4 @3xl:mt-10">
                <a
                  href="#apps"
                  className="hb-btn-sheen group inline-flex h-14 items-center gap-2 rounded-full bg-ink px-7 text-[16px] font-medium text-white hover:bg-[#1e293b] hover:shadow-[0_14px_28px_-14px_rgba(15,23,42,0.5)]"
                >
                  See our apps
                  <ArrowRightIcon width={18} height={18} className="transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1" />
                </a>
                <Link
                  href="/about"
                  className="hb-btn-sheen inline-flex h-14 items-center rounded-full bg-white px-6 text-[15px] font-medium text-ink ring-1 ring-line hover:ring-line-strong"
                >
                  Why we build this way
                </Link>
              </div>
            </Reveal>
          </div>
          <div className="mt-12 @3xl:mt-20">
            <HomeHeroPhones
              closet={{ accent: closet.accent, accentSoft: closet.accentSoft }}
              kanso={{ accent: kanso.accent, accentSoft: kanso.accentSoft }}
              pulse={{ accent: pulse.accent, accentSoft: pulse.accentSoft }}
            />
          </div>
        </section>

        {/* Apps */}
        <section id="apps" aria-labelledby="apps-title" className="mx-auto max-w-[1200px] scroll-mt-20 px-5 py-20 @3xl:px-10 @3xl:py-32">
          <SectionHeader
            id="apps-title"
            eyebrow="Our apps"
            title="Three small apps for everyday things"
            intro="Each one does a single job well, works offline, and costs less than a couple months of most subscriptions."
            action={{ label: 'All apps', href: '/apps' }}
          />
          <StaggerGroup className="grid gap-5 @3xl:grid-cols-2 @5xl:grid-cols-3">
            {APPS.map((a) => (
              <StaggerItem key={a.slug} className="h-full">
                <AppCard app={a} />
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
              eyebrow="Why our apps"
              title="Software that stays out of your way"
              intro="Three promises behind everything we make."
            />
            <StaggerGroup className="grid gap-12 @3xl:grid-cols-3 @3xl:gap-0 @3xl:divide-x @3xl:divide-line">
              {PILLARS.map(({ title, body, points, Icon }, i) => (
                <StaggerItem key={title} className="group @3xl:px-10 @3xl:first:pl-0 @3xl:last:pr-0">
                  <div className="flex items-center justify-between">
                    <span className="grid size-12 place-items-center rounded-2xl bg-ink text-white transition-transform duration-400 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-108 group-hover:-rotate-3">
                      <Icon width={22} height={22} />
                    </span>
                    <span aria-hidden className="font-mono text-[13px] text-line-strong">
                      0{i + 1}
                    </span>
                  </div>
                  <h3 className="mt-7 text-[22px] font-semibold tracking-[-0.02em] text-ink">{title}</h3>
                  <p className="mt-3 text-[16px] leading-relaxed text-ink-soft">{body}</p>
                  <ul className="mt-6 space-y-2.5">
                    {points.map((p) => (
                      <li key={p} className="flex items-center gap-2.5 text-[15px] text-ink">
                        <CheckIcon width={16} height={16} strokeWidth={2.5} className="shrink-0 text-savings" />
                        {p}
                      </li>
                    ))}
                  </ul>
                </StaggerItem>
              ))}
            </StaggerGroup>
          </div>
        </section>

        {/* Free tools */}
        <section aria-labelledby="tools-title" className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10 @3xl:py-32">
          <SectionHeader
            id="tools-title"
            eyebrow="Free tools"
            title="Handy tools that run in your browser"
            intro="Quick calculators and charts for health, money, and wardrobe questions. No sign-up, and nothing is saved."
            action={{ label: 'All free tools', href: '/tools' }}
          />
          <StaggerGroup stagger={0.07} className="grid gap-4 @xl:grid-cols-2 @5xl:grid-cols-4">
            {TOOLS.map((t) => (
              <StaggerItem key={t.slug} className="h-full">
                <ToolCard tool={t} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        {/* Blog */}
        <section aria-labelledby="blog-title" className="mx-auto max-w-[1200px] px-5 pb-24 @3xl:px-10 @3xl:pb-36">
          <SectionHeader
            id="blog-title"
            eyebrow="From the blog"
            title="Notes on health, money, and owning less"
            action={{ label: 'All posts', href: '/blog' }}
          />
          <StaggerGroup className="grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
            {posts.map((p) => (
              <StaggerItem key={p.slug} className="h-full">
                <PostCard post={p} />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>
      </main>

      <Footer />
    </div>
  )
}
