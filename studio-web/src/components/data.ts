export type AppGlyph = 'pulse' | 'subward' | 'wave'

export type AppInfo = {
  slug: string
  name: string
  category: string
  tagline: string
  description: string
  price: string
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
    category: 'Health',
    short: 'Blood pressure diary',
    tagline: 'Log blood pressure in seconds and see trends your doctor can read.',
    description:
      'Record readings, scan your cuff monitor on-device, sync with Apple Health, and export a clean Doctor PDF. Stored locally on your iPhone in 23 languages.',
    rating: 4.8,
    ratingCount: '2.1K',
    price: '$12.99',
    freeTier: true,
    accent: '#1D4ED8',
    accentSoft: '#E8EEFC',
    glyph: 'pulse',
    href: '/apps/pulselog',
    appStoreUrl: '#',
  },
  {
    slug: 'subward',
    name: 'SubWard',
    category: 'Finance',
    short: 'Subscription & free trial tracker',
    tagline: 'Catch every renewal and free trial before it charges you.',
    description:
      'Track subscriptions and free trials privately with 3-stage deadline alerts, on-device Smart Scan, and honest 1-tap cancel guides. No bank logins.',
    rating: 4.9,
    ratingCount: '1.4K',
    price: '$14.99',
    freeTier: true,
    accent: '#1D4ED8',
    accentSoft: '#E8EEFC',
    glyph: 'subward',
    href: '/apps/subward',
    appStoreUrl: '#',
    highlight: { label: 'Tracks savings', color: '#15803D', soft: '#E6F4EA' },
  },
  {
    slug: 'stillhum',
    name: 'StillHum',
    category: 'Health',
    short: 'White noise & sleep soundscape mixer',
    tagline: 'Blend 25 offline sleep sounds and real-time noise colors with zero ads.',
    description:
      'Combine 6 pure procedural DSP noise generators and 19 bundled stereo field recordings with smooth fade sleep timers, 3-band EQ, and zero subscriptions required.',
    rating: 4.8,
    ratingCount: '920',
    price: '$14.99',
    freeTier: true,
    accent: '#334155',
    accentSoft: '#E2E8F0',
    glyph: 'wave',
    href: '/apps/stillhum',
    appStoreUrl: '#',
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
