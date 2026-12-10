import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppCard from '@/components/AppCard'
import { FeatureGrid } from '@/components/FeatureRow'
import CtaBand from '@/components/CtaBand'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { APPS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Our iPhone Apps — PulseLog, ClosetCraft & Kanso',
  description:
    'Explore all calm, private iPhone apps by HelpfulBench: PulseLog blood pressure diary, ClosetCraft digital wardrobe, and Kanso subscription & trial tracker.',
  alternates: { canonical: '/apps' },
}

export default function AppsIndexPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header current="Apps" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-16 @3xl:px-10 @3xl:pt-8 @3xl:pb-24">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Apps', href: '/apps' },
            ]}
          />
          <Reveal immediate y={18} className="mt-10 max-w-[740px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">iPhone Apps</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              Three focused apps, built without ads or accounts
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              Every app starts free so you can test it with your real routine, stores everything on your iPhone, and offers an honest one-time lifetime Pro unlock.
            </p>
          </Reveal>

          <StaggerGroup className="mt-12 space-y-6 @3xl:mt-16">
            {APPS.map((a) => (
              <StaggerItem key={a.slug}>
                <AppCard app={a} headingLevel="h2" showBadge />
                <div className="mt-2.5 flex flex-wrap gap-x-5 gap-y-1 px-4 text-[13px] text-ink-muted">
                  <Link href={`/apps/${a.slug}/privacy`} className="transition-colors hover:text-ink hover:underline">
                    {a.name} Privacy Policy
                  </Link>
                  <Link href={`/apps/${a.slug}/support`} className="transition-colors hover:text-ink hover:underline">
                    {a.name} Support &amp; FAQ
                  </Link>
                </div>
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <section className="border-t border-line bg-white py-20 @3xl:py-24">
          <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
            <Reveal y={18} className="mb-10 max-w-[580px]">
              <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Every app includes</p>
              <h2 className="mt-2 text-[28px] font-semibold tracking-[-0.025em] text-ink @3xl:text-[36px]">
                The same quiet standards across our studio
              </h2>
            </Reveal>
            <FeatureGrid />
          </div>
        </section>

        <div className="py-20">
          <CtaBand
            title="Not sure which tool you need first?"
            body="Try one of our free browser calculators — zero sign-up, zero saved data."
            secondary={{ label: 'Browse free tools', href: '/tools' }}
          />
        </div>
      </main>

      <Footer />
    </div>
  )
}
