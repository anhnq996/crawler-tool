'use client'

import { useState, type ReactNode } from 'react'
import Header from './Header'
import Footer from './Footer'
import Breadcrumb from './Breadcrumb'
import AppStoreBadge from './AppStoreBadge'
import AppCard from './AppCard'
import AppIcon from './AppIcon'
import FeatureRow, { FeatureGrid, PhoneMock } from './FeatureRow'
import FaqAccordion from './FaqAccordion'
import ComparisonTable from './ComparisonTable'
import CtaBand from './CtaBand'
import ToolCard from './ToolCard'
import PostCard from './PostCard'
import SectionHeader from './SectionHeader'
import { APPS, POSTS, TOOLS } from './data'

type Viewport = 'desktop' | 'mobile' | 'both'

const [pulse, subward, stillhum] = APPS

const FAQ = [
  {
    q: 'Do I need to create an account?',
    a: 'No. Every HelpfulBench app works the moment you open it. There is no sign-up, email, or password.',
  },
  {
    q: 'Where is my data stored?',
    a: 'Only on your iPhone. We have no servers that receive your entries. Optional backups use your own iCloud or Files export.',
  },
  {
    q: 'Is it really a one-time purchase?',
    a: 'Yes. You can start free and unlock Lifetime Pro with one purchase on the App Store, including future updates.',
  },
  {
    q: 'Can I use the apps with Family Sharing?',
    a: 'Yes. All Lifetime Pro purchases support App Store Family Sharing, covering up to six family members.',
  },
]

function Frame({ viewport, children, pad = false }: { viewport: Viewport; children: ReactNode; pad?: boolean }) {
  const widths = viewport === 'both' ? [1440, 390] : [viewport === 'desktop' ? 1440 : 390]
  return (
    <div className="flex flex-col gap-6">
      {widths.map((w) => (
        <div key={w}>
          <p className="mb-2 font-mono text-[11px] tracking-wide text-ink-muted uppercase">
            {w === 1440 ? 'Desktop' : 'Mobile'} &middot; {w}px
          </p>
          <div className="overflow-x-auto rounded-2xl border border-line-strong/70 bg-canvas">
            <div className={`@container bg-canvas ${pad ? 'py-10' : ''}`} style={{ width: w }}>
              {children}
            </div>
          </div>
        </div>
      ))}
    </div>
  )
}

function Spec({ id, index, title, notes, children }: { id: string; index: string; title: string; notes: string[]; children: ReactNode }) {
  return (
    <section id={id} aria-labelledby={`${id}-h`} className="scroll-mt-28 border-t border-line py-14">
      <div className="mb-8 grid gap-4 lg:grid-cols-[280px_1fr] lg:gap-12">
        <div>
          <p className="font-mono text-[12px] text-ink-muted">{index}</p>
          <h2 id={`${id}-h`} className="mt-1 text-[24px] font-semibold tracking-[-0.02em]">
            {title}
          </h2>
        </div>
        <ul className="grid gap-x-10 gap-y-1.5 text-[14px] leading-relaxed text-ink-soft md:grid-cols-2">
          {notes.map((n) => (
            <li key={n} className="relative pl-4 before:absolute before:top-[0.6em] before:left-0 before:size-1 before:rounded-full before:bg-line-strong">
              {n}
            </li>
          ))}
        </ul>
      </div>
      {children}
    </section>
  )
}

const SECTIONS = [
  ['tokens', 'Tokens'],
  ['header', 'Header'],
  ['breadcrumb', 'Breadcrumb'],
  ['badge', 'App Store badge'],
  ['card', 'App card'],
  ['feature', 'Feature row'],
  ['cards', 'Tool & post'],
  ['faq', 'FAQ'],
  ['compare', 'Comparison'],
  ['cta', 'CTA band'],
  ['footer', 'Footer'],
] as const

