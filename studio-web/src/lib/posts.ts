import fs from 'node:fs'
import path from 'node:path'
import matter from 'gray-matter'
import { Marked } from 'marked'
import { APPS, type AppInfo, type PostInfo } from '@/components/data'
import type { FaqItem } from '@/components/FaqAccordion'
import { DEFAULT_LOCALE, localePath, type Locale } from '@/i18n/config'

export type TocItem = {
  id: string
  title: string
}

export type InlineCta = {
  title: string
  body: string
  toolLink?: { label: string; href: string }
}

export type MarkdownBlogArticle = {
  post: PostInfo
  app: AppInfo
  seo: { title: string; description: string }
  intro: string
  contentHtml: string
  toc: TocItem[]
  inlineCta?: InlineCta
  faq: FaqItem[]
  isFallbackLocale: boolean
}

const SLUG_RE = /^[a-z0-9-]+$/

export function getPostsDir(): string {
  const configured = process.env.POSTS_DIR?.trim()
  return configured ? path.resolve(configured) : path.join(process.cwd(), 'content', 'posts')
}

function sanitizeSlug(raw: string): string {
  return raw
    .trim()
    .toLowerCase()
    .replace(/[^a-z0-9-]+/g, '-')
    .replace(/^-+|-+$/g, '')
}

function titleFromSlug(slug: string): string {
  return slug
    .split('-')
    .filter(Boolean)
    .map((w) => w.charAt(0).toUpperCase() + w.slice(1))
    .join(' ')
}

function normalizeDate(raw: unknown, fallbackMtime: Date): string {
  if (raw instanceof Date && !Number.isNaN(raw.getTime())) {
    return raw.toISOString().slice(0, 10)
  }
  if (typeof raw === 'string' && raw.trim()) {
    const trimmed = raw.trim()
    if (/^\d{4}-\d{2}-\d{2}$/.test(trimmed)) return trimmed
    const parsed = new Date(trimmed)
    if (!Number.isNaN(parsed.getTime())) return parsed.toISOString().slice(0, 10)
  }
  return fallbackMtime.toISOString().slice(0, 10)
}

function stripTags(html: string): string {
  return html
    .replace(/<[^>]+>/g, '')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .trim()
}

function escapeAttr(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/"/g, '&quot;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
}

function slugifyHeading(text: string): string {
  return text
    .normalize('NFKD')
    .replace(/[\u0300-\u036f]/g, '')
    .toLowerCase()
    .replace(/[^a-z0-9]+/g, '-')
    .replace(/^-+|-+$/g, '')
}

