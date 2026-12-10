import { NextResponse, type NextRequest } from 'next/server'
import { DEFAULT_LOCALE, canonicalizeLocaleSegment, isValidLocale } from '@/i18n/config'

const BYPASS_EXACT = new Set([
  '/llms.txt',
  '/llms-full.txt',
  '/ai-catalog.json',
  '/feed.xml',
  '/robots.txt',
  '/sitemap.xml',
  '/opengraph-image',
  '/twitter-image',
])

const BYPASS_PREFIXES = ['/_next', '/api', '/blog-images']

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl

  if (
    BYPASS_EXACT.has(pathname) ||
    BYPASS_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(`${prefix}/`)) ||
    pathname.includes('.')
  ) {
    return NextResponse.next()
  }

  const segments = pathname.split('/')
  const first = segments[1] ?? ''

  if (first) {
    // 308 redirect /en and /en/... -> / and /...
    if (first.toLowerCase() === DEFAULT_LOCALE) {
      const rest = segments.slice(2).join('/')
      const url = request.nextUrl.clone()
      url.pathname = rest ? `/${rest}` : '/'
      return NextResponse.redirect(url, 308)
    }

    // Exact match on non-default locale segment (e.g. /vi/..., /zh-Hans/...)
    if (isValidLocale(first)) {
      return NextResponse.next()
    }

    // Case-variant locale segment (e.g. /zh-hans/... -> /zh-Hans/..., /pt-br/... -> /pt-BR/...)
    const canonical = canonicalizeLocaleSegment(first)
    if (canonical && canonical !== first) {
      const rest = segments.slice(2).join('/')
      const url = request.nextUrl.clone()
      url.pathname = rest ? `/${canonical}/${rest}` : `/${canonical}`
      return NextResponse.redirect(url, 308)
    }
  }

  // Internally rewrite bare paths to /en/... without changing the browser URL
  const rewriteUrl = request.nextUrl.clone()
  rewriteUrl.pathname = pathname === '/' ? `/${DEFAULT_LOCALE}` : `/${DEFAULT_LOCALE}${pathname}`
  return NextResponse.rewrite(rewriteUrl)
}

export const config = {
  matcher: [
    '/((?!_next/|api/|blog-images/|llms\\.txt$|llms-full\\.txt$|ai-catalog\\.json$|feed\\.xml$|robots\\.txt$|sitemap\\.xml$|opengraph-image|twitter-image|.*\\..*).*)',
  ],
}
