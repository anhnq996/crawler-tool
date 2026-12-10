import { NextResponse } from 'next/server'
import { buildRssFeedXml } from '@/lib/geo'

export const revalidate = 300

export function GET() {
  return new NextResponse(buildRssFeedXml(), {
    status: 200,
    headers: {
      'Content-Type': 'application/rss+xml; charset=utf-8',
      'Cache-Control': 'public, max-age=300, stale-while-revalidate=3600',
    },
  })
}
