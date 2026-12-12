import type { Metadata } from 'next'

export const SITE_URL = 'https://helpfulbench.com'
export const SITE_LAST_MODIFIED = '2026-12-11'

export const DEFAULT_LOCALE = 'en' as const

export const LANGUAGES = [
  { code: 'en', nativeName: 'English (US)', englishName: 'English (US)', shortCode: 'EN', flag: '🇺🇸', ogLocale: 'en_US', hreflang: 'en-US' },
  { code: 'en-GB', nativeName: 'English (UK)', englishName: 'English (UK)', shortCode: 'EN-GB', flag: '🇬🇧', ogLocale: 'en_GB', hreflang: 'en-GB' },
  { code: 'vi', nativeName: 'Tiếng Việt', englishName: 'Vietnamese', shortCode: 'VI', flag: '🇻🇳', ogLocale: 'vi_VN', hreflang: 'vi' },
  { code: 'ja', nativeName: '日本語', englishName: 'Japanese', shortCode: 'JA', flag: '🇯🇵', ogLocale: 'ja_JP', hreflang: 'ja' },
  { code: 'ko', nativeName: '한국어', englishName: 'Korean', shortCode: 'KO', flag: '🇰🇷', ogLocale: 'ko_KR', hreflang: 'ko' },
  { code: 'de', nativeName: 'Deutsch', englishName: 'German', shortCode: 'DE', flag: '🇩🇪', ogLocale: 'de_DE', hreflang: 'de' },
  { code: 'fr', nativeName: 'Français', englishName: 'French', shortCode: 'FR', flag: '🇫🇷', ogLocale: 'fr_FR', hreflang: 'fr' },
  { code: 'es', nativeName: 'Español', englishName: 'Spanish', shortCode: 'ES', flag: '🇪🇸', ogLocale: 'es_ES', hreflang: 'es' },
  { code: 'it', nativeName: 'Italiano', englishName: 'Italian', shortCode: 'IT', flag: '🇮🇹', ogLocale: 'it_IT', hreflang: 'it' },
  { code: 'pt-BR', nativeName: 'Português (Brasil)', englishName: 'Portuguese (Brazil)', shortCode: 'PT-BR', flag: '🇧🇷', ogLocale: 'pt_BR', hreflang: 'pt-BR' },
  { code: 'pt-PT', nativeName: 'Português (Portugal)', englishName: 'Portuguese (Portugal)', shortCode: 'PT-PT', flag: '🇵🇹', ogLocale: 'pt_PT', hreflang: 'pt-PT' },
  { code: 'nl', nativeName: 'Nederlands', englishName: 'Dutch', shortCode: 'NL', flag: '🇳🇱', ogLocale: 'nl_NL', hreflang: 'nl' },
  { code: 'pl', nativeName: 'Polski', englishName: 'Polish', shortCode: 'PL', flag: '🇵🇱', ogLocale: 'pl_PL', hreflang: 'pl' },
  { code: 'sv', nativeName: 'Svenska', englishName: 'Swedish', shortCode: 'SV', flag: '🇸🇪', ogLocale: 'sv_SE', hreflang: 'sv' },
  { code: 'da', nativeName: 'Dansk', englishName: 'Danish', shortCode: 'DA', flag: '🇩🇰', ogLocale: 'da_DK', hreflang: 'da' },
  { code: 'nb', nativeName: 'Norsk Bokmål', englishName: 'Norwegian Bokmål', shortCode: 'NB', flag: '🇳🇴', ogLocale: 'nb_NO', hreflang: 'nb' },
  { code: 'fi', nativeName: 'Suomi', englishName: 'Finnish', shortCode: 'FI', flag: '🇫🇮', ogLocale: 'fi_FI', hreflang: 'fi' },
  { code: 'cs', nativeName: 'Čeština', englishName: 'Czech', shortCode: 'CS', flag: '🇨🇿', ogLocale: 'cs_CZ', hreflang: 'cs' },
  { code: 'tr', nativeName: 'Türkçe', englishName: 'Turkish', shortCode: 'TR', flag: '🇹🇷', ogLocale: 'tr_TR', hreflang: 'tr' },
  { code: 'zh-Hans', nativeName: '简体中文', englishName: 'Chinese (Simplified)', shortCode: '简体', flag: '🇨🇳', ogLocale: 'zh_CN', hreflang: 'zh-Hans' },
  { code: 'zh-Hant', nativeName: '繁體中文', englishName: 'Chinese (Traditional)', shortCode: '繁體', flag: '🇹🇼', ogLocale: 'zh_TW', hreflang: 'zh-Hant' },
  { code: 'th', nativeName: 'ไทย', englishName: 'Thai', shortCode: 'TH', flag: '🇹🇭', ogLocale: 'th_TH', hreflang: 'th' },
  { code: 'id', nativeName: 'Bahasa Indonesia', englishName: 'Indonesian', shortCode: 'ID', flag: '🇮🇩', ogLocale: 'id_ID', hreflang: 'id' },
] as const

