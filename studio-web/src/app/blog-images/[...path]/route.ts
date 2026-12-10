import fs from 'node:fs'
import { NextResponse } from 'next/server'
import { resolveSafeImagePath } from '@/lib/images'

function buildHeaders(contentType: string, etag: string, size: number, isSvg: boolean): Headers {
  const headers = new Headers()
  headers.set('Content-Type', contentType)
  headers.set('Content-Length', String(size))
  headers.set('Cache-Control', 'public, max-age=86400, stale-while-revalidate=604800')
  headers.set('ETag', etag)
  headers.set('X-Content-Type-Options', 'nosniff')
  if (isSvg) {
    headers.set('Content-Security-Policy', "default-src 'none'; sandbox")
  }
  return headers
}

export async function GET(request: Request, context: { params: Promise<{ path: string[] }> }) {
  const { path: segments } = await context.params
  const resolved = resolveSafeImagePath(segments)
  if (!resolved) {
    return new NextResponse('Not Found', { status: 404 })
  }

  const stat = fs.statSync(resolved.filePath)
  const etag = `W/"${stat.size}-${Math.trunc(stat.mtimeMs)}"`
  const headers = buildHeaders(resolved.contentType, etag, stat.size, resolved.isSvg)

  if (request.headers.get('if-none-match') === etag) {
    return new NextResponse(null, { status: 304, headers })
  }

  const bytes = fs.readFileSync(resolved.filePath)
  return new NextResponse(bytes, { status: 200, headers })
}

export async function HEAD(request: Request, context: { params: Promise<{ path: string[] }> }) {
  const { path: segments } = await context.params
  const resolved = resolveSafeImagePath(segments)
  if (!resolved) {
    return new NextResponse(null, { status: 404 })
  }

  const stat = fs.statSync(resolved.filePath)
  const etag = `W/"${stat.size}-${Math.trunc(stat.mtimeMs)}"`
  const headers = buildHeaders(resolved.contentType, etag, stat.size, resolved.isSvg)

  if (request.headers.get('if-none-match') === etag) {
    return new NextResponse(null, { status: 304, headers })
  }

  return new NextResponse(null, { status: 200, headers })
}
