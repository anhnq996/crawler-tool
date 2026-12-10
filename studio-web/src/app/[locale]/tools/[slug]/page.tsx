import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import ToolPage from '@/templates/ToolPage'
import { TOOL_CONTENT } from '@/content'
import { buildAlternates, isValidLocale } from '@/i18n/config'
import { getLocalizedToolPage } from '@/i18n/builders'

export function generateStaticParams() {
  return Object.keys(TOOL_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const data = await getLocalizedToolPage(slug, locale)
  if (!data) return {}
  return {
    title: data.content.seo.title,
    description: data.content.seo.description,
    alternates: buildAlternates(`/tools/${slug}`, locale),
    openGraph: {
      title: data.content.seo.title,
      description: data.content.seo.description,
    },
  }
}

export default async function SingleToolPage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()
  const data = await getLocalizedToolPage(slug, locale)
  if (!data) notFound()
  return <ToolPage content={data.content} locale={locale} ui={data.ui} />
}
