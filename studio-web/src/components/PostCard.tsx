import Link from 'next/link'
import { appBySlug, type PostInfo } from './data'
import { DEFAULT_LOCALE, getLanguageOption, localePath, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

const fmt = (d: string, locale: Locale) =>
  new Date(d + 'T00:00:00').toLocaleDateString(getLanguageOption(locale).hreflang, {
    month: 'short',
    day: 'numeric',
    year: 'numeric',
  })

/** Typographic blog card with optional cover thumbnail. Category takes its related app's accent. */
export default function PostCard({
  post,
  headingLevel = 'h3',
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  post: PostInfo
  headingLevel?: 'h3' | 'h4'
  locale?: Locale
  ui?: UiMessages
}) {
  const app = appBySlug(post.app)
  const H = headingLevel
  const href = localePath(post.href, locale)
  const catLabel = ui.common.categoryLabels[post.category as keyof UiMessages['common']['categoryLabels']] ?? post.category
  return (
    <article
      className="group relative flex h-full flex-col border-t-2 pt-6 transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] hover:-translate-y-1"
      style={{ borderColor: app.accent }}
    >
      <span
        aria-hidden
        className="pointer-events-none absolute -top-[2px] left-0 h-[2px] w-full origin-left scale-x-0 transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-x-100"
        style={{ background: '#0F172A' }}
      />
      {post.coverImage && (
        <div className="mb-4 aspect-[16/9] overflow-hidden rounded-2xl border border-line bg-white">
          <img
            src={post.coverImage}
            alt={post.coverAlt ?? post.title}
            loading="lazy"
            decoding="async"
            className="h-full w-full object-cover transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-[1.02]"
          />
        </div>
      )}
      <p className="flex items-center gap-2 text-[13px] text-ink-muted">
        <span className="font-semibold" style={{ color: app.accent }}>
          {catLabel}
        </span>
        <span aria-hidden>&middot;</span>
        {post.readTime}
      </p>
      <H id={`post-${post.slug}`} className="mt-3 text-[20px] leading-snug font-semibold tracking-[-0.015em] text-balance text-ink @3xl:text-[22px]">
        <Link href={href} className="after:absolute after:inset-0 group-hover:underline group-hover:decoration-line-strong group-hover:underline-offset-4">
          {post.title}
        </Link>
      </H>
      <p className="mt-3 text-[15px] leading-relaxed text-ink-muted">{post.excerpt}</p>
      <time dateTime={post.date} className="mt-auto pt-5 text-[13px] text-ink-muted">
        {fmt(post.date, locale)}
      </time>
    </article>
  )
}
