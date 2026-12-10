import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import AppLandingPage from '@/templates/AppLandingPage'
import { LANDING_CONTENT } from '@/content'
import { buildAlternates, isValidLocale } from '@/i18n/config'
import { getLocalizedLanding } from '@/i18n/builders'

export function generateStaticParams() {
  return Object.keys(LANDING_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}): Promise<Metadata> {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) return {}
  const data = await getLocalizedLanding(slug, locale)
  if (!data) return {}
  return {
    title: data.content.seo.title,
    description: data.content.seo.description,
    alternates: buildAlternates(`/apps/${slug}`, locale),
    openGraph: {
      title: data.content.seo.title,
      description: data.content.seo.description,
    },
  }
}

export default async function AppPage({
  params,
}: {
  params: Promise<{ locale: string; slug: string }>
}) {
  const { locale, slug } = await params
  if (!isValidLocale(locale)) notFound()
  const data = await getLocalizedLanding(slug, locale)
  if (!data) notFound()
  return <AppLandingPage content={data.content} locale={locale} ui={data.ui} />
}
