import type { Metadata } from 'next'
import ComponentLibraryView from '@/components/ComponentLibraryView'

export const metadata: Metadata = {
  title: 'Component Library — HelpfulBench Design System',
  description: 'Interactive showcase of shared design tokens, typography, responsive frames, and marketing components for HelpfulBench.',
  alternates: { canonical: '/components' },
  robots: { index: false, follow: false },
}

export default function ComponentsPage() {
  return <ComponentLibraryView />
}
