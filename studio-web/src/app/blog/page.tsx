import type { Metadata } from 'next'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import BlogListClient from '@/components/BlogListClient'
import CtaBand from '@/components/CtaBand'
import { POSTS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Blog — Notes on Health, Money & Owning Less',
  description:
    'Practical, calm guides from Kanso Studio: taking accurate blood pressure readings, auditing forgotten subscriptions, and building a capsule wardrobe.',
  alternates: { canonical: '/blog' },
}

export default function BlogIndexPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header current="Blog" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Blog', href: '/blog' },
            ]}
          />

          <div className="mt-10 max-w-[720px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Blog</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              Guides &amp; quiet ideas
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              Practical checklists on tracking health, cutting recurring subscription bloat, and getting more wear out of your closet.
            </p>
          </div>

          <div className="mt-10">
            <BlogListClient posts={POSTS} />
          </div>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title="Built around real everyday routines"
            body="Explore our three private iPhone apps — no ads, no accounts, pay once."
            secondary={{ label: 'Browse apps', href: '/apps' }}
          />
        </div>
      </main>

      <Footer />
    </div>
  )
}
