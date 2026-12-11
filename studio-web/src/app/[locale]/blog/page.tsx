import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import WebPageSchema from '@/components/WebPageSchema'
import Breadcrumb from '@/components/Breadcrumb'
import BlogListClient from '@/components/BlogListClient'
import CtaBand from '@/components/CtaBand'
import { getAllPosts } from '@/lib/posts'
import { buildPageMetadata, isValidLocale, localePath } from '@/i18n/config'
import { getUi } from '@/i18n/loader'

export const revalidate = 300

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  const ui = await getUi(locale)
  return buildPageMetadata({
    title: ui.blogPage.seo.title,
    description: ui.blogPage.seo.description,
    barePath: '/blog',
    locale,
  })
}

export default async function BlogIndexPage({ params }: { params: Promise<{ locale: string }> }) {
  const { locale } = await params
  if (!isValidLocale(locale)) notFound()

  const ui = await getUi(locale)
  const posts = getAllPosts(locale)

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <WebPageSchema title={ui.blogPage.seo.title} description={ui.blogPage.seo.description} barePath="/blog" locale={locale} />
      <Header current="Blog" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            ariaLabel={ui.common.breadcrumbAria}
            items={[
              { label: ui.common.home, href: localePath('/', locale) },
              { label: ui.common.blog, href: localePath('/blog', locale) },
            ]}
          />

          <div className="mt-10 max-w-[720px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{ui.blogPage.eyebrow}</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              {ui.blogPage.title}
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              {ui.blogPage.intro}
            </p>
          </div>

          <div className="mt-10">
            <BlogListClient posts={posts} />
          </div>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title={ui.blogPage.ctaTitle}
            body={ui.blogPage.ctaBody}
            secondary={{ label: ui.blogPage.ctaSecondary, href: localePath('/apps', locale) }}
            locale={locale}
            ui={ui}
          />
        </div>
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
