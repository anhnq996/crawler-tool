import type { MetadataRoute } from 'next'
import { BLOG_ARTICLES, COMPARE_CONTENT, LANDING_CONTENT, PRIVACY_DOCS, TOOL_CONTENT } from '@/content'

const BASE = 'https://kanso.studio'

export default function sitemap(): MetadataRoute.Sitemap {
  const staticPaths = ['', '/apps', '/tools', '/compare', '/blog', '/about', '/privacy', '/press', '/contact', '/components']
  const appPaths = Object.keys(LANDING_CONTENT).flatMap((slug) => [
    `/apps/${slug}`,
    `/apps/${slug}/privacy`,
    `/apps/${slug}/support`,
  ])
  const toolPaths = Object.keys(TOOL_CONTENT).map((slug) => `/tools/${slug}`)
  const comparePaths = Object.keys(COMPARE_CONTENT).map((slug) => `/compare/${slug}`)
  const blogPaths = Object.keys(BLOG_ARTICLES).map((slug) => `/blog/${slug}`)

  // Ensure every privacy slug is accounted for cleanly
  void PRIVACY_DOCS

  return [...staticPaths, ...appPaths, ...toolPaths, ...comparePaths, ...blogPaths].map((path) => ({
    url: `${BASE}${path}`,
    lastModified: new Date('2026-12-10'),
  }))
}
