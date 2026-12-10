import type { Metadata } from 'next'
import ComponentLibraryView from '@/components/ComponentLibraryView'
import { buildAlternates, isValidLocale } from '@/i18n/config'

export async function generateMetadata({ params }: { params: Promise<{ locale: string }> }): Promise<Metadata> {
  const { locale } = await params
  if (!isValidLocale(locale)) return {}
  return {
    title: 'Component Library — HelpfulBench Design System',
    description: 'Interactive showcase of shared design tokens, typography, responsive frames, and marketing components for HelpfulBench.',
    alternates: buildAlternates('/components', locale),
    robots: { index: false, follow: false },
  }
}

export default function ComponentsPage() {
  return <ComponentLibraryView />
}
