import Link from 'next/link'
import { appBySlug, type PostInfo } from './data'

const fmt = (d: string) => new Date(d + 'T00:00:00').toLocaleDateString('en-US', { month: 'short', day: 'numeric', year: 'numeric' })

/** Typographic blog card, no thumbnail image. Category takes its related app's accent. */
export default function PostCard({ post, headingLevel = 'h3' }: { post: PostInfo; headingLevel?: 'h3' | 'h4' }) {
  const app = appBySlug(post.app)
  const H = headingLevel
  return (
    <article className="group relative flex h-full flex-col border-t-2 pt-6" style={{ borderColor: app.accent }}>
      <p className="flex items-center gap-2 text-[13px] text-ink-muted">
        <span className="font-semibold" style={{ color: app.accent }}>
          {post.category}
        </span>
        <span aria-hidden>&middot;</span>
        {post.readTime}
      </p>
      <H className="mt-3 text-[20px] leading-snug font-semibold tracking-[-0.015em] text-balance text-ink @3xl:text-[22px]">
        <Link href={post.href} className="after:absolute after:inset-0 group-hover:underline group-hover:decoration-line-strong group-hover:underline-offset-4">
          {post.title}
        </Link>
      </H>
      <p className="mt-3 text-[15px] leading-relaxed text-ink-muted">{post.excerpt}</p>
      <time dateTime={post.date} className="mt-auto pt-5 text-[13px] text-ink-muted">
        {fmt(post.date)}
      </time>
    </article>
  )
}
