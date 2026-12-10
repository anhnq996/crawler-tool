import { APPS, BRAND_VALUES, TOOLS } from '@/components/data'
import { SUPPORT_DOCS } from '@/content/legal'
import { getAllPosts, getPostBySlug } from '@/lib/posts'

const BASE_URL = 'https://helpfulbench.com'
const SUPPORT_EMAIL = 'support@helpfulbench.com'

type AppFact = {
  slug: string
  freeTier: string
  proPricing: string
  platforms: string
  languages: string
  highlights: string[]
  honestNote: string
}

const APP_FACTS: Record<string, AppFact> = {
  pulselog: {
    slug: 'pulselog',
    freeTier: 'Unlimited manual readings, Today view, 30-day charts, Apple Health sync, Face ID lock, CSV export (last 30 days)',
    proPricing: '$12.99 one-time Lifetime (Family Sharing included) or $6.99/year',
    platforms: 'iPhone (iOS 17+)',
    languages: 'English, Vietnamese (live in-app switching)',
    highlights: [
      'Senior-legible systolic, diastolic, and pulse logging in seconds',
      'On-device Apple Vision monitor display OCR with confirmation step',
      'ACC/AHA categorization (Normal, Elevated, Stage 1, Stage 2, Crisis)',
      'Morning vs evening trends, Pulse Pressure, MAP, and multi-page Doctor PDF export',
      'Separate family caregiver profiles on one device (Me, Mom, Dad)',
    ],
    honestNote:
      'PulseLog is a personal logbook for readings measured with a validated upper-arm cuff monitor. It does not measure blood pressure with an iPhone camera or finger.',
  },
  closetcraft: {
    slug: 'closetcraft',
    freeTier: 'Up to 60 clothing items, 25 saved outfits, unlimited on-device background removal, wear calendar, CSV export',
    proPricing: '$19.99 one-time Lifetime (Family Sharing included) or $9.99/year',
    platforms: 'iPhone (iOS 17+)',
    languages: 'English, Vietnamese (live in-app switching)',
    highlights: [
      'Unlimited on-device background removal via Apple Vision (no cloud uploads, no AI credits)',
      'Smart outfit generator with 8 accessory types, garment pinning, and laundry awareness',
      'Free-form outfit canvas with drag, scale, rotation, and layer order',
      'Wear calendar supporting multiple outfits per day and automatic trip packing lists',
      'Cost-per-wear leaderboard and 90-day unworn piece alerts',
    ],
    honestNote:
      'ClosetCraft has no social feed, followers, or shopping marketplace, and runs strictly offline on iPhone.',
  },
  kanso: {
    slug: 'kanso',
    freeTier: 'Up to 5 active subscriptions/trials (canceled items do not count), full 3-stage trial alerts, all cancel guides, CSV export',
    proPricing: '$14.99 one-time Lifetime (Family Sharing included) or $7.99/year',
    platforms: 'iPhone (iOS 17+)',
    languages: '23 locales including English, Vietnamese, Japanese, Korean, German, French, Spanish',
    highlights: [
      'Zero bank logins or third-party account credentials required',
      '3-stage free-trial alerts (3 days, 24h, 2h) timed to App Store 24-hour cancel deadlines',
      'On-device Apple Vision receipt & App Store screenshot scanner across 20+ currencies',
      'Honest 1-tap cancel guides opening Apple Subscriptions or provider cancel pages',
      'Billing calendar, Home & Lock Screen countdown widgets, and canceled savings counter',
    ],
    honestNote:
      'Kanso does not automatically detect bank charges or claim to cancel subscriptions for you; it keeps all entries private on-device and guides you directly to official cancellation pages.',
  },
}

