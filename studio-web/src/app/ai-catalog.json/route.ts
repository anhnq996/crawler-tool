import { NextResponse } from 'next/server'
import { buildAiCatalogJson } from '@/lib/geo'

export const revalidate = 300

export function GET() {
  return NextResponse.json(buildAiCatalogJson(), {
    status: 200,
    headers: {
      'Cache-Control': 'public, max-age=300, stale-while-revalidate=3600',
    },
  })
}
