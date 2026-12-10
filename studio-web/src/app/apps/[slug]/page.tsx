import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import AppLandingPage from '@/templates/AppLandingPage'
import { LANDING_CONTENT } from '@/content'

export function generateStaticParams() {
  return Object.keys(LANDING_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params
  const content = LANDING_CONTENT[slug]
  if (!content) return {}
  return {
    title: content.seo.title,
    description: content.seo.description,
    alternates: { canonical: `/apps/${slug}` },
    openGraph: {
      title: content.seo.title,
      description: content.seo.description,
    },
  }
}

export default async function AppPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const content = LANDING_CONTENT[slug]
  if (!content) notFound()
  return <AppLandingPage content={content} />
}
