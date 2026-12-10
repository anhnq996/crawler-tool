import type { Metadata } from 'next'
import Link from 'next/link'
import { notFound } from 'next/navigation'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import AppIcon from '@/components/AppIcon'
import AppStoreBadge from '@/components/AppStoreBadge'
import FaqAccordion from '@/components/FaqAccordion'
import PostCard from '@/components/PostCard'
import { ArrowRightIcon } from '@/components/Icons'
import { getAllPosts, getAllPostSlugs, getPostBySlug } from '@/lib/posts'

export const dynamicParams = true
export const revalidate = 300

export function generateStaticParams() {
  return getAllPostSlugs().map((slug) => ({ slug }))
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params
  const article = getPostBySlug(slug)
  if (!article) return {}
  const cover = article.post.coverImage
  return {
    title: article.seo.title,
    description: article.seo.description,
    alternates: { canonical: `/blog/${slug}` },
    openGraph: {
      title: article.seo.title,
      description: article.seo.description,
      type: 'article',
      ...(cover ? { images: [{ url: cover, alt: article.post.coverAlt ?? article.post.title }] } : {}),
    },
    ...(cover
      ? {
          twitter: {
            card: 'summary_large_image',
            images: [cover],
          },
        }
      : {}),
  }
}

const fmtDate = (d: string) =>
  new Date(d + 'T00:00:00').toLocaleDateString('en-US', { month: 'long', day: 'numeric', year: 'numeric' })

export default async function BlogArticlePage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const article = getPostBySlug(slug)
  if (!article) notFound()

  const { post, app } = article
  const related = getAllPosts()
    .filter((p) => p.slug !== slug)
    .slice(0, 2)

  const fullCoverUrl = post.coverImage
    ? post.coverImage.startsWith('http')
      ? post.coverImage
      : `https://helpfulbench.com${post.coverImage}`
    : undefined

  const plainWordCount = article.contentHtml
    .replace(/<[^>]+>/g, ' ')
    .trim()
    .split(/\s+/)
    .filter(Boolean).length

  const schema = {
    '@context': 'https://schema.org',
    '@type': 'Article',
    headline: post.title,
    description: article.seo.description,
    datePublished: post.date,
    dateModified: post.date,
    articleSection: post.category,
    wordCount: plainWordCount,
    mainEntityOfPage: `https://helpfulbench.com${post.href}`,
    about: {
      '@type': 'SoftwareApplication',
      name: app.name,
      url: `https://helpfulbench.com${app.href}`,
    },
    author: { '@type': 'Organization', name: 'HelpfulBench', url: 'https://helpfulbench.com' },
    publisher: { '@type': 'Organization', name: 'HelpfulBench', url: 'https://helpfulbench.com' },
    ...(fullCoverUrl ? { image: fullCoverUrl } : {}),
  }

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />

      <Header current="Blog" />

      <main>
        <article className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Blog', href: '/blog' },
              { label: post.title, href: post.href },
            ]}
          />

          <header className="mt-10 max-w-[780px] @3xl:mt-14">
            <p className="flex items-center gap-2 text-[13px] font-semibold uppercase" style={{ color: app.accent }}>
              <span>{post.category}</span>
              <span aria-hidden className="text-line-strong">
                &middot;
              </span>
              <span className="font-medium text-ink-muted normal-case">{post.readTime}</span>
            </p>
            <h1 className="mt-4 text-[36px] leading-[1.06] font-semibold tracking-[-0.035em] text-balance text-ink @3xl:text-[56px]">
              {post.title}
            </h1>
            <p className="mt-5 text-[19px] leading-relaxed text-ink-soft">{article.intro}</p>
            <p className="mt-5 text-[14px] text-ink-muted">
              By HelpfulBench &middot; Published <time dateTime={post.date}>{fmtDate(post.date)}</time>
            </p>
            {post.coverImage && (
              <figure className="mt-8">
                <img
                  src={post.coverImage}
                  alt={post.coverAlt ?? post.title}
                  decoding="async"
                  className="w-full rounded-[24px] border border-line bg-white object-cover"
                />
              </figure>
            )}
          </header>

          <div className="mt-12 grid gap-12 border-t border-line pt-12 @5xl:grid-cols-[230px_minmax(0,720px)] @5xl:gap-16">
            <aside className="@5xl:sticky @5xl:top-28 @5xl:self-start">
              {(article.toc.length > 0 || article.faq.length > 0) && (
                <>
                  <p className="mb-3 text-[12px] font-semibold tracking-[0.08em] text-ink uppercase">Contents</p>
                  <ol className="space-y-1">
                    {article.toc.map((s) => (
                      <li key={s.id}>
                        <a
                          href={`#${s.id}`}
                          className="block rounded-lg px-2.5 py-1.5 text-[14px] text-ink-muted transition-colors hover:bg-white hover:text-ink"
                        >
                          {s.title}
                        </a>
                      </li>
                    ))}
                    {article.faq.length > 0 && (
                      <li>
                        <a
                          href="#faq"
                          className="block rounded-lg px-2.5 py-1.5 text-[14px] text-ink-muted transition-colors hover:bg-white hover:text-ink"
                        >
                          Frequently asked questions
                        </a>
                      </li>
                    )}
                  </ol>
                </>
              )}
            </aside>

            <div className="space-y-12">
              <div className="hb-prose" dangerouslySetInnerHTML={{ __html: article.contentHtml }} />

              {article.inlineCta && (
                <aside className="rounded-[24px] p-6 @3xl:p-8" style={{ background: app.accentSoft }}>
                  <div className="flex flex-col gap-5 @xl:flex-row @xl:items-center">
                    <AppIcon app={app} size={56} />
                    <div className="flex-1">
                      <p className="text-[12px] font-semibold tracking-[0.08em] uppercase" style={{ color: app.accent }}>
                        {app.name} for iPhone
                      </p>
                      <h2 className="mt-1 text-[20px] font-semibold text-ink">{article.inlineCta.title}</h2>
                      <p className="mt-1.5 text-[15px] leading-relaxed text-ink-soft">{article.inlineCta.body}</p>
                    </div>
                    <AppStoreBadge href={app.appStoreUrl} appName={app.name} />
                  </div>
                  {article.inlineCta.toolLink && (
                    <div className="mt-5 border-t border-black/10 pt-4">
                      <Link
                        href={article.inlineCta.toolLink.href}
                        className="inline-flex items-center gap-1.5 text-[14px] font-semibold text-ink hover:underline"
                      >
                        {article.inlineCta.toolLink.label}
                        <ArrowRightIcon width={15} height={15} />
                      </Link>
                    </div>
                  )}
                </aside>
              )}

              {article.faq.length > 0 && (
                <div className="border-t border-line pt-10">
                  <FaqAccordion id="faq" flush items={article.faq} />
                </div>
              )}
            </div>
          </div>
        </article>

        {related.length > 0 && (
          <section aria-labelledby="more-posts" className="border-t border-line bg-white py-16 @3xl:py-24">
            <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
              <h2 id="more-posts" className="text-[24px] font-semibold tracking-[-0.02em] text-ink @3xl:text-[30px]">
                More from the blog
              </h2>
              <ul className="mt-8 grid gap-10 @3xl:grid-cols-2 @3xl:gap-8">
                {related.map((p) => (
                  <li key={p.slug}>
                    <PostCard post={p} />
                  </li>
                ))}
              </ul>
            </div>
          </section>
        )}
      </main>

      <Footer />
    </div>
  )
}
