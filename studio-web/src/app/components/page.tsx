import type { Metadata } from 'next'
import ComponentLibraryView from '@/components/ComponentLibraryView'

export const metadata: Metadata = {
  title: 'Component Library — Kanso Studio Design System',
  description: 'Interactive showcase of shared design tokens, typography, responsive frames, and marketing components for Kanso Studio.',
  alternates: { canonical: '/components' },
}

export default function ComponentsPage() {
  return <ComponentLibraryView />
}