function firstSnippet(markdownBody: string): string {
  const clean = markdownBody
    .replace(/^#+\s+.*$/gm, '')
    .replace(/^>\s+.*$/gm, '')
    .replace(/!\[[^\]]*\]\([^)]*\)/g, '')
    .replace(/[`*_[\]()]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
  if (!clean) return ''
  return clean.length > 155 ? `${clean.slice(0, 152).trimEnd()}...` : clean
}

function estimateReadTime(text: string): string {
  const words = text.trim().split(/\s+/).filter(Boolean).length
  const mins = Math.max(1, Math.ceil(words / 200))
  return `${mins} min read`
}

function resolveApp(rawApp: unknown): AppInfo {
  if (typeof rawApp === 'string') {
    const found = APPS.find((a) => a.slug === rawApp.trim().toLowerCase())
    if (found) return found
  }
  return APPS[0]
}

export function resolvePostImageUrl(rawHref: string, slug: string): string {
  const trimmed = rawHref.trim()
  if (!trimmed) return ''
  if (/^https?:\/\//i.test(trimmed) || trimmed.startsWith('/')) {
    return trimmed
  }
  const cleaned = trimmed.replace(/^\.\//, '').replace(/^\/+/, '')
  return cleaned ? `/blog-images/${slug}/${cleaned}` : ''
}

function parseInlineCta(raw: unknown, locale: Locale): InlineCta | undefined {
  if (!raw || typeof raw !== 'object') return undefined
  const obj = raw as Record<string, unknown>
  const title = typeof obj.title === 'string' ? obj.title.trim() : ''
  const body = typeof obj.body === 'string' ? obj.body.trim() : ''
  if (!title || !body) return undefined

  let toolLink: { label: string; href: string } | undefined
  if (obj.toolLink && typeof obj.toolLink === 'object') {
    const tl = obj.toolLink as Record<string, unknown>
    if (typeof tl.label === 'string' && typeof tl.href === 'string' && tl.label.trim() && tl.href.trim()) {
      toolLink = { label: tl.label.trim(), href: localePath(tl.href.trim(), locale) }
    }
  } else if (typeof obj.toolLabel === 'string' && typeof obj.toolHref === 'string' && obj.toolLabel.trim() && obj.toolHref.trim()) {
    toolLink = { label: obj.toolLabel.trim(), href: localePath(obj.toolHref.trim(), locale) }
  }

  return { title, body, toolLink }
}

function parseFaq(raw: unknown): FaqItem[] {
  if (!Array.isArray(raw)) return []
  return raw
    .map((item) => {
      if (!item || typeof item !== 'object') return null
      const obj = item as Record<string, unknown>
      const q = typeof obj.q === 'string' ? obj.q.trim() : ''
      const a = typeof obj.a === 'string' ? obj.a.trim() : ''
      return q && a ? { q, a } : null
    })
    .filter((x): x is FaqItem => x !== null)
}

function renderMarkdown(markdownBody: string, slug: string): { contentHtml: string; toc: TocItem[] } {
  const toc: TocItem[] = []
  const seenIds = new Map<string, number>()

  const marked = new Marked({ gfm: true, breaks: false })
  marked.use({
    renderer: {
      heading({ tokens, depth }) {
        const innerHtml = this.parser.parseInline(tokens)
        const plain = stripTags(innerHtml)
        if (depth === 2) {
          const base = slugifyHeading(plain) || `section-${toc.length + 1}`
          const count = (seenIds.get(base) ?? 0) + 1
          seenIds.set(base, count)
          const id = count === 1 ? base : `${base}-${count}`
          toc.push({ id, title: plain })
          return `<h2 id="${id}">${innerHtml}</h2>\n`
        }
        if (depth === 3) {
          const base = slugifyHeading(plain)
          if (base) {
            return `<h3 id="${base}">${innerHtml}</h3>\n`
          }
        }
        return `<h${depth}>${innerHtml}</h${depth}>\n`
      },
      image({ href, title, text }) {
        const resolved = resolvePostImageUrl(href ?? '', slug)
        if (!resolved) return ''
        const src = escapeAttr(resolved)
        const alt = escapeAttr(text ?? '')
        const caption = title ? title.trim() : ''
        const titleAttr = caption ? ` title="${escapeAttr(caption)}"` : ''
        const imgTag = `<img src="${src}" alt="${alt}"${titleAttr} loading="lazy" decoding="async" />`
        if (caption) {
          return `<figure>${imgTag}<figcaption>${escapeAttr(caption)}</figcaption></figure>\n`
        }
        return imgTag
      },
    },
  })

  const rendered = marked.parse(markdownBody)
  const contentHtml = typeof rendered === 'string' ? rendered : ''
  return { contentHtml, toc }
}

type LoadedPostEntry = {
  post: PostInfo
  filePath: string
  mtime: Date
  data: Record<string, unknown>
  body: string
  isFallbackLocale: boolean
}

function readEntriesFromDir(dir: string, locale: Locale, isFallbackLocale: boolean): LoadedPostEntry[] {
  if (!fs.existsSync(dir)) return []

  const files = fs.readdirSync(dir)
  const entries: LoadedPostEntry[] = []

  for (const filename of files) {
    if (!filename.endsWith('.md')) continue
    if (filename.startsWith('_') || filename.startsWith('.')) continue

    const filePath = path.join(dir, filename)
    const stat = fs.statSync(filePath)
    if (!stat.isFile()) continue

    const raw = fs.readFileSync(filePath, 'utf8')
    const parsed = matter(raw)
    const data = parsed.data as Record<string, unknown>

    if (data.draft === true) continue

    const fallbackSlug = sanitizeSlug(filename.slice(0, -3))
    const slug = typeof data.slug === 'string' && data.slug.trim() ? sanitizeSlug(data.slug) : fallbackSlug
    if (!slug || !SLUG_RE.test(slug)) continue

    const title = typeof data.title === 'string' && data.title.trim() ? data.title.trim() : titleFromSlug(slug)
    const intro = typeof data.intro === 'string' && data.intro.trim() ? data.intro.trim() : ''
    const excerpt =
      typeof data.excerpt === 'string' && data.excerpt.trim()
        ? data.excerpt.trim()
        : intro || firstSnippet(parsed.content) || title
    const category = typeof data.category === 'string' && data.category.trim() ? data.category.trim() : 'Guide'
    const app = resolveApp(data.app)
    const date = normalizeDate(data.date, stat.mtime)
    const readTime =
      typeof data.readTime === 'string' && data.readTime.trim() ? data.readTime.trim() : estimateReadTime(parsed.content)
    const rawCover = typeof data.coverImage === 'string' ? data.coverImage : ''
    const coverImage = rawCover ? resolvePostImageUrl(rawCover, slug) : undefined
    const coverAlt =
      typeof data.coverAlt === 'string' && data.coverAlt.trim() ? data.coverAlt.trim() : coverImage ? title : undefined

    entries.push({
      filePath,
      mtime: stat.mtime,
      data,
      body: parsed.content,
      isFallbackLocale,
      post: {
        slug,
        title,
        excerpt,
        category,
        app: app.slug,
        date,
        readTime,
        href: localePath(`/blog/${slug}`, locale),
        coverImage,
        coverAlt,
      },
    })
  }

  return entries
}

function loadAllEntries(locale: Locale = DEFAULT_LOCALE): LoadedPostEntry[] {
  const dir = getPostsDir()
  const baseEntries = readEntriesFromDir(dir, locale, locale !== DEFAULT_LOCALE)

  if (locale === DEFAULT_LOCALE) {
    baseEntries.sort((a, b) => b.post.date.localeCompare(a.post.date) || a.post.slug.localeCompare(b.post.slug))
    return baseEntries
  }

  const localeDir = path.join(dir, locale)
  const localizedEntries = readEntriesFromDir(localeDir, locale, false)
  const bySlug = new Map<string, LoadedPostEntry>()
  for (const e of baseEntries) {
    bySlug.set(e.post.slug, e)
  }
  for (const e of localizedEntries) {
    bySlug.set(e.post.slug, e)
  }

  const merged = Array.from(bySlug.values())
  merged.sort((a, b) => b.post.date.localeCompare(a.post.date) || a.post.slug.localeCompare(b.post.slug))
  return merged
}

export function getAllPosts(locale: Locale = DEFAULT_LOCALE): PostInfo[] {
  return loadAllEntries(locale).map((e) => e.post)
}

export function getAllPostSlugs(): string[] {
  return loadAllEntries(DEFAULT_LOCALE).map((e) => e.post.slug)
}

export function getPostBySlug(slug: string, locale: Locale = DEFAULT_LOCALE): MarkdownBlogArticle | null {
  const safeSlug = sanitizeSlug(slug)
  if (!safeSlug || !SLUG_RE.test(safeSlug) || safeSlug !== slug) return null

  const match = loadAllEntries(locale).find((e) => e.post.slug === safeSlug)
  if (!match) return null

  const { post, data, body, isFallbackLocale } = match
  const app = resolveApp(post.app)
  const seoTitle = typeof data.seoTitle === 'string' && data.seoTitle.trim() ? data.seoTitle.trim() : post.title
  const seoDescription =
    typeof data.seoDescription === 'string' && data.seoDescription.trim() ? data.seoDescription.trim() : post.excerpt
  const intro = typeof data.intro === 'string' && data.intro.trim() ? data.intro.trim() : post.excerpt
  const { contentHtml, toc } = renderMarkdown(body, post.slug)
  const inlineCta = parseInlineCta(data.inlineCta, locale)
  const faq = parseFaq(data.faq)

  return {
    post,
    app,
    seo: { title: seoTitle, description: seoDescription },
    intro,
    contentHtml,
    toc,
    inlineCta,
    faq,
    isFallbackLocale,
  }
}
