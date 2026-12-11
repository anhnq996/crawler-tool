import { buildAiServiceJson } from '@/lib/geo'

export const revalidate = 300

export function GET() {
  return Response.json(buildAiServiceJson(), {
    headers: {
      'Cache-Control': 'public, s-maxage=300, stale-while-revalidate=3600',
    },
  })
}
