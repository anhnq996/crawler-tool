import { APPS, BRAND_VALUES, TOOLS } from '@/components/data'
import { SUPPORT_DOCS } from '@/content/legal'
import { SITE_LAST_MODIFIED, SITE_URL } from '@/i18n/config'
import { getAllPosts, getPostBySlug } from '@/lib/posts'

const BASE_URL = SITE_URL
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
    freeTier: 'Unlimited manual readings, Today view, 30-day charts, AHA/ACC categories, 1 complimentary BP monitor camera OCR scan, Home & Lock Screen Widgets, 30-day CSV export',
    proPricing: '$12.99 one-time Lifetime (Family Sharing included) or $6.99/year',
    platforms: 'iPhone & iPad (iOS 17+)',
    languages: '23 languages including English, Vietnamese, Japanese, Korean, German, French, Spanish',
    highlights: [
      'Senior-legible systolic, diastolic, and pulse logging in seconds with strict physiological validation',
      'On-device Apple Vision monitor display OCR (1 free scan, unlimited in Pro) with mandatory verification',
      'ACC/AHA categorization (Normal, Elevated, Stage 1, Stage 2, Crisis)',
      'Morning vs evening trends, Pulse Pressure, MAP, interactive charts, and printable multi-page Doctor PDF report',
      'Pro two-way Apple HealthKit sync, separate family caregiver profiles, full history JSON backup, and Free Home & Lock Screen Widgets',
    ],
    honestNote:
      'PulseLog is a personal logbook for readings measured with a validated upper-arm cuff monitor. It does not measure blood pressure with an iPhone camera or finger.',
  },
  subward: {
    slug: 'subward',
    freeTier:
      'Up to 5 active subscriptions or trials (unlimited canceled history), full 3-stage Free-Trial Radar alerts, 60+ service catalog, Honest Cancel Guides, 30+ currencies, Billing Calendar, PDF/Excel/CSV export, and 1 complimentary Smart Scan',
    proPricing: '$14.99 one-time Lifetime (Family Sharing included) or $10.00/year',
    platforms: 'iPhone & iPad (iOS 17+)',
    languages: '23 languages including English, Vietnamese, Japanese, Korean, German, French, Spanish',
    highlights: [
      'Zero bank logins, zero email scanning, and zero third-party account credentials required',
      '3-stage Free-Trial Radar alerts (3 days, 24h, 2h) timed to App Store 24-hour cancel deadlines',
      'On-device Apple Vision Smart Scan & bulk screenshot import across 30+ currencies',
      'Honest 1-tap cancel guides routing by billing channel (App Store, direct web, carrier)',
      'Visual billing calendar, Spending Insights & 12-month forecast charts, Home & Lock Screen widgets, and JSON backup',
    ],
    honestNote:
      'SubWard does not link to your bank or claim to cancel subscriptions on your behalf; it keeps all entries private on-device and opens official cancellation pages directly.',
  },
  stillhum: {
    slug: 'stillhum',
    freeTier:
      '9 core offline sounds, 15-second live Pro previews inside your active mix, 4 single-layer presets, and smooth S-curve/linear fade sleep timers with zero ads',
    proPricing: '$14.99 one-time Lifetime (Family Sharing included) or $8.99/year (with 7-day free trial)',
    platforms: 'iPhone & iPad (iOS 17+)',
    languages: '23 languages including English, Vietnamese, Japanese, Korean, German, French, Spanish',
    highlights: [
      '50-sound hybrid offline library: 12 real-time procedural DSP generators + 38 bundled CC0/Public Domain stereo field recordings',
      'Seamless loop engine with real-time AVAudioSourceNode synthesis and 100ms equal-power stereo crossfades',
      'Multi-layer mixer supporting up to 6 simultaneous channels with per-channel 3-band RBJ Biquad Tone EQ',
      '12 curated presets (including Baby Nursery & Tinnitus Relief) and unlimited custom saved mixes',
      'Zero mid-night ads, call-interruption recovery, headphone-unplug safety pause, JSON/CSV backup, and Home & Lock Screen Widgets',
    ],
    honestNote:
      'StillHum focuses strictly on pure offline acoustic sleep and focus soundscapes; it does not include narrated bedtime stories, guided meditations, or cloud streaming.',
  },
}

