import type { Metadata } from 'next'
import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import { APPS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Contact & Support — HelpfulBench',
  description:
    'Get in touch with HelpfulBench for app support, bug reports, comparison corrections, or press inquiries.',
  alternates: { canonical: '/contact' },
}

export default function ContactPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header />

      <main className="mx-auto w-full max-w-[1200px] px-5 pt-6 pb-24 @3xl:px-10 @3xl:pt-8 @3xl:pb-32">
        <Breadcrumb
          items={[
            { label: 'Home', href: '/' },
            { label: 'Contact', href: '/contact' },
          ]}
        />

        <div className="mt-10 max-w-[720px] @3xl:mt-14">
          <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Contact</p>
          <h1 className="mt-3 text-[40px] leading-[1.06] font-semibold tracking-[-0.04em] text-ink @3xl:text-[56px]">
            Talk directly to the team
          </h1>
          <p className="mt-5 text-[18px] leading-relaxed text-ink-soft">
            We read every support email, feature request, and comparison correction personally and reply within 2 business days.
          </p>
        </div>

        <div className="mt-12 grid gap-6 @3xl:grid-cols-2">
          <section className="rounded-[24px] bg-white p-7 ring-1 ring-line @3xl:p-8">
            <h2 className="text-[20px] font-semibold text-ink">App support &amp; bug reports</h2>
            <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">
              Include your app name, iPhone model, and iOS version if something looks off. No account ID is needed.
            </p>
            <a
              href="mailto:support@helpfulbench.com"
              className="mt-6 inline-flex h-11 items-center rounded-xl bg-ink px-5 text-[14px] font-medium text-white transition-colors hover:bg-[#1e293b]"
            >
              Email support@helpfulbench.com
            </a>
          </section>

          <section className="rounded-[24px] bg-white p-7 ring-1 ring-line @3xl:p-8">
            <h2 className="text-[20px] font-semibold text-ink">Comparison corrections &amp; press</h2>
            <p className="mt-2.5 text-[15px] leading-relaxed text-ink-soft">
              Spotted an outdated competitor price or feature in one of our comparison guides, or writing a review?
            </p>
            <a
              href="mailto:press@helpfulbench.com"
              className="mt-6 inline-flex h-11 items-center rounded-xl bg-canvas px-5 text-[14px] font-medium text-ink ring-1 ring-line transition-colors hover:bg-white hover:ring-line-strong"
            >
              Email press@helpfulbench.com
            </a>
          </section>
        </div>

        <section className="mt-14">
          <h2 className="text-[20px] font-semibold text-ink">Quick self-service support by app</h2>
          <ul className="mt-5 grid gap-4 @3xl:grid-cols-3">
            {APPS.map((a) => (
              <li key={a.slug}>
                <Link
                  href={`/apps/${a.slug}/support`}
                  className="flex items-center gap-4 rounded-[20px] bg-white p-5 ring-1 ring-line transition-colors hover:ring-line-strong"
                >
                  <AppIcon app={a} size={44} />
                  <div>
                    <p className="text-[16px] font-semibold text-ink">{a.name} Support</p>
                    <p className="text-[13px] text-ink-muted">FAQ, backups &amp; restore</p>
                  </div>
                </Link>
              </li>
            ))}
          </ul>
        </section>
      </main>

      <Footer />
    </div>
  )
}
