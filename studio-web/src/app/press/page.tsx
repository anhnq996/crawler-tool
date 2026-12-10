import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import Logo from '@/components/Logo'
import { APPS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Press Kit — HelpfulBench',
  description:
    'Studio boilerplate, app fact sheets, pricing details, and visual identity tokens for journalists and reviewers covering HelpfulBench.',
  alternates: { canonical: '/press' },
}

export default function PressPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          items={[
            { label: 'Home', href: '/' },
            { label: 'Press kit', href: '/press' },
          ]}
        />

        <div className="mt-10 max-w-[760px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Press kit</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            Press &amp; media resources
          </h1>
          <p className="mt-5 text-[18px] leading-relaxed text-ink-soft">
            Everything journalists, newsletters, and reviewers need to cover PulseLog, ClosetCraft, and Kanso. Email{' '}
            <a href="mailto:press@helpfulbench.com" className="font-medium text-ink underline decoration-line-strong underline-offset-4">
              press@helpfulbench.com
            </a>{' '}
            for App Store promo codes or screenshots.
          </p>
        </div>

        <section aria-labelledby="boilerplate" className="mt-12 rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:p-8">
          <h2 id="boilerplate" className="text-[20px] font-semibold text-ink">
            Studio boilerplate
          </h2>
          <p className="mt-3 max-w-[780px] text-[16px] leading-relaxed text-ink-soft">
            HelpfulBench is an independent, self-funded iOS app studio building calm everyday utilities with zero ads, zero required accounts, and 100% on-device data storage. Its lineup includes PulseLog (blood pressure diary), ClosetCraft (private digital closet &amp; outfit planner), and Kanso (subscription &amp; free-trial tracker). Every app offers a practical free tier alongside a pay-once Lifetime Pro upgrade with Family Sharing.
          </p>
        </section>

        <section aria-labelledby="facts" className="mt-12">
          <h2 id="facts" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">
            App fact sheet
          </h2>
          <div className="mt-5 overflow-x-auto rounded-[24px] bg-white ring-1 ring-line">
            <table className="w-full min-w-[640px] border-collapse text-left text-[15px]">
              <thead>
                <tr className="border-b border-line text-[13px] text-ink-muted">
                  <th className="p-5 font-semibold">App</th>
                  <th className="p-5 font-semibold">Category</th>
                  <th className="p-5 font-semibold">Platform</th>
                  <th className="p-5 font-semibold">Pricing</th>
                  <th className="p-5 font-semibold">Highlights</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-line">
                {APPS.map((a) => (
                  <tr key={a.slug}>
                    <td className="p-5">
                      <Link href={a.href} className="flex items-center gap-3 font-semibold text-ink hover:underline">
                        <AppIcon app={a} size={36} />
                        {a.name}
                      </Link>
                    </td>
                    <td className="p-5 text-ink-soft">{a.category}</td>
                    <td className="p-5 text-ink-soft">iPhone (iOS 17+)</td>
                    <td className="p-5 font-medium text-ink">Free + {a.price} Lifetime Pro</td>
                    <td className="p-5 text-ink-soft">{a.short}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </section>

        <section aria-labelledby="brand-marks" className="mt-12">
          <h2 id="brand-marks" className="text-[22px] font-semibold tracking-[-0.02em] text-ink">
            Brand marks &amp; app icons
          </h2>
          <div className="mt-5 grid gap-5 @xl:grid-cols-2 @5xl:grid-cols-4">
            <div className="flex flex-col justify-between rounded-[24px] bg-white p-6 ring-1 ring-line">
              <Logo />
              <div className="mt-6">
                <p className="text-[14px] font-semibold text-ink">HelpfulBench Wordmark</p>
                <p className="font-mono text-[12px] text-ink-muted">Ink #0F172A · Canvas #F6F8FB</p>
              </div>
            </div>
            {APPS.map((a) => (
              <div key={a.slug} className="flex flex-col justify-between rounded-[24px] bg-white p-6 ring-1 ring-line">
                <AppIcon app={a} size={64} />
                <div className="mt-6">
                  <p className="text-[14px] font-semibold text-ink">{a.name} Icon</p>
                  <p className="font-mono text-[12px] text-ink-muted">Accent {a.accent}</p>
                </div>
              </div>
            ))}
          </div>
        </section>
      </main>

      <Footer />
    </div>
  )
}
