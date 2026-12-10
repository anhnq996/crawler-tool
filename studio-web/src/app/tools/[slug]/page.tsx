import type { Metadata } from 'next'
import { notFound } from 'next/navigation'
import ToolPage from '@/templates/ToolPage'
import { TOOL_CONTENT } from '@/content'

export function generateStaticParams() {
  return Object.keys(TOOL_CONTENT).map((slug) => ({ slug }))
}

export async function generateMetadata({ params }: { params: Promise<{ slug: string }> }): Promise<Metadata> {
  const { slug } = await params
  const tool = TOOL_CONTENT[slug]
  if (!tool) return {}
  return {
    title: tool.seo.title,
    description: tool.seo.description,
    alternates: { canonical: `/tools/${slug}` },
    openGraph: {
      title: tool.seo.title,
      description: tool.seo.description,
    },
  }
}

export default async function SingleToolPage({ params }: { params: Promise<{ slug: string }> }) {
  const { slug } = await params
  const tool = TOOL_CONTENT[slug]
  if (!tool) notFound()
  return <ToolPage content={tool} />
}
