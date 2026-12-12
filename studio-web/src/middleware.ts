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
  '/.well-known/ai.txt',
  '/ai/summary.json',
  '/ai/faq.json',
  '/ai/service.json',
])

const BYPASS_PREFIXES = ['/_next', '/api', '/blog-images', '/.well-known/', '/ai/']

/** Permanent 308 redirects for renamed or retired app slugs across all 23 locales. */
function resolveLegacyBareRedirect(barePath: string): string | null {
  const clean = barePath === '/' ? '/' : barePath.replace(/\/+$/, '')

  if (clean === '/apps/kanso') return '/apps/subward'
  if (clean.startsWith('/apps/kanso/')) return `/apps/subward${clean.slice('/apps/kanso'.length)}`

  if (clean === '/apps/hushdrift') return '/apps/stillhum'
  if (clean.startsWith('/apps/hushdrift/')) return `/apps/stillhum${clean.slice('/apps/hushdrift'.length)}`

  if (clean === '/apps/closetcraft' || clean.startsWith('/apps/closetcraft/')) return '/apps'

  if (clean === '/compare/closetcraft-vs-subscription-closet-apps') {
    return '/compare/stillhum-vs-subscription-white-noise-apps'
  }
  if (clean === '/tools/cost-per-wear-calculator') {
    return '/tools/white-noise-mixer'
  }
  if (clean === '/blog/capsule-wardrobe-from-what-you-own') {
    return '/blog/white-pink-brown-green-noise-for-sleep'
  }

  return null
}

export function middleware(request: NextRequest) {
  const { pathname } = request.nextUrl

  if (
    BYPASS_EXACT.has(pathname) ||
    BYPASS_PREFIXES.some((prefix) => pathname === prefix || pathname.startsWith(prefix)) ||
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
      const bare = rest ? `/${rest}` : '/'
      const legacyTarget = resolveLegacyBareRedirect(bare)
      const url = request.nextUrl.clone()
      url.pathname = legacyTarget ?? bare
      return NextResponse.redirect(url, 308)
    }

    // Exact match on non-default locale segment (e.g. /vi/..., /zh-Hans/...)
    if (isValidLocale(first)) {
      const rest = segments.slice(2).join('/')
      const bare = rest ? `/${rest}` : '/'
      const legacyTarget = resolveLegacyBareRedirect(bare)
      if (legacyTarget) {
        const url = request.nextUrl.clone()
        url.pathname = legacyTarget === '/' ? `/${first}` : `/${first}${legacyTarget}`
        return NextResponse.redirect(url, 308)
      }
      return NextResponse.next()
    }

    // Case-variant locale segment (e.g. /zh-hans/... -> /zh-Hans/..., /pt-br/... -> /pt-BR/...)
    const canonical = canonicalizeLocaleSegment(first)
    if (canonical && canonical !== first) {
      const rest = segments.slice(2).join('/')
      const bare = rest ? `/${rest}` : '/'
      const targetBare = resolveLegacyBareRedirect(bare) ?? bare
      const url = request.nextUrl.clone()
      url.pathname = targetBare === '/' ? `/${canonical}` : `/${canonical}${targetBare}`
      return NextResponse.redirect(url, 308)
    }
  }

  // Check legacy redirects for default-locale bare paths
  const legacyTarget = resolveLegacyBareRedirect(pathname)
  if (legacyTarget) {
    const url = request.nextUrl.clone()
    url.pathname = legacyTarget
    return NextResponse.redirect(url, 308)
  }

  // Internally rewrite bare paths to /en/... without changing the browser URL
  const rewriteUrl = request.nextUrl.clone()
  rewriteUrl.pathname = pathname === '/' ? `/${DEFAULT_LOCALE}` : `/${DEFAULT_LOCALE}${pathname}`
  return NextResponse.rewrite(rewriteUrl)
}

export const config = {
  matcher: [
    '/((?!_next/|api/|blog-images/|\\.well-known/|ai/|llms\\.txt$|llms-full\\.txt$|ai-catalog\\.json$|feed\\.xml$|robots\\.txt$|sitemap\\.xml$|opengraph-image|twitter-image|.*\\..*).*)',
  ],
}
