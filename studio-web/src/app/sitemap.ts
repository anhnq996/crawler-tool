import type { MetadataRoute } from 'next'
import { COMPARE_CONTENT, LANDING_CONTENT, PRIVACY_DOCS, TOOL_CONTENT } from '@/content'
import { getAllPosts } from '@/lib/posts'

export const revalidate = 60

const BASE = 'https://helpfulbench.com'

export default function sitemap(): MetadataRoute.Sitemap {
  const staticPaths = ['', '/apps', '/tools', '/compare', '/blog', '/about', '/privacy', '/press', '/contact'].map(
    (path) => ({
      url: `${BASE}${path}`,
      lastModified: new Date('2026-12-10'),
    }),
  )

  const appEntries = Object.keys(LANDING_CONTENT).flatMap((slug) =>
    [`/apps/${slug}`, `/apps/${slug}/privacy`, `/apps/${slug}/support`].map((path) => ({
      url: `${BASE}${path}`,
      lastModified: new Date('2026-12-10'),
    })),
  )

  const toolEntries = Object.keys(TOOL_CONTENT).map((slug) => ({
    url: `${BASE}/tools/${slug}`,
    lastModified: new Date('2026-12-10'),
  }))

  const compareEntries = Object.keys(COMPARE_CONTENT).map((slug) => ({
    url: `${BASE}/compare/${slug}`,
    lastModified: new Date('2026-12-10'),
  }))

  const blogEntries = getAllPosts().map((post) => ({
    url: `${BASE}${post.href}`,
    lastModified: new Date(post.date + 'T00:00:00Z'),
  }))

  void PRIVACY_DOCS

  return [...staticPaths, ...appEntries, ...toolEntries, ...compareEntries, ...blogEntries]
}