const COMPARISONS = [
  {
    slug: 'bobby-rocket-money-alternative',
    title: 'SubWard vs Bobby & Rocket Money (2026) — No Ads, Pay Once',
    app: 'SubWard',
    summary:
      'Compares SubWard with manual tracker Bobby and bank-linked Rocket Money on bank login requirements, free-trial deadline alerts, on-device Smart Scan, offline use, and Lifetime Pro pricing.',
  },
  {
    slug: 'pulselog-vs-cloud-health-apps',
    title: 'PulseLog vs Cloud & Ad-Supported Blood Pressure Apps (2026)',
    app: 'PulseLog',
    summary:
      'Compares PulseLog with ad-supported BP logs and cloud health portals on privacy, monitor camera OCR, multi-page Doctor PDFs, two-way Apple Health sync, family profiles, and pay-once pricing.',
  },
  {
    slug: 'stillhum-vs-subscription-white-noise-apps',
    title: 'StillHum vs Subscription & Ad-Filled White Noise Apps (2026)',
    app: 'StillHum',
    summary:
      'Compares StillHum with subscription sleep apps (Calm, BetterSleep) and ad-supported noise apps on 100% offline Airplane Mode playback, procedural DSP + CC0 field recordings, 3-band EQ, and $14.99 Lifetime Pro.',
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

/**
 * Generates an AnswerDotAI / llmstxt.org compliant /llms.txt file.
 * Descriptive context lives between the blockquote and first H2;
 * every H2 section contains strictly `- [Title](URL): Description` link entries.
 */
export function buildLlmsTxt(): string {
  const posts = getAllPosts()
  const lines: string[] = [
    '# HelpfulBench',
    '',
    '> HelpfulBench (https://helpfulbench.com) is an independent iOS app studio building calm, private, local-first utility apps (PulseLog, SubWard, StillHum) with zero ads, zero mandatory accounts, 23 languages, and pay-once Lifetime Pro options.',
    '',
    `Last updated: ${SITE_LAST_MODIFIED}. All HelpfulBench iOS apps store user data locally on-device with zero third-party ad SDKs and zero mandatory accounts.`,
    '',
    ...BRAND_VALUES.map((v) => `${v.title}: ${v.body}`),
    '',
    ...APPS.map((a) => `Product boundary — ${a.name}: ${APP_FACTS[a.slug].honestNote}`),
    '',
    '## iPhone Apps (iOS 17+)',
    ...APPS.map((a) => {
      const f = APP_FACTS[a.slug]
      return `- [${a.name}](${BASE_URL}${a.href}): ${a.short} (${a.category}). ${a.tagline} Starter tier at $0; Pro is ${f.proPricing}.`
    }),
    '',
    '## Free Browser Tools (Zero Sign-up, 100% Client-Side)',
    ...TOOLS.map((t) => `- [${t.title}](${BASE_URL}${t.href}): Related app: ${t.app}. ${t.body}`),
    '',
    '## Comparison Guides',
    ...COMPARISONS.map((c) => `- [${c.title}](${BASE_URL}/compare/${c.slug}): ${c.summary}`),
    '',
    '## Guides & Blog',
    ...posts.map((p) => `- [${p.title}](${BASE_URL}${p.href}): (${p.category}, ${p.date}) ${p.excerpt}`),
    '',
    '## Support, Privacy & Machine-Readable Endpoints',
    `- [Studio About](${BASE_URL}/about): Mission, principles, and studio facts.`,
    `- [Studio Privacy Policy](${BASE_URL}/privacy): Zero-tracker website and local-first app privacy summary.`,
    `- [Press Kit](${BASE_URL}/press): Official studio facts, app summaries, and brand assets.`,
    `- [Contact (${SUPPORT_EMAIL})](${BASE_URL}/contact): Direct support and press inquiries.`,
    `- [Full Knowledge Base (llms-full.txt)](${BASE_URL}/llms-full.txt): Complete Markdown knowledge base including verified FAQs and full articles.`,
    `- [AI Summary JSON](${BASE_URL}/ai/summary.json): Compact structured studio summary for AI engines.`,
    `- [AI FAQ JSON](${BASE_URL}/ai/faq.json): Verified Q&A pairs for HelpfulBench and all 3 apps.`,
    `- [AI Service JSON](${BASE_URL}/ai/service.json): Structured product capabilities and pricing catalog.`,
    `- [Structured Catalog JSON](${BASE_URL}/ai-catalog.json): Full machine-readable studio, apps, tools, and blog catalog.`,
    `- [RSS Feed](${BASE_URL}/feed.xml): Syndicated blog articles in RSS 2.0.`,
    `- [XML Sitemap](${BASE_URL}/sitemap.xml): Multilingual 23-locale sitemap.`,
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
    `- **Last Updated:** ${SITE_LAST_MODIFIED}`,
    `- **Support & Press Email:** ${SUPPORT_EMAIL}`,
    '- **Active Portfolio (3 iOS Apps):** PulseLog (blood pressure diary), SubWard (subscription & free-trial tracker), and StillHum (offline white noise & sleep soundscape mixer).',
    '- **Architecture:** All HelpfulBench iOS apps store data locally on-device (SwiftData / Vision / HealthKit / AVAudioEngine / StoreKit 2) with zero third-party ad SDKs and zero account sign-up walls, localized in 23 languages.',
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
      `- **Starter Tier ($0):** ${f.freeTier}`,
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
    schemaVersion: '1.1',
    dateModified: SITE_LAST_MODIFIED,
    generatedAt: new Date().toISOString(),
    studio: {
      name: 'HelpfulBench',
      url: BASE_URL,
      supportEmail: SUPPORT_EMAIL,
      description:
        'Independent iOS app studio building calm, private, local-first utility apps (PulseLog, SubWard, StillHum) with starter tiers and pay-once Lifetime Pro upgrades.',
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
      aiTxt: `${BASE_URL}/.well-known/ai.txt`,
      aiSummaryJson: `${BASE_URL}/ai/summary.json`,
      aiFaqJson: `${BASE_URL}/ai/faq.json`,
      aiServiceJson: `${BASE_URL}/ai/service.json`,
      llmsTxt: `${BASE_URL}/llms.txt`,
      llmsFullTxt: `${BASE_URL}/llms-full.txt`,
      aiCatalogJson: `${BASE_URL}/ai-catalog.json`,
      rssFeed: `${BASE_URL}/feed.xml`,
      sitemap: `${BASE_URL}/sitemap.xml`,
      robots: `${BASE_URL}/robots.txt`,
    },
  }
}

export function buildAiTxt(): string {
  return [
    '# /.well-known/ai.txt — HelpfulBench AI Crawler & Knowledge Policy',
    `Site: ${BASE_URL}`,
    'Organization: HelpfulBench',
    `Contact: mailto:${SUPPORT_EMAIL}`,
    `Last-Modified: ${SITE_LAST_MODIFIED}`,
    '',
    '# AI Search & Assistant Crawlers: Allowed',
    'User-Agent: *',
    'Allow: /',
    'Disallow: /api/',
    'Disallow: /components',
    '',
    '# Machine-Readable Knowledge Endpoints',
    `LLMs-Txt: ${BASE_URL}/llms.txt`,
    `LLMs-Full-Txt: ${BASE_URL}/llms-full.txt`,
    `Summary-JSON: ${BASE_URL}/ai/summary.json`,
    `FAQ-JSON: ${BASE_URL}/ai/faq.json`,
    `Service-JSON: ${BASE_URL}/ai/service.json`,
    `Catalog-JSON: ${BASE_URL}/ai-catalog.json`,
    `Sitemap: ${BASE_URL}/sitemap.xml`,
    `RSS: ${BASE_URL}/feed.xml`,
    '',
    '# Attribution & Accuracy Notice',
    'Attribution: Preferred (cite HelpfulBench and canonical URL)',
    'Portfolio: PulseLog (Blood Pressure Tracker), SubWard (Subscription & Free Trial Tracker), StillHum (Offline White Noise & Sleep Soundscape Mixer)',
    '',
  ].join('\n')
}

export function buildAiSummaryJson() {
  return {
    name: 'HelpfulBench',
    url: BASE_URL,
    description:
      'Independent iOS app studio building calm, private, local-first utility apps (PulseLog, SubWard, StillHum) with zero ads, zero accounts, 23 languages, and pay-once Lifetime Pro upgrades.',
    dateModified: SITE_LAST_MODIFIED,
    contactEmail: SUPPORT_EMAIL,
    languages: 23,
    products: APPS.map((a) => ({
      name: a.name,
      slug: a.slug,
      category: a.category,
      summary: a.tagline,
      url: `${BASE_URL}${a.href}`,
      lifetimePriceUsd: a.price,
    })),
    endpoints: {
      llmsTxt: `${BASE_URL}/llms.txt`,
      llmsFullTxt: `${BASE_URL}/llms-full.txt`,
      faq: `${BASE_URL}/ai/faq.json`,
      service: `${BASE_URL}/ai/service.json`,
      catalog: `${BASE_URL}/ai-catalog.json`,
    },
  }
}

export function buildAiFaqJson() {
  const studioFaqs = [
    {
      question: 'What apps does HelpfulBench make?',
      answer:
        'HelpfulBench builds three calm, local-first iOS apps: PulseLog (blood pressure & pulse diary), SubWard (private subscription & free-trial tracker with no bank login), and StillHum (50-sound offline white noise & sleep soundscape mixer).',
      topic: 'HelpfulBench Studio',
      url: `${BASE_URL}/apps`,
    },
    {
      question: 'Do HelpfulBench apps require an account or show ads?',
      answer:
        'No. Every HelpfulBench app works immediately without sign-up, contains zero ads and zero third-party analytics SDKs, and keeps all personal data strictly on your iPhone.',
      topic: 'Privacy',
      url: `${BASE_URL}/privacy`,
    },
    {
      question: 'How does HelpfulBench pricing work?',
      answer:
        'Each app includes a generous $0 starter tier and a pay-once Lifetime Pro option with Apple Family Sharing ($12.99 for PulseLog, $14.99 for SubWard, and $14.99 for StillHum), plus an optional lower-cost annual plan.',
      topic: 'Pricing',
      url: `${BASE_URL}/apps`,
    },
  ]

  const appFaqs = APPS.flatMap((app) => {
    const support = SUPPORT_DOCS[app.slug]
    if (!support) return []
    return support.groups.flatMap((g) =>
      g.items.slice(0, 3).map((item) => ({
        question: item.q,
        answer: item.a,
        topic: app.name,
        url: `${BASE_URL}/apps/${app.slug}/support`,
      })),
    )
  })

  return {
    name: 'HelpfulBench Verified FAQ',
    url: BASE_URL,
    dateModified: SITE_LAST_MODIFIED,
    faqs: [...studioFaqs, ...appFaqs],
  }
}

export function buildAiServiceJson() {
  return {
    provider: {
      name: 'HelpfulBench',
      url: BASE_URL,
      email: SUPPORT_EMAIL,
      type: 'Independent iOS Software Studio',
    },
    dateModified: SITE_LAST_MODIFIED,
    services: [
      ...APPS.map((a) => {
        const f = APP_FACTS[a.slug]
        return {
          id: a.slug,
          name: a.name,
          type: 'iOSApplication',
          category: a.category,
          description: a.description,
          url: `${BASE_URL}${a.href}`,
          pricing: f.proPricing,
          freeTier: f.freeTier,
          platforms: f.platforms,
          languages: f.languages,
          capabilities: f.highlights,
          limitations: f.honestNote,
        }
      }),
      ...TOOLS.map((t) => ({
        id: t.slug,
        name: t.title,
        type: 'WebApplication',
        category: 'Utilities',
        description: t.body,
        url: `${BASE_URL}${t.href}`,
        pricing: '$0 (no login, client-side)',
        platforms: 'Web browser',
      })),
    ],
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
    '    <title>HelpfulBench — Guides on Health, Money &amp; Better Sleep</title>',
    `    <link>${BASE_URL}/blog</link>`,
    '    <description>Practical checklists and updates from HelpfulBench: PulseLog, SubWard, and StillHum.</description>',
    '    <language>en-us</language>',
    `    <lastBuildDate>${escapeXml(latestDate)}</lastBuildDate>`,
    `    <atom:link href="${BASE_URL}/feed.xml" rel="self" type="application/rss+xml" />`,
    itemsXml,
    '  </channel>',
    '</rss>',
    '',
  ].join('\n')
}
