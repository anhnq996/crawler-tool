import type { MetadataRoute } from 'next'

const AI_AND_SEARCH_BOTS = [
  'Googlebot',
  'Google-Extended',
  'Google-CloudVertexBot',
  'Google-Agent',
  'Google-GeminiNotebook',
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
  'Meta-ExternalFetcher',
  'meta-webindexer',
  'DuckAssistBot',
  'Amazonbot',
  'Amzn-SearchBot',
  'Amzn-User',
  'MistralAI-User',
  'cohere-ai',
  'xAI-Bot',
]

const ALLOWED_PATHS = [
  '/',
  '/llms.txt',
  '/llms-full.txt',
  '/ai-catalog.json',
  '/.well-known/ai.txt',
  '/ai/summary.json',
  '/ai/faq.json',
  '/ai/service.json',
  '/feed.xml',
]

export default function robots(): MetadataRoute.Robots {
  return {
    rules: [
      {
        userAgent: '*',
        allow: ALLOWED_PATHS,
        disallow: ['/api/', '/components', '/*/components'],
      },
      ...AI_AND_SEARCH_BOTS.map((userAgent) => ({
        userAgent,
        allow: ALLOWED_PATHS,
        disallow: ['/api/', '/components', '/*/components'],
      })),
    ],
    sitemap: 'https://helpfulbench.com/sitemap.xml',
  }
}
