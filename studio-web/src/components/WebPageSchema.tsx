import { SITE_LAST_MODIFIED, SITE_URL, fullCanonicalUrl, getLanguageOption, type Locale } from '@/i18n/config'

export default function WebPageSchema({
  title,
  description,
  barePath,
  locale,
}: {
  title: string
  description: string
  barePath: string
  locale: Locale
}) {
  const url = fullCanonicalUrl(barePath, locale)
  const lang = getLanguageOption(locale)
  const schema = {
    '@context': 'https://schema.org',
    '@type': 'WebPage',
    name: title,
    description,
    url,
    inLanguage: lang.hreflang,
    datePublished: '2026-12-01',
    dateModified: SITE_LAST_MODIFIED,
    author: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
    publisher: { '@type': 'Organization', name: 'HelpfulBench', url: SITE_URL },
  }

  return <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />
}
