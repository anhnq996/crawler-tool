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
import { SITE_URL, buildPageMetadata, getLanguageOption, interpolate, isValidLocale, localePath, type Locale } from '@/i18n/config'
import { getUi, type UiMessages } from '@/i18n/loader'

export const dynamicParams = true
export const revalidate = 300

export function generateStaticParams() {
  return getAllPostSlugs().map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const article = getPostBySlug(slug, locale)
  if (!article) return {}
  return buildPageMetadata({
    title: article.seo.title,
    description: article.seo.description,
    barePath: `/blog/${slug}`,
    locale,
    type: 'article',
    image: article.post.coverImage,
    imageAlt: article.post.coverAlt ?? article.post.title,
    publishedTime: `${article.post.date}T00:00:00Z`,
    modifiedTime: `${article.post.date}T00:00:00Z`,
  })
}

const fmtDate = (d: string, locale: Locale) =>
  new Date(d + 'T00:00:00').toLocaleDateString(getLanguageOption(locale).hreflang, {
    month: 'long',
    day: 'numeric',
    year: 'numeric',
  })

export default async function BlogArticlePage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()

  const article = getPostBySlug(slug, locale)
  if (!article) notFound()

  const ui = await getUi(locale)
  const { post, app } = article
  const related = getAllPosts(locale)
    .filter((p) => p.slug !== slug)
    .slice(0, 2)

  const catLabel = ui.common.categoryLabels[post.category as keyof UiMessages['common']['categoryLabels']] ?? post.category

  const fullCoverUrl = post.coverImage
    ? post.coverImage.startsWith('http')
      ? post.coverImage
      : `${SITE_URL}${post.coverImage}`
    : undefined

  const plainWordCount = article.contentHtml
    .replace(/<[^>]+>/g, ' ')
    .trim()
    .split(/\s+/)
    .filter(Boolean).length

  const appHref = localePath(app.href, locale)

  const schema = {
    '@context': 'https://schema.org',
    '@type': 'Article',
    headline: post.title,
    description: article.seo.description,
    datePublished: post.date,
    dateModified: post.date,
    articleSection: post.category,
    wordCount: plainWordCount,
    inLanguage: article.isFallbackLocale ? 'en' : getLanguageOption(locale).hreflang,
    mainEntityOfPage: `${SITE_URL}${post.href}`,
    about: {
      '@type': 'SoftwareApplication',
      name: app.name,
      url: `${SITE_URL}${appHref}`,
    },
    author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
    publisher: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
    ...(fullCoverUrl ? { image: fullCoverUrl } : {}),
  }

  const faqSchema =
    article.faq.length > 0
      ? {
          '@context': 'https://schema.org',
          '@type': 'FAQPage',
          mainEntity: article.faq.map((item) => ({
            '@type': 'Question',
            name: item.q,
            acceptedAnswer: {
              '@type': 'Answer',
              text: item.a,
            },
          })),
        }
      : null

  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />
      {faqSchema && <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(faqSchema) }} />}

      <Header current="Blog" />

      <main>
        <article className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            ariaLabel={ui.common.breadcrumbAria}
            items={[
              { label: ui.common.home, href: localePath('/', locale) },
              { label: ui.common.blog, href: localePath('/blog', locale) },
              { label: post.title, href: post.href },
            ]}
          />

          <header className="mt-10 max-w-[780px] @3xl:mt-14">
            <p className="flex flex-wrap items-center gap-2 text-[13px] font-semibold uppercase" style={{ color: app.accent }}>
              <span>{catLabel}</span>
              <span aria-hidden className="text-line-strong">
                &middot;
              </span>
              <span className="font-medium text-ink-muted normal-case">{post.readTime}</span>
              {article.isFallbackLocale && (
                <span className="ml-1 inline-flex items-center rounded-full bg-white px-2.5 py-0.5 text-[11px] font-medium tracking-normal text-ink-muted normal-case ring-1 ring-line">
                  {ui.common.originalInEnglish}
                </span>
              )}
            </p>
            <h1 className="mt-4 text-[36px] leading-[1.06] font-semibold tracking-[-0.035em] text-balance text-ink @3xl:text-[56px]">
              {post.title}
            </h1>
            <p className="mt-5 text-[19px] leading-relaxed text-ink-soft">{article.intro}</p>
            <p className="mt-5 text-[14px] text-ink-muted">
              {ui.common.byHelpfulBench} &middot; {ui.common.published} <time dateTime={post.date}>{fmtDate(post.date, locale)}</time>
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
                  <p className="mb-3 text-[12px] font-semibold tracking-[0.08em] text-ink uppercase">{ui.common.contents}</p>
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
                          {ui.common.faqTitle}
                        </a>
                      </li>
                    )}
                  </ol>
                </>
              )}

              <div
                className={`${article.toc.length > 0 || article.faq.length > 0 ? 'mt-6 ' : ''}rounded-2xl bg-white p-4 shadow-[0_0_0_1px_var(--color-line)]`}
              >
                <Link href={appHref} className="group flex items-start gap-3">
                  <AppIcon app={app} size={40} />
                  <div className="min-w-0">
                    <p className="text-[11px] font-semibold tracking-[0.06em] uppercase" style={{ color: app.accent }}>
                      {interpolate(ui.common.appForIphone, { name: app.name })}
                    </p>
                    <p className="mt-0.5 text-[13px] leading-snug font-medium text-ink group-hover:underline">{app.short}</p>
                  </div>
                </Link>
                <p className="mt-3 border-t border-line pt-2.5 text-[12px] font-medium text-ink-muted">
                  {interpolate(ui.common.freePlusLifetime, { price: app.price })}
                </p>
                <Link
                  href={appHref}
                  className="hb-btn-sheen mt-3 flex h-9 w-full items-center justify-center gap-1.5 rounded-full bg-ink px-3.5 text-[13px] font-medium text-white transition-colors hover:bg-[#1e293b]"
                >
                  <span>{ui.common.learnMore}</span>
                  <span className="sr-only"> {interpolate(ui.common.learnMoreAbout, { name: app.name })}</span>
                  <ArrowRightIcon width={14} height={14} />
                </Link>
              </div>
            </aside>

            <div className="space-y-12">
              <div className="hb-prose" dangerouslySetInnerHTML={{ __html: article.contentHtml }} />

              {article.inlineCta && (
                <aside aria-labelledby="inline-app-cta" className="rounded-[24px] p-6 @3xl:p-8" style={{ background: app.accentSoft }}>
                  <div className="flex flex-col gap-5 @xl:flex-row @xl:items-start">
                    <Link
                      href={appHref}
                      aria-label={interpolate(ui.common.learnMoreAbout, { name: app.name })}
                      className="shrink-0 self-start transition-transform duration-200 hover:scale-[1.03]"
                    >
                      <AppIcon app={app} size={56} />
                    </Link>
                    <div className="flex-1">
                      <Link
                        href={appHref}
                        className="inline-block text-[12px] font-semibold tracking-[0.08em] uppercase hover:underline"
                        style={{ color: app.accent }}
                      >
                        {interpolate(ui.common.appForIphone, { name: app.name })}
                      </Link>
                      <h2 id="inline-app-cta" className="mt-1 text-[20px] font-semibold text-ink">
                        <Link href={appHref} className="hover:underline">
                          {article.inlineCta.title}
                        </Link>
                      </h2>
                      <p className="mt-1.5 text-[15px] leading-relaxed text-ink-soft">{article.inlineCta.body}</p>
                      <div className="mt-5 flex flex-wrap items-center gap-3">
                        <Link
                          href={appHref}
                          className="hb-btn-sheen inline-flex h-12 items-center gap-2 rounded-[11px] bg-ink px-5 text-[14px] font-semibold text-white transition-colors hover:bg-[#1e293b]"
                        >
                          <span>{ui.common.learnMore}</span>
                          <span className="sr-only"> {interpolate(ui.common.learnMoreAbout, { name: app.name })}</span>
                          <ArrowRightIcon width={15} height={15} />
                        </Link>
                        <AppStoreBadge href={app.appStoreUrl} appName={app.name} tone="light" ui={ui} />
                      </div>
                    </div>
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
                  <FaqAccordion id="faq" flush withSchema={false} items={article.faq} />
                </div>
              )}
            </div>
          </div>
        </article>

        {related.length > 0 && (
          <section aria-labelledby="more-posts" className="border-t border-line bg-white py-16 @3xl:py-24">
            <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
              <h2 id="more-posts" className="text-[24px] font-semibold tracking-[-0.02em] text-ink @3xl:text-[30px]">
                {ui.common.moreFromBlog}
              </h2>
              <ul className="mt-8 grid gap-10 @3xl:grid-cols-2 @3xl:gap-8">
                {related.map((p) => (
                  <li key={p.slug}>
                    <PostCard post={p} locale={locale} ui={ui} />
                  </li>
                ))}
              </ul>
            </div>
          </section>
        )}
      </main>

      <Footer locale={locale} ui={ui} />
    </div>
  )
}
