import { buildAiTxt } from '@/lib/geo'

export const revalidate = 300

export function GET() {
  return new Response(buildAiTxt(), {
    headers: {
      'Content-Type': 'text/plain; charset=utf-8',
      'Cache-Control': 'public, s-maxage=300, stale-while-revalidate=3600',
    },
  })
}
