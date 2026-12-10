import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import AppCard from '@/components/AppCard'
import AppIcon from '@/components/AppIcon'
import SectionHeader from '@/components/SectionHeader'
import ToolCard from '@/components/ToolCard'
import PostCard from '@/components/PostCard'
import { PhoneScreen } from '@/components/FeatureRow'
import { ArrowRightIcon, CheckIcon, ShieldIcon, TagIcon, TargetIcon } from '@/components/Icons'
import { APPS, POSTS, TOOLS, appBySlug } from '@/components/data'

export const metadata: Metadata = {
  title: 'Kanso Studio: calm, private iOS apps you pay for once',
  description:
    'Kanso Studio makes calm, private iPhone apps: PulseLog, ClosetCraft, and Kanso. No ads, no accounts, data stays on your device, and you pay once.',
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
  '@type': 'Organization',
  name: 'Kanso Studio',
  url: 'https://kanso.studio',
  description: 'Indie studio making calm, private, pay-once iOS apps.',
}

function HeroVisual() {
  const pulse = appBySlug('pulselog')
  const closet = appBySlug('closetcraft')
  const kanso = appBySlug('kanso')
  return (
    <div
      aria-hidden
      className="relative h-[300px] overflow-hidden rounded-[28px] bg-gradient-to-b from-white to-[#ECF0F6] ring-1 ring-line @3xl:h-[500px] @3xl:rounded-[36px]"
    >
      <div className="absolute top-[30%] left-[18%] size-[45%] rounded-full blur-3xl" style={{ background: closet.accent, opacity: 0.09 }} />
      <div className="absolute top-[20%] left-[30%] size-[40%] rounded-full blur-3xl" style={{ background: kanso.accent, opacity: 0.1 }} />
      <div className="absolute top-[35%] right-[16%] size-[40%] rounded-full blur-3xl" style={{ background: '#15803D', opacity: 0.07 }} />
      <div className="absolute inset-x-0 bottom-0 flex translate-y-[24%] items-end justify-center">
        <PhoneScreen
          accent={closet.accent}
          accentSoft={closet.accentSoft}
          kind="grid"
          className="-mr-5 w-[112px] translate-y-[8%] -rotate-[8deg] @3xl:-mr-10 @3xl:w-[224px]"
        />
        <PhoneScreen accent={kanso.accent} accentSoft={kanso.accentSoft} kind="list" className="relative z-10 w-[136px] @3xl:w-[264px]" />
        <PhoneScreen
          accent={pulse.accent}
          accentSoft={pulse.accentSoft}
          kind="chart"
          className="-ml-5 w-[112px] translate-y-[8%] rotate-[8deg] @3xl:-ml-10 @3xl:w-[224px]"
        />
      </div>
    </div>
  )
}

export default function HomePage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(ORG_SCHEMA) }} />

      <Header />

      <main>
        {/* Hero */}
        <section aria-labelledby="hero-title" className="mx-auto max-w-[1200px] px-5 pt-14 @3xl:px-10 @3xl:pt-24">
          <div className="mx-auto flex max-w-[920px] flex-col items-center text-center">
            <p className="inline-flex items-center gap-2.5 rounded-full bg-white py-1.5 pr-4 pl-1.5 text-[13px] font-medium text-ink-soft ring-1 ring-line">
              <span className="flex -space-x-1.5">
                {APPS.map((a) => (
                  <AppIcon key={a.slug} app={a} size={22} className="ring-2 ring-white" />
                ))}
              </span>
              An independent iOS studio
            </p>
            <h1
              id="hero-title"
              className="mt-7 text-[44px] leading-[1.03] font-semibold tracking-[-0.045em] text-balance text-ink @3xl:mt-8 @3xl:text-[80px] @3xl:leading-[0.98]"
            >
              Calm, private apps that respect you
            </h1>
            <p className="mt-5 text-[19px] leading-relaxed text-ink-soft @3xl:mt-7 @3xl:text-[22px]">No ads. No accounts. Pay once.</p>
            <div className="mt-8 flex flex-wrap items-center justify-center gap-4 @3xl:mt-10">
              <a
                href="#apps"
                className="group inline-flex h-14 items-center gap-2 rounded-full bg-ink px-7 text-[16px] font-medium text-white transition-colors hover:bg-[#1e293b]"
              >
                See our apps
                <ArrowRightIcon width={18} height={18} className="transition-transform group-hover:translate-x-0.5" />
              </a>
              <Link
                href="/about"
                className="inline-flex h-14 items-center rounded-full bg-white px-6 text-[15px] font-medium text-ink ring-1 ring-line transition-colors hover:ring-line-strong"
              >
                Why we build this way
              </Link>
            </div>
          </div>
          <div className="mt-12 @3xl:mt-20">
            <HeroVisual />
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
          <ul className="grid gap-5 @3xl:grid-cols-2 @5xl:grid-cols-3">
            {APPS.map((a) => (
              <li key={a.slug}>
                <AppCard app={a} />
              </li>
            ))}
          </ul>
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
            <ul className="grid gap-12 @3xl:grid-cols-3 @3xl:gap-0 @3xl:divide-x @3xl:divide-line">
              {PILLARS.map(({ title, body, points, Icon }, i) => (
                <li key={title} className="@3xl:px-10 @3xl:first:pl-0 @3xl:last:pr-0">
                  <div className="flex items-center justify-between">
                    <span className="grid size-12 place-items-center rounded-2xl bg-ink text-white">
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
                </li>
              ))}
            </ul>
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
          <ul className="grid gap-4 @xl:grid-cols-2 @5xl:grid-cols-4">
            {TOOLS.map((t) => (
              <li key={t.slug}>
                <ToolCard tool={t} />
              </li>
            ))}
          </ul>
        </section>

        {/* Blog */}
        <section aria-labelledby="blog-title" className="mx-auto max-w-[1200px] px-5 pb-24 @3xl:px-10 @3xl:pb-36">
          <SectionHeader
            id="blog-title"
            eyebrow="From the blog"
            title="Notes on health, money, and owning less"
            action={{ label: 'All posts', href: '/blog' }}
          />
          <ul className="grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
            {POSTS.map((p) => (
              <li key={p.slug}>
                <PostCard post={p} />
              </li>
            ))}
          </ul>
        </section>
      </main>

      <Footer />
    </div>
  )
}
