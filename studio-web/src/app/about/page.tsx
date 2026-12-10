import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { FeatureGrid } from '@/components/FeatureRow'
import CtaBand from '@/components/CtaBand'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { APPS } from '@/components/data'

export const metadata: Metadata = {
  title: 'About HelpfulBench — How We Build Apps',
  description:
    'HelpfulBench is an independent app studio making calm, local-first iPhone utilities with zero ads, zero forced accounts, and honest pay-once Pro pricing.',
  alternates: { canonical: '/about' },
}

export default function AboutPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-16 @3xl:px-10 @3xl:pt-8 @3xl:pb-24">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'About', href: '/about' },
            ]}
          />

          <Reveal immediate y={18} className="mt-10 max-w-[760px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">About</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              We build small software that respects your attention
            </h1>
            <p className="mt-6 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              Every HelpfulBench app starts by reading hundreds of 1-star and 2-star reviews on everyday utilities — blood pressure logs, digital closets, and subscription trackers — to fix the exact things users are tired of.
            </p>
          </Reveal>

          <StaggerGroup className="mt-12 grid gap-5 @3xl:grid-cols-3">
            {[
              {
                step: '01',
                title: 'Study real complaints',
                body: 'People rarely complain about missing AI buzzwords. They complain about full-screen ads, forced sign-ups, and paywalls on basic tools.',
              },
              {
                step: '02',
                title: 'Keep everything on-device',
                body: 'Apple Vision, SwiftData, and HealthKit let us run OCR, background removal, and analytics directly on your iPhone with zero servers.',
              },
              {
                step: '03',
                title: 'Offer honest ownership',
                body: 'Generous free tiers so you can test the real workflow, paired with a single pay-once lifetime Pro unlock with Family Sharing.',
              },
            ].map((s) => (
              <StaggerItem key={s.step} className="h-full">
                <div className="hb-card-lift h-full rounded-[24px] bg-white p-7 shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_18px_36px_-22px_rgba(15,23,42,0.16)]">
                  <span className="font-mono text-[13px] text-ink-muted">{s.step}</span>
                  <h2 className="mt-4 text-[20px] font-semibold tracking-[-0.015em] text-ink">{s.title}</h2>
                  <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">{s.body}</p>
                </div>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <section className="border-y border-line bg-white py-20 @3xl:py-24">
          <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
            <Reveal y={18}>
              <h2 className="mb-8 text-[28px] font-semibold tracking-[-0.025em] text-ink @3xl:text-[36px]">Our four promises</h2>
            </Reveal>
            <FeatureGrid />
          </div>
        </section>

        <section className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10">
          <Reveal y={16}>
            <h2 className="text-[24px] font-semibold tracking-[-0.02em] text-ink">Apps in our studio</h2>
          </Reveal>
          <StaggerGroup className="mt-6 grid gap-4 @3xl:grid-cols-3">
            {APPS.map((a) => (
              <StaggerItem key={a.slug}>
                <Link
                  href={a.href}
                  className="hb-card-lift flex items-center gap-4 rounded-[20px] bg-white p-5 shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_16px_32px_-20px_rgba(15,23,42,0.16)]"
                >
                  <AppIcon app={a} size={48} />
                  <div>
                    <p className="text-[16px] font-semibold text-ink">{a.name}</p>
                    <p className="text-[14px] text-ink-muted">{a.short}</p>
                  </div>
                </Link>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title="Questions or feedback?"
            body="We are an independent studio and read every message ourselves."
            secondary={{ label: 'Contact us', href: '/contact' }}
          />
        </div>
      </main>

      <Footer />
    </div>
  )
}