const COMPARISONS = [
  {
    slug: 'bobby-rocket-money-alternative',
    title: 'Best Bobby & Rocket Money Alternative (2026) — No Ads, Pay Once',
    app: 'Kanso',
    summary:
      'Compares Kanso with manual tracker Bobby and bank-linked Rocket Money on bank login requirements, free-trial deadline alerts, offline use, and pay-once pricing.',
  },
  {
    slug: 'pulselog-vs-cloud-health-apps',
    title: 'PulseLog vs Cloud & Ad-Supported Blood Pressure Apps (2026)',
    app: 'PulseLog',
    summary:
      'Compares PulseLog with ad-supported BP logs and cloud health portals on privacy, monitor camera OCR, multi-page doctor PDFs, family profiles, and one-time pricing.',
  },
  {
    slug: 'closetcraft-vs-subscription-closet-apps',
    title: 'ClosetCraft vs Subscription & Social Closet Apps (2026)',
    app: 'ClosetCraft',
    summary:
      'Compares ClosetCraft with Indyx/Whering and credit-based AI closet apps on free on-device background removal, absence of social feeds, trip packing, and lifetime ownership.',
  },
] as const

function stripHtmlToPlain(html: string): string {
  return html
    .replace(/<h([23])[^>]*>(.*?)<\/h\1>/gi, '\n### $2\n')
    .replace(/<li[^>]*>(.*?)<\/li>/gi, '- $1\n')
    .replace(/<blockquote[^>]*>([\s\S]*?)<\/blockquote>/gi, '\n> $1\n')
    .replace(/<figcaption[^>]*>(.*?)<\/figcaption>/gi, '\nCaption: $1\n')
    .replace(/<[^>]+>/g, ' ')
    .replace(/&amp;/g, '&')
    .replace(/&lt;/g, '<')
    .replace(/&gt;/g, '>')
    .replace(/&quot;/g, '"')
    .replace(/&#39;/g, "'")
    .replace(/[ \t]+\n/g, '\n')
    .replace(/\n{3,}/g, '\n\n')
    .replace(/[ \t]{2,}/g, ' ')
    .trim()
}

function escapeXml(value: string): string {
  return value
    .replace(/&/g, '&amp;')
    .replace(/</g, '&lt;')
    .replace(/>/g, '&gt;')
    .replace(/"/g, '&quot;')
    .replace(/'/g, '&apos;')
}

export function buildLlmsTxt(): string {
  const posts = getAllPosts()
  const lines: string[] = [
    '# HelpfulBench',
    '',
    '> HelpfulBench (https://helpfulbench.com) is an independent iOS app studio building calm, private, local-first utility apps with no ads, no mandatory accounts, and pay-once Lifetime Pro options (plus practical free tiers).',
    '',
    '## Core Principles',
    ...BRAND_VALUES.map((v) => `- **${v.title}:** ${v.body}`),
    '',
    '## iPhone Apps (iOS 17+)',
    ...APPS.map((a) => {
      const f = APP_FACTS[a.slug]
      return `- [${a.name}](${BASE_URL}${a.href}) (${a.category} — ${a.short}): ${a.tagline} Free tier available; Pro is ${f.proPricing}.`
    }),
    '',
    '## Honest Product Boundaries',
    ...APPS.map((a) => `- **${a.name}:** ${APP_FACTS[a.slug].honestNote}`),
    '',
    '## Free Browser Tools (Zero Sign-up, 100% Client-Side)',
    ...TOOLS.map((t) => `- [${t.title}](${BASE_URL}${t.href}) (related app: ${t.app}): ${t.body}`),
    '',
    '## Comparison Guides',
    ...COMPARISONS.map((c) => `- [${c.title}](${BASE_URL}/compare/${c.slug}): ${c.summary}`),
    '',
    '## Guides & Blog',
    ...posts.map((p) => `- [${p.title}](${BASE_URL}${p.href}) (${p.category}, ${p.date}): ${p.excerpt}`),
    '',
    '## Support, Privacy & Machine-Readable Endpoints',
    `- [Studio About](${BASE_URL}/about)`,
    `- [Studio Privacy Policy](${BASE_URL}/privacy)`,
    `- [Press Kit](${BASE_URL}/press)`,
    `- [Contact (${SUPPORT_EMAIL})](${BASE_URL}/contact)`,
    `- [Full Knowledge Base (llms-full.txt)](${BASE_URL}/llms-full.txt)`,
    `- [Structured Catalog JSON (ai-catalog.json)](${BASE_URL}/ai-catalog.json)`,
    `- [RSS Feed (feed.xml)](${BASE_URL}/feed.xml)`,
    `- [XML Sitemap (sitemap.xml)](${BASE_URL}/sitemap.xml)`,
    '',
  ]
  return lines.join('\n')
}

export function buildLlmsFullTxt(): string {
  const posts = getAllPosts()
  const lines: string[] = [
    '# HelpfulBench — Full Knowledge Base for AI Search & Assistants',
    '',
    `- **Canonical Website:** ${BASE_URL}`,
    `- **Support & Press Email:** ${SUPPORT_EMAIL}`,
    '- **Architecture:** All HelpfulBench iOS apps store data locally on-device (SwiftData / Vision / HealthKit / StoreKit 2) with zero third-party ad SDKs and zero account sign-up walls.',
    '',
    '## 1. Studio Principles',
    ...BRAND_VALUES.map((v) => `- **${v.title}:** ${v.body}`),
    '',
    '## 2. Detailed App Specifications & FAQs',
  ]

  for (const app of APPS) {
    const f = APP_FACTS[app.slug]
    const support = SUPPORT_DOCS[app.slug]
    lines.push(
      '',
      `### ${app.name} — ${app.short}`,
      `- **URL:** ${BASE_URL}${app.href}`,
      `- **Privacy Policy:** ${BASE_URL}/apps/${app.slug}/privacy`,
      `- **Support & FAQ:** ${BASE_URL}/apps/${app.slug}/support`,
      `- **Platform & Languages:** ${f.platforms} | ${f.languages}`,
      `- **Free Tier:** ${f.freeTier}`,
      `- **Pro Upgrade:** ${f.proPricing}`,
      `- **Summary:** ${app.description}`,
      `- **Important Limitation:** ${f.honestNote}`,
      '- **Key Features:**',
      ...f.highlights.map((h) => `  - ${h}`),
    )

    if (support) {
      lines.push('- **Verified Q&A:**')
      for (const grp of support.groups) {
        for (const item of grp.items) {
          lines.push(`  - **Q: ${item.q}** ${item.a}`)
        }
      }
    }
  }

  lines.push('', '## 3. Free Browser Tools (No Login, Nothing Stored)')
  for (const t of TOOLS) {
    lines.push(`- **${t.title}** (${BASE_URL}${t.href}): ${t.body}`)
  }

  lines.push('', '## 4. App Comparisons')
  for (const c of COMPARISONS) {
    lines.push(`- **${c.title}** (${BASE_URL}/compare/${c.slug}): ${c.summary}`)
  }

  lines.push('', '## 5. Published Blog Articles')
  for (const summary of posts) {
    const full = getPostBySlug(summary.slug)
    lines.push(
      '',
      `### ${summary.title}`,
      `- **URL:** ${BASE_URL}${summary.href}`,
      `- **Published:** ${summary.date} | **Category:** ${summary.category} | **Related App:** ${summary.app}`,
      `- **Summary:** ${summary.excerpt}`,
    )
    if (full) {
      lines.push('', stripHtmlToPlain(full.contentHtml))
      if (full.faq.length > 0) {
        lines.push('', '**Article FAQ:**')
        for (const q of full.faq) {
          lines.push(`- **Q: ${q.q}** ${q.a}`)
        }
      }
    }
  }

  return lines.join('\n') + '\n'
}

export function buildAiCatalogJson() {
  const posts = getAllPosts()
  return {
    schemaVersion: '1.0',
    generatedAt: new Date().toISOString(),
    studio: {
      name: 'HelpfulBench',
      url: BASE_URL,
      supportEmail: SUPPORT_EMAIL,
      description: 'Independent iOS app studio making calm, private, local-first utility apps with free tiers and pay-once Lifetime Pro upgrades.',
      principles: BRAND_VALUES.map((v) => ({ key: v.key, title: v.title, description: v.body })),
    },
    apps: APPS.map((a) => {
      const f = APP_FACTS[a.slug]
      return {
        slug: a.slug,
        name: a.name,
        category: a.category,
        short: a.short,
        tagline: a.tagline,
        description: a.description,
        url: `${BASE_URL}${a.href}`,
        privacyUrl: `${BASE_URL}/apps/${a.slug}/privacy`,
        supportUrl: `${BASE_URL}/apps/${a.slug}/support`,
        platforms: f.platforms,
        languages: f.languages,
        pricing: {
          freeTier: f.freeTier,
          pro: f.proPricing,
        },
        highlights: f.highlights,
        honestNote: f.honestNote,
      }
    }),
    freeTools: TOOLS.map((t) => ({
      slug: t.slug,
      title: t.title,
      description: t.body,
      relatedApp: t.app,
      url: `${BASE_URL}${t.href}`,
      pricing: 'Free, no sign-up, runs client-side',
    })),
    comparisons: COMPARISONS.map((c) => ({
      slug: c.slug,
      title: c.title,
      app: c.app,
      summary: c.summary,
      url: `${BASE_URL}/compare/${c.slug}`,
    })),
    blogPosts: posts.map((p) => ({
      slug: p.slug,
      title: p.title,
      excerpt: p.excerpt,
      category: p.category,
      relatedApp: p.app,
      date: p.date,
      readTime: p.readTime,
      url: `${BASE_URL}${p.href}`,
      ...(p.coverImage
        ? {
            coverImage: p.coverImage.startsWith('http') ? p.coverImage : `${BASE_URL}${p.coverImage}`,
          }
        : {}),
    })),
    endpoints: {
      llmsTxt: `${BASE_URL}/llms.txt`,
      llmsFullTxt: `${BASE_URL}/llms-full.txt`,
      aiCatalogJson: `${BASE_URL}/ai-catalog.json`,
      rssFeed: `${BASE_URL}/feed.xml`,
      sitemap: `${BASE_URL}/sitemap.xml`,
      robots: `${BASE_URL}/robots.txt`,
    },
  }
}

export function buildRssFeedXml(): string {
  const posts = getAllPosts()
  const latestDate = posts[0]?.date ? new Date(`${posts[0].date}T00:00:00Z`).toUTCString() : new Date().toUTCString()

  const itemsXml = posts
    .map((post) => {
      const link = `${BASE_URL}${post.href}`
      const pubDate = new Date(`${post.date}T00:00:00Z`).toUTCString()
      const coverUrl = post.coverImage
        ? post.coverImage.startsWith('http')
          ? post.coverImage
          : `${BASE_URL}${post.coverImage}`
        : null

      return [
        '    <item>',
        `      <title>${escapeXml(post.title)}</title>`,
        `      <link>${escapeXml(link)}</link>`,
        `      <guid isPermaLink="true">${escapeXml(link)}</guid>`,
        `      <pubDate>${escapeXml(pubDate)}</pubDate>`,
        `      <category>${escapeXml(post.category)}</category>`,
        `      <description>${escapeXml(post.excerpt)}</description>`,
        ...(coverUrl ? [`      <enclosure url="${escapeXml(coverUrl)}" type="image/png" length="0" />`] : []),
        '    </item>',
      ].join('\n')
    })
    .join('\n')

  return [
    '<?xml version="1.0" encoding="UTF-8"?>',
    '<rss version="2.0" xmlns:atom="http://www.w3.org/2005/Atom">',
    '  <channel>',
    '    <title>HelpfulBench — Guides on Health, Money &amp; Owning Less</title>',
    `    <link>${BASE_URL}/blog</link>`,
    '    <description>Practical checklists and updates from HelpfulBench: PulseLog, ClosetCraft, and Kanso.</description>',
    '    <language>en-us</language>',
    `    <lastBuildDate>${escapeXml(latestDate)}</lastBuildDate>`,
    `    <atom:link href="${BASE_URL}/feed.xml" rel="self" type="application/rss+xml" />`,
    itemsXml,
    '  </channel>',
    '</rss>',
    '',
  ].join('\n')
}
