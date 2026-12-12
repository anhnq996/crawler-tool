export type AppGlyph = 'pulse' | 'subward' | 'wave'

export type AppInfo = {
  slug: string
  name: string
  appStoreTitle?: string
  category: string
  tagline: string
  description: string
  price: string
  annualPrice?: string
  trialNote?: string
  /** Free download with a one-time Pro unlock at `price`. */
  freeTier?: boolean
  accent: string
  accentSoft: string
  glyph: AppGlyph
  /** Short descriptor, e.g. "Blood pressure diary". */
  short: string
  /** App Store rating snapshot. */
  rating: number
  ratingCount: string
  href: string
  appStoreUrl: string
  /** Optional secondary highlight, e.g. SubWard's green savings accent. */
  highlight?: { label: string; color: string; soft: string }
}

export const APPS: AppInfo[] = [
  {
    slug: 'pulselog',
    name: 'PulseLog',
    appStoreTitle: 'PulseLog: Blood Pressure Log',
    category: 'Health',
    short: 'Blood Pressure Log & Heart Diary',
    tagline: 'Log blood pressure in seconds, scan your cuff monitor on-device, and share Doctor PDFs.',
    description:
      'Log systolic, diastolic, and pulse readings in seconds with ACC/AHA classification, 1 complimentary monitor OCR scan, Home & Lock Screen Widgets, optional Pro Apple Health sync, and Doctor PDF reports. Zero ads, zero account.',
    rating: 4.8,
    ratingCount: '2.1K',
    price: '$12.99',
    annualPrice: '$6.99/yr',
    freeTier: true,
    accent: '#1D4ED8',
    accentSoft: '#E8EEFC',
    glyph: 'pulse',
    href: '/apps/pulselog',
    appStoreUrl: 'https://apps.apple.com/app/id6846340922',
  },
  {
    slug: 'subward',
    name: 'SubWard',
    appStoreTitle: 'SubWard: Subscription Tracker',
    category: 'Finance',
    short: 'Subscription & Free Trial Tracker',
    tagline: 'Catch every renewal and free trial before it charges you — with zero bank logins.',
    description:
      'Track up to 5 active subscriptions at $0 with 3-stage Free-Trial Radar alerts, 60+ service templates, Honest 1-Tap Cancel Guides, 30+ currencies, and PDF/Excel/CSV export. Upgrade once for $14.99 Lifetime or $10.00/yr.',
    rating: 4.9,
    ratingCount: '1.4K',
    price: '$14.99',
    annualPrice: '$10.00/yr',
    freeTier: true,
    accent: '#1D4ED8',
    accentSoft: '#E8EEFC',
    glyph: 'subward',
    href: '/apps/subward',
    appStoreUrl: 'https://apps.apple.com/app/id6845565202',
    highlight: { label: 'Tracks savings', color: '#15803D', soft: '#E6F4EA' },
  },
  {
    slug: 'stillhum',
    name: 'StillHum',
    appStoreTitle: 'StillHum: White Noise Machine',
    category: 'Health',
    short: 'White Noise & Sleep Soundscape Mixer',
    tagline: 'Blend 50 offline sleep sounds and real-time noise colors with zero ads.',
    description:
      'Combine 12 pure procedural DSP noise generators and 38 bundled CC0 stereo field recordings with smooth S-curve fade timers, 6-channel mixing, and 3-band EQ. Start with 9 sounds at $0, try Pro free for 7 days ($8.99/yr), or own Lifetime for $14.99.',
    rating: 4.8,
    ratingCount: '920',
    price: '$14.99',
    annualPrice: '$8.99/yr',
    trialNote: '7-day free trial',
    freeTier: true,
    accent: '#334155',
    accentSoft: '#E2E8F0',
    glyph: 'wave',
    href: '/apps/stillhum',
    appStoreUrl: 'https://apps.apple.com/app/id6845826964',
  },
]

export const LEGAL_APPS: AppInfo[] = [...APPS]

