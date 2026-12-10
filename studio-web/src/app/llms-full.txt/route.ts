import { NextResponse } from 'next/server'
import { buildLlmsFullTxt } from '@/lib/geo'

export const revalidate = 300

export function GET() {
  return new NextResponse(buildLlmsFullTxt(), {
    status: 200,
    headers: {
      'Content-Type': 'text/plain; charset=utf-8',
      'Cache-Control': 'public, max-age=300, stale-while-revalidate=3600',
    },
  })
}
