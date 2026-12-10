import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { CheckIcon } from '@/components/Icons'
import { APPS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Privacy Policy — HelpfulBench',
  description:
    'HelpfulBench privacy pledge for our website and iOS apps: zero trackers, zero third-party cookies, and on-device storage.',
  alternates: { canonical: '/privacy' },
}

export default function StudioPrivacyPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          items={[
            { label: 'Home', href: '/' },
            { label: 'Privacy', href: '/privacy' },
          ]}
        />

        <div className="mt-10 max-w-[760px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Privacy</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            HelpfulBench Privacy Policy
          </h1>
          <p className="mt-4 text-[18px] leading-relaxed text-ink-soft">
            Our business model is simple: we sell straightforward iOS apps rather than personal data or ad impressions.
          </p>
        </div>

        <ul className="mt-8 grid max-w-[820px] gap-3 rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:grid-cols-3">
          {['No advertising SDKs', 'No tracking cookies on this site', 'App entries stay on your iPhone'].map((item) => (
            <li key={item} className="flex items-start gap-2.5 text-[14px] font-medium text-ink">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-savings-soft text-savings">
                <CheckIcon width={12} height={12} strokeWidth={3} />
              </span>
              {item}
            </li>
          ))}
        </ul>

        <article className="mt-12 max-w-[720px] space-y-8">
          <section>
            <h2 className="text-[22px] font-semibold tracking-[-0.02em] text-ink">This website &amp; browser tools</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">
              helpfulbench.com uses no third-party advertising trackers, behavioral profiling scripts, or invasive cookies. Everything you type into our free web calculators (blood pressure readings, subscriptions, trial dates, or clothing costs) runs locally inside your browser and is cleared when you close or refresh the tab.
            </p>
          </section>

          <section>
            <h2 className="text-[22px] font-semibold tracking-[-0.02em] text-ink">Email correspondence</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">
              If you email us for support or press inquiries at support@helpfulbench.com, we use your email address solely to reply to your message and never share or sell it.
            </p>
          </section>

          <section>
            <h2 className="text-[22px] font-semibold tracking-[-0.02em] text-ink">Dedicated app privacy policies</h2>
            <p className="mt-3 text-[17px] leading-[1.7] text-ink-soft">
              Each iOS app has its own App Store privacy policy covering on-device storage, Apple Vision scanning, HealthKit, and StoreKit purchases:
            </p>
            <ul className="mt-5 grid gap-3">
              {APPS.map((a) => (
                <li key={a.slug}>
                  <Link
                    href={`/apps/${a.slug}/privacy`}
                    className="flex items-center gap-4 rounded-2xl bg-white p-4 ring-1 ring-line transition-colors hover:ring-line-strong"
                  >
                    <AppIcon app={a} size={40} />
                    <div>
                      <p className="text-[15px] font-semibold text-ink">{a.name} Privacy Policy</p>
                      <p className="text-[13px] text-ink-muted">/apps/{a.slug}/privacy</p>
                    </div>
                  </Link>
                </li>
              ))}
            </ul>
          </section>
        </article>
      </main>

      <Footer />
    </div>
  )
}