export const BRAND_VALUES = [
  { key: 'ads', title: 'No ads, ever', body: 'Nothing competes for your attention. The app is the whole product.' },
  { key: 'account', title: 'No account', body: 'Open the app and start. No email, no password, no sign-up wall.' },
  { key: 'device', title: 'Data stays on device', body: 'Your entries live on your iPhone. We never see, sell, or sync them.' },
  { key: 'price', title: 'Pay once', body: 'One honest Lifetime Pro price with Family Sharing — plus generous free tiers.' },
] as const

export type BrandValueKey = (typeof BRAND_VALUES)[number]['key']

export const NAV_LINKS = [
  { label: 'Apps', href: '/apps' },
  { label: 'Free Tools', href: '/tools' },
  { label: 'Blog', href: '/blog' },
  { label: 'Compare', href: '/compare' },
] as const

export type ToolInfo = {
  slug: string
  title: string
  body: string
  app: string
  icon: 'chart' | 'calculator' | 'calendar' | 'wave'
  href: string
}

export const TOOLS: ToolInfo[] = [
  {
    slug: 'blood-pressure-chart',
    title: 'Blood pressure chart & category checker',
    body: 'See where a reading falls under ACC/AHA ranges, in plain language.',
    app: 'pulselog',
    icon: 'chart',
    href: '/tools/blood-pressure-chart',
  },
  {
    slug: 'subscription-cost-calculator',
    title: 'Subscription cost calculator',
    body: 'Add up what your recurring subscriptions really cost per year.',
    app: 'subward',
    icon: 'calculator',
    href: '/tools/subscription-cost-calculator',
  },
  {
    slug: 'free-trial-end-date',
    title: 'Free trial end-date calculator',
    body: 'Find the exact day a trial converts, and the 24-hour cancel deadline.',
    app: 'subward',
    icon: 'calendar',
    href: '/tools/free-trial-end-date',
  },
  {
    slug: 'white-noise-mixer',
    title: 'White, pink & brown noise generator',
    body: 'Compare real-time procedural noise colors in your browser with a fade timer.',
    app: 'stillhum',
    icon: 'wave',
    href: '/tools/white-noise-mixer',
  },
]

export type PostInfo = {
  slug: string
  title: string
  excerpt: string
  category: string
  app: string
  date: string
  readTime: string
  href: string
  coverImage?: string
  coverAlt?: string
}

export const POSTS: PostInfo[] = [
  {
    slug: 'accurate-blood-pressure-at-home',
    title: 'How to take an accurate blood pressure reading at home',
    excerpt: 'Posture, timing, and cuff size matter more than most people think. A short, practical checklist.',
    category: 'Health',
    app: 'pulselog',
    date: '2026-12-08',
    readTime: '6 min read',
    href: '/blog/accurate-blood-pressure-at-home',
  },
  {
    slug: 'quiet-cost-of-forgotten-subscriptions',
    title: 'The quiet cost of forgotten subscriptions',
    excerpt: 'Why small recurring charges are easy to miss, and a 15-minute audit to find them.',
    category: 'Money',
    app: 'subward',
    date: '2026-12-09',
    readTime: '5 min read',
    href: '/blog/quiet-cost-of-forgotten-subscriptions',
  },
  {
    slug: 'white-pink-brown-green-noise-for-sleep',
    title: 'White, pink, brown, and green noise: which sound helps you sleep?',
    excerpt: 'How frequency roll-off changes what your ears hear — and when procedural noise beats looped audio.',
    category: 'Sleep',
    app: 'stillhum',
    date: '2026-12-11',
    readTime: '6 min read',
    href: '/blog/white-pink-brown-green-noise-for-sleep',
  },
]

export const appBySlug = (slug: string) => APPS.find((a) => a.slug === slug) ?? APPS[0]
export const legalAppBaseBySlug = (slug: string) => LEGAL_APPS.find((a) => a.slug === slug) ?? LEGAL_APPS[0]
