import type { MetadataRoute } from 'next'

const AI_AND_SEARCH_BOTS = [
  'Googlebot',
  'Google-Extended',
  'Bingbot',
  'OAI-SearchBot',
  'GPTBot',
  'ChatGPT-User',
  'PerplexityBot',
  'Perplexity-User',
  'ClaudeBot',
  'Claude-SearchBot',
  'Claude-User',
  'Applebot',
  'Applebot-Extended',
  'Meta-ExternalAgent',
  'DuckAssistBot',
]

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: '*',
        allow: ['/', '/llms.txt', '/llms-full.txt', '/ai-catalog.json', '/feed.xml'],
        disallow: ['/api/', '/components', '/*/components'],
      },
      ...AI_AND_SEARCH_BOTS.map((userAgent) => ({
        userAgent,
        allow: ['/', '/llms.txt', '/llms-full.txt', '/ai-catalog.json', '/feed.xml'],
        disallow: ['/api/', '/components', '/*/components'],
      })),
    ],
    sitemap: 'https://helpfulbench.com/sitemap.xml',
  }
}
