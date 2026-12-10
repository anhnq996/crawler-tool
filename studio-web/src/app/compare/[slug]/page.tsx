import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import ComparisonPage from '@/templates/ComparisonPage'
import { COMPARE_CONTENT } from '@/content'

export function generateStaticParams() {
  return Object.keys(COMPARE_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params
  const comparison = COMPARE_CONTENT[slug]
  if (!comparison) return {}
  return {
    title: comparison.seo.title,
    description: comparison.seo.description,
    alternates: { canonical: `/compare/${slug}` },
    openGraph: {
      title: comparison.seo.title,
      description: comparison.seo.description,
    },
  }
}

export default async function SingleComparePage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const comparison = COMPARE_CONTENT[slug]
  if (!comparison) notFound()
  return <ComparisonPage content={comparison} />
}
