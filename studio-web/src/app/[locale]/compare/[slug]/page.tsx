import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import ComparisonPage from '@/templates/ComparisonPage'
import { COMPARE_CONTENT } from '@/content'
import { buildPageMetadata, isValidLocale } from '@/i18n/config'
import { getLocalizedComparePage } from '@/i18n/builders'

export function generateStaticParams() {
  return Object.keys(COMPARE_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const data = await getLocalizedComparePage(slug, locale)
  if (!data) return {}
  return buildPageMetadata({
    title: data.content.seo.title,
    description: data.content.seo.description,
    barePath: `/compare/${slug}`,
    locale,
    type: 'article',
    publishedTime: `${data.content.hero.updated.iso}T00:00:00Z`,
  })
}

export default async function SingleComparePage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()
  const data = await getLocalizedComparePage(slug, locale)
  if (!data) notFound()
  return <ComparisonPage content={data.content} locale={locale} ui={data.ui} />
}