export type LanguageOption = (typeof LANGUAGES)[number]
export type Locale = LanguageOption['code']

export const LOCALES: Locale[] = LANGUAGES.map((l) => l.code)
export const NON_DEFAULT_LOCALES: Locale[] = LOCALES.filter((c) => c !== DEFAULT_LOCALE)

const LOCALE_SET = new Set<string>(LOCALES)
const LOWER_TO_LOCALE = new Map<string, Locale>(LANGUAGES.map((l) => [l.code.toLowerCase(), l.code]))

export function isValidLocale(value: string): value is Locale {
  return LOCALE_SET.has(value)
}

export function canonicalizeLocaleSegment(segment: string): Locale | null {
  if (!segment) return null
  return LOWER_TO_LOCALE.get(segment.toLowerCase()) ?? null
}

export function getLanguageOption(locale: Locale): LanguageOption {
  return LANGUAGES.find((l) => l.code === locale) ?? LANGUAGES[0]
}

export function stripLocale(pathname: string): { locale: Locale; barePath: string } {
  const normalized = pathname.startsWith('/') ? pathname : `/${pathname}`
  const segments = normalized.split('/')
  const first = segments[1] ?? ''
  const canonical = canonicalizeLocaleSegment(first)
  if (canonical) {
    const rest = `/${segments.slice(2).join('/')}`
    return {
      locale: canonical,
      barePath: rest === '/' ? '/' : rest.replace(/\/+$/, '') || '/',
    }
  }
  return {
    locale: DEFAULT_LOCALE,
    barePath: normalized === '/' ? '/' : normalized.replace(/\/+$/, '') || '/',
  }
}

export function localePath(path: string, locale: Locale): string {
  if (!path) return locale === DEFAULT_LOCALE ? '/' : `/${locale}`
  if (
    path.startsWith('#') ||
    path.startsWith('http://') ||
    path.startsWith('https://') ||
    path.startsWith('mailto:') ||
    path.startsWith('tel:')
  ) {
    return path
  }
  const { barePath } = stripLocale(path)
  if (locale === DEFAULT_LOCALE) {
    return barePath
  }
  return barePath === '/' ? `/${locale}` : `/${locale}${barePath}`
}

export function fullCanonicalUrl(barePath: string, locale: Locale): string {
  const localized = localePath(barePath, locale)
  return localized === '/' ? SITE_URL : `${SITE_URL}${localized}`
}

export function buildSitemapLanguages(barePath: string): Record<string, string> {
  const cleanBare = barePath === '' || barePath === '/' ? '/' : barePath.startsWith('/') ? barePath : `/${barePath}`
  const entries = LANGUAGES.map((l) => [l.hreflang, fullCanonicalUrl(cleanBare, l.code)] as const)
  return {
    ...Object.fromEntries(entries),
    'x-default': fullCanonicalUrl(cleanBare, DEFAULT_LOCALE),
  }
}

export function buildAlternates(barePath: string, locale: Locale) {
  return {
    canonical: fullCanonicalUrl(barePath, locale),
    languages: buildSitemapLanguages(barePath),
  }
}

export function buildPageMetadata({
  title,
  description,
  barePath,
  locale,
  type = 'website',
  image,
  imageAlt,
  publishedTime,
  modifiedTime = `${SITE_LAST_MODIFIED}T00:00:00Z`,
}: {
  title: string
  description: string
  barePath: string
  locale: Locale
  type?: 'website' | 'article'
  image?: string
  imageAlt?: string
  publishedTime?: string
  modifiedTime?: string
}): Metadata {
  const lang = getLanguageOption(locale)
  const url = fullCanonicalUrl(barePath, locale)
  const ogImages = image
    ? [{ url: image, alt: imageAlt ?? title }]
    : [{ url: '/opengraph-image', width: 1200, height: 630, alt: 'HelpfulBench' }]

  return {
    metadataBase: new URL(SITE_URL),
    title,
    description,
    authors: [{ name: 'HelpfulBench', url: SITE_URL }],
    alternates: buildAlternates(barePath, locale),
    openGraph: {
      type,
      url,
      title,
      description,
      siteName: 'HelpfulBench',
      locale: lang.ogLocale,
      images: ogImages,
      ...(type === 'article' && publishedTime ? { publishedTime } : {}),
      ...(type === 'article' && modifiedTime ? { modifiedTime } : {}),
    },
    twitter: {
      card: 'summary_large_image',
      title,
      description,
      images: [image ?? '/opengraph-image'],
    },
    other: {
      'article:modified_time': modifiedTime,
      ...(publishedTime ? { 'article:published_time': publishedTime } : {}),
    },
  }
}

export function interpolate(template: string, vars: Record<string, string | number>): string {
  return template.replace(/\{([a-zA-Z0-9_]+)\}/g, (match, key: string) =>
    Object.prototype.hasOwnProperty.call(vars, key) ? String(vars[key]) : match,
  )
}