export default function ComponentLibraryView() {
  const [vp, setVp] = useState<Viewport>('desktop')

  return (
    <div className="min-h-screen bg-[#eef1f6]">
      <div className="sticky top-0 z-50 border-b border-line bg-[#eef1f6]/90 backdrop-blur">
        <div className="mx-auto flex max-w-[1560px] flex-wrap items-center justify-between gap-4 px-6 py-3">
          <nav aria-label="Components" className="-mx-1 flex gap-1 overflow-x-auto">
            {SECTIONS.map(([id, label]) => (
              <a key={id} href={`#${id}`} className="shrink-0 rounded-full px-3 py-1.5 text-[13px] font-medium text-ink-soft hover:bg-white hover:text-ink">
                {label}
              </a>
            ))}
          </nav>
          <div role="radiogroup" aria-label="Preview width" className="flex rounded-full bg-white p-1 shadow-[0_0_0_1px_var(--color-line)]">
            {(['desktop', 'mobile', 'both'] as const).map((v) => (
              <button
                key={v}
                type="button"
                role="radio"
                aria-checked={vp === v}
                onClick={() => setVp(v)}
                className={`rounded-full px-4 py-1.5 text-[13px] font-medium capitalize transition-colors ${vp === v ? 'bg-ink text-white' : 'text-ink-soft hover:text-ink'}`}
              >
                {v === 'desktop' ? '1440' : v === 'mobile' ? '390' : 'Both'}
              </button>
            ))}
          </div>
        </div>
      </div>

      <main className="mx-auto max-w-[1560px] px-6 pb-24">
        <header className="py-16">
          <p className="font-mono text-[12px] tracking-wide text-ink-muted uppercase">HelpfulBench &middot; Design system v0.1</p>
          <h1 className="mt-3 max-w-[820px] text-[44px] leading-[1.05] font-semibold tracking-[-0.035em] text-balance md:text-[56px]">
            Shared components for a calm, private app studio
          </h1>
          <p className="mt-5 max-w-[640px] text-[18px] leading-relaxed text-ink-soft">
            The building blocks for every HelpfulBench page. Each component uses container queries, so it adapts to the width it sits in. Pages
            wrap their content in <code className="rounded bg-white px-1.5 py-0.5 text-[15px]">@container</code>.
          </p>
        </header>

        <Spec
          id="tokens"
          index="00"
          title="Tokens"
          notes={[
            'Inter, falling back to SF Pro / system UI. Weights 400, 500, 600 only.',
            'Neutral canvas #F6F8FB, ink #0F172A. Each app keeps its own accent.',
            'Radii: 24px cards, 28–32px bands, full pills. Hairline 1px borders over shadows.',
            'No raster imagery in components: icons and mocks are vector or CSS.',
          ]}
        >
          <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
            {[
              { n: 'Canvas', h: '#F6F8FB', c: 'bg-canvas' },
              { n: 'Ink', h: '#0F172A', c: 'bg-ink' },
              { n: 'Ink muted', h: '#64748B', c: 'bg-ink-muted' },
              { n: 'Line', h: '#E3E8EF', c: 'bg-line' },
            ].map((t) => (
              <div key={t.n} className="rounded-2xl bg-white p-3 shadow-[0_0_0_1px_var(--color-line)]">
                <div className={`h-20 rounded-xl ring-1 ring-black/5 ${t.c}`} />
                <p className="mt-3 text-[14px] font-medium">{t.n}</p>
                <p className="font-mono text-[12px] text-ink-muted">{t.h}</p>
              </div>
            ))}
            {APPS.map((a) => (
              <div key={a.slug} className="flex items-center gap-4 rounded-2xl bg-white p-3 shadow-[0_0_0_1px_var(--color-line)]">
                <AppIcon app={a} size={56} />
                <div>
                  <p className="text-[14px] font-medium">{a.name}</p>
                  <p className="font-mono text-[12px] text-ink-muted">
                    {a.accent}
                    {a.highlight && <span style={{ color: a.highlight.color }}> + {a.highlight.color}</span>}
                  </p>
                </div>
              </div>
            ))}
            <div className="rounded-2xl bg-white p-4 shadow-[0_0_0_1px_var(--color-line)]">
              <p className="text-[40px] leading-none font-semibold tracking-[-0.035em]">Aa</p>
              <p className="mt-3 font-mono text-[12px] leading-relaxed text-ink-muted">H1 56/60 · H2 40/46 · H3 22 · Body 17–18 · Small 13–14</p>
            </div>
          </div>
        </Spec>

        <Spec
          id="header"
          index="01"
          title="Header nav"
          notes={[
            'Apps, Free Tools, Blog, Compare. Active item gets aria-current="page".',
            'Sticky with a translucent canvas background. Collapses to a disclosure menu below 768px.',
            'Logo is inline SVG plus live text, never an image.',
            'Try the menu button in the 390 frame.',
          ]}
        >
          <Frame viewport={vp}>
            <Header current="Apps" sticky={false} />
            <div className="h-24" />
          </Frame>
        </Spec>

        <Spec
          id="breadcrumb"
          index="02"
          title="Breadcrumb"
          notes={['Ordered list inside nav[aria-label=Breadcrumb]. Wraps on mobile.', 'Emits BreadcrumbList JSON-LD automatically.']}
        >
          <Frame viewport={vp} pad>
            <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
              <Breadcrumb
                items={[
                  { label: 'Home', href: '/' },
                  { label: 'Compare', href: '/compare' },
                  { label: 'Bobby & Rocket Money alternative', href: '/compare/bobby-rocket-money-alternative' },
                ]}
              />
            </div>
          </Frame>
        </Spec>

        <Spec
          id="badge"
          index="03"
          title="App Store badge"
          notes={[
            'Live HTML text, so it stays crawlable and sharp. Hidden app name gives each link a unique accessible label.',
            'Dark for light surfaces, light for dark bands. Sizes md (48) and lg (56).',
            'Swap for Apple’s official badge artwork before launch, per App Store marketing guidelines.',
          ]}
        >
          <div className="flex flex-wrap items-center gap-6 rounded-2xl bg-canvas p-8 ring-1 ring-line">
            <AppStoreBadge appName="SubWard" />
            <AppStoreBadge appName="SubWard" size="lg" />
            <AppStoreBadge appName="SubWard" tone="light" />
            <div className="rounded-2xl bg-ink p-5">
              <AppStoreBadge appName="SubWard" tone="light" size="lg" />
            </div>
          </div>
        </Spec>

        <Spec
          id="card"
          index="04"
          title="App card"
          notes={[
            'An article with a heading link; the whole card is clickable via a stretched link.',
            'Responds to its own width: stacked in a grid, horizontal when it spans wide (featured).',
            'Accent is scoped per card with CSS variables. SubWard adds its green savings highlight.',
            'Optional App Store badge in place of “Learn more”.',
          ]}
        >
          <Frame viewport={vp} pad>
            <div className="mx-auto max-w-[1200px] space-y-6 px-5 @3xl:px-10">
              <div className="grid gap-5 @3xl:grid-cols-3">
                {APPS.map((a) => (
                  <AppCard key={a.slug} app={a} />
                ))}
              </div>
              <AppCard app={subward} showBadge />
            </div>
          </Frame>
        </Spec>

        <Spec
          id="feature"
          index="05"
          title="Feature row"
          notes={[
            'Split row with eyebrow, heading, body, checklist and a visual. Alternate with reverse.',
            'The device mock is decorative, text-free CSS. Replace with an optimized AVIF screenshot per app.',
            'Feature grid presents the four brand values as one bordered set.',
            'Heading level is configurable so pages keep a clean outline.',
          ]}
        >
          <Frame viewport={vp}>
            <FeatureRow
              eyebrow="PulseLog"
              title="Spot patterns without handing over your health data"
              body="Log a reading in two taps. Weekly trends appear on your device, calculated on your device."
              points={['Works fully offline', 'Export to CSV whenever you want', 'Face ID lock built in']}
              accent={pulse.accent}
              accentSoft={pulse.accentSoft}
              visual={<PhoneMock accent={pulse.accent} accentSoft={pulse.accentSoft} kind="chart" />}
            />
            <FeatureRow
              reverse
              eyebrow="StillHum"
              title="Blend 50 offline sleep sounds with zero ads"
              body="Combine procedural DSP noise colors with stereo field recordings and smooth S-curve sleep timers."
              points={['12 pure DSP + 38 CC0 field recordings', 'Per-channel 3-band Tone EQ', 'Works 100% offline on flights']}
              accent={stillhum.accent}
              accentSoft={stillhum.accentSoft}
              visual={<PhoneMock accent={stillhum.accent} accentSoft={stillhum.accentSoft} kind="grid" />}
            />
            <div className="mx-auto max-w-[1200px] px-5 pb-16 @3xl:px-10 @3xl:pb-24">
              <FeatureGrid />
            </div>
          </Frame>
        </Spec>

        <Spec
          id="cards"
          index="05b"
          title="Section header, tool card, post card"
          notes={[
            'Section header: eyebrow, h2, intro and an optional view-all link.',
            'Tool card links to a free web tool and credits the related app.',
            'Post card is typographic, with no thumbnail, and uses a real time element.',
          ]}
        >
          <Frame viewport={vp} pad>
            <div className="mx-auto max-w-[1200px] space-y-14 px-5 @3xl:px-10">
              <div>
                <SectionHeader id="lib-tools" eyebrow="Free tools" title="Handy tools that run in your browser" action={{ label: 'All free tools', href: '/tools' }} />
                <div className="grid gap-4 @xl:grid-cols-2 @5xl:grid-cols-4">
                  {TOOLS.map((t) => (
                    <ToolCard key={t.slug} tool={t} />
                  ))}
                </div>
              </div>
              <div className="grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
                {POSTS.map((p) => (
                  <PostCard key={p.slug} post={p} />
                ))}
              </div>
            </div>
          </Frame>
        </Spec>

        <Spec
          id="faq"
          index="06"
          title="FAQ accordion"
          notes={[
            'Native details/summary: works without JavaScript and answers stay in the HTML.',
            'Each question is an h3 under the section h2. Emits FAQPage JSON-LD (once per page).',
          ]}
        >
          <Frame viewport={vp}>
            <FaqAccordion
              items={FAQ}
              intro="Straight answers about privacy, pricing, and how our apps work."
              withSchema={false}
            />
          </Frame>
        </Spec>

        <Spec
          id="compare"
          index="07"
          title="Comparison table"
          notes={[
            'Real table with caption and scoped row and column headers.',
            'Every mark is an icon plus visible text, never color alone.',
            'Highlighted column uses the app accent. Scrolls sideways on mobile with a sticky first column.',
          ]}
        >
          <Frame viewport={vp} pad>
            <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
              <ComparisonTable
                caption="SubWard compared with typical bank-linked subscription trackers"
                accent={subward.accent}
                accentSoft={subward.accentSoft}
                columns={[{ name: 'SubWard', note: 'HelpfulBench', highlight: true }, { name: 'Typical tracker', note: 'Bank-linked, subscription' }]}
                rows={[
                  { label: 'Price', cells: ['Starter $0, or $14.99 once', '$4–10 / month'] },
                  { label: 'Ads', cells: [{ mark: 'yes', text: 'None' }, { mark: 'partial', text: 'Some tiers' }] },
                  { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Email + password' }] },
                  { label: 'Where data lives', cells: [{ mark: 'yes', text: 'On your iPhone' }, { mark: 'no', text: 'Company servers' }] },
                  { label: 'Bank login', cells: [{ mark: 'yes', text: 'Never asked' }, { mark: 'no', text: 'Often required' }] },
                ]}
              />
            </div>
          </Frame>
        </Spec>

        <Spec
          id="cta"
          index="08"
          title="CTA band"
          notes={[
            'Three variants: ink (default), accent (app pages), soft (inline).',
            'Repeats the three trust points beside the App Store badge.',
          ]}
        >
          <Frame viewport={vp} pad>
            <div className="space-y-6">
              <CtaBand
                title="Calm apps you buy once and keep"
                body="No ads, no accounts, no subscriptions. Just good tools that respect your attention."
                secondary={{ label: 'Browse all apps', href: '/apps' }}
              />
              <CtaBand
                variant="accent"
                appName="SubWard"
                accent={subward.accent}
                title="Never pay for a forgotten trial again"
                body="Starter tier up to 5 active items, or $14.99 once for Lifetime Pro with Family Sharing."
              />
              <CtaBand
                variant="soft"
                appName="StillHum"
                accent={stillhum.accent}
                accentSoft={stillhum.accentSoft}
                title="Sleep through the night with 50 offline sounds"
              />
            </div>
          </Frame>
        </Spec>

        <Spec
          id="footer"
          index="09"
          title="Footer"
          notes={[
            'Lists every app with its icon and category, plus Free Tools, Compare, and Studio links for internal linking.',
            'Each column is a labelled nav landmark.',
          ]}
        >
          <Frame viewport={vp}>
            <Footer />
          </Frame>
        </Spec>
      </main>
    </div>
  )
}
