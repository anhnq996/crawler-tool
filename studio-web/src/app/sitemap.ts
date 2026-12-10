import type { MetadataRoute } from 'next'
import { COMPARE_CONTENT, LANDING_CONTENT, PRIVACY_DOCS, TOOL_CONTENT } from '@/content'
import { getAllPosts } from '@/lib/posts'
import { SITE_URL, buildSitemapLanguages } from '@/i18n/config'

export const revalidate = 60

export default function sitemap(): MetadataRoute.Sitemap {
  const staticPaths = ['/', '/apps', '/tools', '/compare', '/blog', '/about', '/privacy', '/press', '/contact'].map(
    (path) => ({
      url: `${SITE_URL}${path === '/' ? '' : path}`,
      lastModified: new Date('2026-12-10'),
      alternates: { languages: buildSitemapLanguages(path) },
    }),
  )

  const appLandingEntries = Object.keys(LANDING_CONTENT).map((slug) => {
    const path = `/apps/${slug}`
    return {
      url: `${SITE_URL}${path}`,
      lastModified: new Date('2026-12-10'),
      alternates: { languages: buildSitemapLanguages(path) },
    }
  })

  const appLegalEntries = Object.keys(PRIVACY_DOCS).flatMap((slug) =>
    [`/apps/${slug}/privacy`, `/apps/${slug}/support`].map((path) => ({
      url: `${SITE_URL}${path}`,
      lastModified: new Date('2026-12-10'),
      alternates: { languages: buildSitemapLanguages(path) },
    })),
  )

  const toolEntries = Object.keys(TOOL_CONTENT).map((slug) => {
    const path = `/tools/${slug}`
    return {
      url: `${SITE_URL}${path}`,
      lastModified: new Date('2026-12-10'),
      alternates: { languages: buildSitemapLanguages(path) },
    }
  })

  const compareEntries = Object.keys(COMPARE_CONTENT).map((slug) => {
    const path = `/compare/${slug}`
    return {
      url: `${SITE_URL}${path}`,
      lastModified: new Date('2026-12-10'),
      alternates: { languages: buildSitemapLanguages(path) },
    }
  })

  const blogEntries = getAllPosts().map((post) => ({
    url: `${SITE_URL}${post.href}`,
    lastModified: new Date(post.date + 'T00:00:00Z'),
    alternates: { languages: buildSitemapLanguages(post.href) },
  }))

  return [...staticPaths, ...appLandingEntries, ...appLegalEntries, ...toolEntries, ...compareEntries, ...blogEntries]
}
