import crypto from 'node:crypto'
import { revalidatePath } from 'next/cache'
import { NextResponse } from 'next/server'
import { getAllPostSlugs } from '@/lib/posts'

function safeEqual(a: string, b: string): boolean {
  const bufA = Buffer.from(a, 'utf8')
  const bufB = Buffer.from(b, 'utf8')
  if (bufA.length !== bufB.length) return false
  return crypto.timingSafeEqual(bufA, bufB)
}

function extractToken(request: Request): string {
  const auth = request.headers.get('authorization') ?? ''
  if (auth.toLowerCase().startsWith('bearer ')) {
    return auth.slice(7).trim()
  }
  return (request.headers.get('x-revalidate-secret') ?? '').trim()
}

export async function POST(request: Request) {
  const secret = process.env.REVALIDATE_SECRET?.trim() ?? ''
  if (!secret) {
    return NextResponse.json({ ok: false, error: 'REVALIDATE_SECRET is not configured' }, { status: 503 })
  }

  const provided = extractToken(request)
  if (!provided || !safeEqual(provided, secret)) {
    return NextResponse.json({ ok: false, error: 'Unauthorized' }, { status: 401 })
  }

  let extraSlugs: string[] = []
  try {
    const rawBody = await request.text()
    if (rawBody.trim()) {
      const parsed = JSON.parse(rawBody) as { slugs?: unknown }
      if (Array.isArray(parsed.slugs)) {
        extraSlugs = parsed.slugs.filter((s): s is string => typeof s === 'string' && /^[a-z0-9-]+$/.test(s))
      }
    }
  } catch {
    return NextResponse.json({ ok: false, error: 'Invalid JSON body' }, { status: 400 })
  }

  const currentSlugs = getAllPostSlugs()
  const allSlugs = Array.from(new Set([...currentSlugs, ...extraSlugs]))

  const revalidatedPaths = [
    '/',
    '/blog',
    '/sitemap.xml',
    '/llms.txt',
    '/llms-full.txt',
    '/ai-catalog.json',
    '/feed.xml',
    ...allSlugs.map((slug) => `/blog/${slug}`),
  ]

  for (const p of revalidatedPaths) {
    revalidatePath(p)
  }
  revalidatePath('/[locale]', 'page')
  revalidatePath('/[locale]/blog', 'page')
  revalidatePath('/[locale]/blog/[slug]', 'page')
  revalidatePath('/blog/[slug]', 'page')

  return NextResponse.json({
    ok: true,
    postCount: currentSlugs.length,
    revalidatedPaths,
    timestamp: new Date().toISOString(),
  })
}
