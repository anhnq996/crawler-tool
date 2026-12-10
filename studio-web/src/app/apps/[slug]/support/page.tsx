import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import FaqAccordion from '@/components/FaqAccordion'
import { SUPPORT_DOCS } from '@/content'

export function generateStaticParams() {
  return Object.keys(SUPPORT_DOCS).map((slug) => ({ slug }))
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params
  const doc = SUPPORT_DOCS[slug]
  if (!doc) return {}
  return {
    title: `${doc.app.name} Support & FAQ`,
    description: doc.intro,
    alternates: { canonical: `/apps/${slug}/support` },
  }
}

export default async function AppSupportPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const doc = SUPPORT_DOCS[slug]
  if (!doc) notFound()

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header current="Apps" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-12 @3xl:px-10 @3xl:pt-8">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Apps', href: '/apps' },
              { label: doc.app.name, href: `/apps/${slug}` },
              { label: 'Support', href: `/apps/${slug}/support` },
            ]}
          />

          <div className="mt-10 grid gap-8 @5xl:grid-cols-[minmax(0,1fr)_340px] @5xl:items-start @3xl:mt-14">
            <div className="max-w-[700px]">
              <div className="flex items-center gap-3">
                <AppIcon app={doc.app} size={40} />
                <span className="text-[14px] font-medium text-ink-muted">{doc.app.name}</span>
              </div>
              <h1 className="mt-5 text-[36px] leading-[1.08] font-semibold tracking-[-0.035em] text-ink @3xl:text-[52px]">
                {doc.app.name} Support
              </h1>
              <p className="mt-4 text-[18px] leading-relaxed text-ink-soft">{doc.intro}</p>
            </div>

            <aside className="rounded-[24px] bg-white p-6 ring-1 ring-line @3xl:p-7">
              <h2 className="text-[18px] font-semibold text-ink">Need personal help?</h2>
              <p className="mt-2 text-[15px] leading-relaxed text-ink-soft">
                Email us directly and include your iPhone model and iOS version. We reply within 2 business days.
              </p>
              <a
                href={`mailto:${doc.email}?subject=${encodeURIComponent(`${doc.app.name} Support`)}`}
                className="mt-5 inline-flex h-11 items-center justify-center rounded-xl bg-ink px-5 text-[14px] font-medium text-white transition-colors hover:bg-[#1e293b]"
              >
                Email {doc.email}
              </a>
              <p className="mt-4 border-t border-line pt-4 text-[13px] text-ink-muted">
                Looking for privacy details?{' '}
                <Link href={`/apps/${slug}/privacy`} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
                  Read {doc.app.name} Privacy Policy
                </Link>
              </p>
            </aside>
          </div>
        </section>

        <div className="border-t border-line bg-white">
          {doc.groups.map((g, i) => (
            <div key={g.title} className={i > 0 ? 'border-t border-line' : undefined}>
              <FaqAccordion title={g.title} items={g.items} withSchema={i === 0} />
            </div>
          ))}
        </div>
      </main>

      <Footer />
    </div>
  )
}
