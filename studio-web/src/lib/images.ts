import fs from 'node:fs'
import path from 'node:path'

const ALLOWED_MIME: Record<string, string> = {
  '.png': 'image/png',
  '.jpg': 'image/jpeg',
  '.jpeg': 'image/jpeg',
  '.webp': 'image/webp',
  '.avif': 'image/avif',
  '.gif': 'image/gif',
  '.svg': 'image/svg+xml',
}

const SAFE_SEGMENT = /^[a-zA-Z0-9._-]+$/

export function getImagesDir(): string {
  const configured = process.env.IMAGES_DIR?.trim()
  return configured ? path.resolve(configured) : path.join(process.cwd(), 'content', 'images')
}

export type ResolvedImage = {
  filePath: string
  contentType: string
  isSvg: boolean
}

export function resolveSafeImagePath(segments: string[]): ResolvedImage | null {
  if (!Array.isArray(segments) || segments.length < 1 || segments.length > 4) {
    return null
  }

  for (const seg of segments) {
    if (!seg || seg === '.' || seg === '..' || seg.startsWith('.') || !SAFE_SEGMENT.test(seg)) {
      return null
    }
  }

  const last = segments[segments.length - 1]
  const ext = path.extname(last).toLowerCase()
  const contentType = ALLOWED_MIME[ext]
  if (!contentType) {
    return null
  }

  const root = getImagesDir()
  const resolved = path.resolve(root, ...segments)
  if (!resolved.startsWith(root + path.sep)) {
    return null
  }

  try {
    const stat = fs.statSync(resolved)
    if (!stat.isFile()) return null
  } catch {
    return null
  }

  return {
    filePath: resolved,
    contentType,
    isSvg: ext === '.svg',
  }
}
