import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { CompetitorTile } from '@/components/compare/Contender'
import { ArrowRightIcon } from '@/components/Icons'
import CtaBand from '@/components/CtaBand'
import { COMPARE_CONTENT } from '@/content'

export const metadata: Metadata = {
  title: 'App Comparisons — Honest Guides Without Affiliate Bias',
  description:
    'Side-by-side comparisons of PulseLog, ClosetCraft, and Kanso against cloud health apps, subscription closets, and bank-linked trackers.',
  alternates: { canonical: '/compare' },
}

export default function CompareIndexPage() {
  const entries = Object.entries(COMPARE_CONTENT)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header current="Compare" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Compare', href: '/compare' },
            ]}
          />

          <div className="mt-10 max-w-[760px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Compare</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              Honest comparisons, including when not to pick us
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              Every guide lays out pricing, privacy, offline support, and where competitors genuinely fit better.
            </p>
          </div>

          <ul className="mt-12 grid gap-6 @3xl:grid-cols-3">
            {entries.map(([slug, c]) => (
              <li key={slug}>
                <article className="group relative flex h-full flex-col rounded-[24px] bg-white p-6 shadow-[0_0_0_1px_var(--color-line)] transition-shadow hover:shadow-[0_0_0_1px_var(--color-line-strong),0_18px_40px_-24px_rgba(15,23,42,0.2)] @3xl:p-7">
                  <div className="flex items-center gap-2.5">
                    <AppIcon app={c.app} size={40} />
                    <span className="text-[13px] font-medium text-ink-muted">vs</span>
                    {c.competitors.map((comp) => (
                      <CompetitorTile key={comp.name} c={comp} size={40} />
                    ))}
                  </div>
                  <p className="mt-5 text-[12px] font-semibold tracking-[0.06em] uppercase" style={{ color: c.app.accent }}>
                    {c.app.name}
                  </p>
                  <h2 className="mt-2 text-[20px] leading-snug font-semibold tracking-[-0.02em] text-ink">
                    <Link href={`/compare/${slug}`} className="after:absolute after:inset-0 group-hover:underline">
                      {c.hero.title}
                    </Link>
                  </h2>
                  <p className="mt-3 text-[15px] leading-relaxed text-ink-soft">{c.hero.intro}</p>
                  <div className="mt-auto flex items-center justify-between pt-6 text-[14px] font-medium text-ink">
                    <span>Updated {c.hero.updated.label}</span>
                    <ArrowRightIcon width={16} height={16} className="transition-transform group-hover:translate-x-0.5" />
                  </div>
                </article>
              </li>
            ))}
          </ul>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title="Prefer testing things firsthand?"
            body="All three Kanso Studio apps have generous free tiers — try them on your iPhone with zero account required."
            secondary={{ label: 'Browse apps', href: '/apps' }}
          />
        </div>
      </main>

      <Footer />
    </div>
  )
}
