export type AppGlyph = 'pulse' | 'hanger' | 'kanso'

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
  /** Placeholder App Store rating; replace with live values. */
  rating: number
  ratingCount: string
  href: string
  appStoreUrl: string
  /** Optional secondary highlight, e.g. Kanso's green savings accent. */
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
      'Record readings, add notes, and export a clean PDF for appointments. Everything is stored on your iPhone, never on a server.',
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
    slug: 'closetcraft',
    name: 'ClosetCraft',
    category: 'Lifestyle',
    short: 'Digital closet & outfit planner',
    tagline: "Turn the clothes you own into outfits you'll actually wear.",
    rating: 4.7,
    ratingCount: '860',
    description:
      'Catalog your wardrobe, build looks, and rediscover pieces you forgot about. Your closet stays private.',
    price: '$19.99',
    freeTier: true,
    accent: '#9A4D32',
    accentSoft: '#F6EBE5',
    glyph: 'hanger',
    href: '/apps/closetcraft',
    appStoreUrl: '#',
  },
  {
    slug: 'kanso',
    name: 'Kanso',
    category: 'Finance',
    short: 'Subscription & free trial tracker',
    tagline: 'Catch every renewal and free trial before it charges you.',
    description:
      'Add subscriptions by hand, get a reminder before each renewal, and see how much you save by cancelling. No bank logins.',
    rating: 4.9,
    ratingCount: '1.4K',
    price: '$14.99',
    freeTier: true,
    accent: '#1D4ED8',
    accentSoft: '#E8EEFC',
    glyph: 'kanso',
    href: '/apps/kanso',
    appStoreUrl: '#',
    highlight: { label: 'Tracks savings', color: '#15803D', soft: '#E6F4EA' },
  },
]

export const BRAND_VALUES = [
  { key: 'ads', title: 'No ads, ever', body: 'Nothing competes for your attention. The app is the whole product.' },
  { key: 'account', title: 'No account', body: 'Open the app and start. No email, no password, no sign-up wall.' },
  { key: 'device', title: 'Data stays on device', body: 'Your entries live on your iPhone. We never see, sell, or sync them.' },
  { key: 'price', title: 'Pay once', body: 'One honest price. No subscriptions, no trials that quietly renew.' },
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
  icon: 'chart' | 'calculator' | 'calendar' | 'shirt'
  href: string
}

export const TOOLS: ToolInfo[] = [
  {
    slug: 'blood-pressure-chart',
    title: 'Blood pressure chart & category checker',
    body: 'See where a reading falls, with plain-language ranges.',
    app: 'pulselog',
    icon: 'chart',
    href: '/tools/blood-pressure-chart',
  },
  {
    slug: 'subscription-cost-calculator',
    title: 'Subscription cost calculator',
    body: 'Add up what your subscriptions really cost per year.',
    app: 'kanso',
    icon: 'calculator',
    href: '/tools/subscription-cost-calculator',
  },
  {
    slug: 'free-trial-end-date',
    title: 'Free trial end-date calculator',
    body: 'Find the exact day a trial converts, and when to cancel.',
    app: 'kanso',
    icon: 'calendar',
    href: '/tools/free-trial-end-date',
  },
  {
    slug: 'cost-per-wear-calculator',
    title: 'Cost-per-wear calculator',
    body: 'Work out which clothes earn their place in your closet.',
    app: 'closetcraft',
    icon: 'shirt',
    href: '/tools/cost-per-wear-calculator',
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
    date: '2025-05-12',
    readTime: '6 min read',
    href: '/blog/accurate-blood-pressure-at-home',
  },
  {
    slug: 'quiet-cost-of-forgotten-subscriptions',
    title: 'The quiet cost of forgotten subscriptions',
    excerpt: 'Why small recurring charges are easy to miss, and a 15-minute audit to find them.',
    category: 'Money',
    app: 'kanso',
    date: '2025-04-28',
    readTime: '5 min read',
    href: '/blog/quiet-cost-of-forgotten-subscriptions',
  },
  {
    slug: 'capsule-wardrobe-from-what-you-own',
    title: 'Build a capsule wardrobe from what you already own',
    excerpt: 'Skip the shopping list. Start with the pieces you reach for every week and work outward.',
    category: 'Style',
    app: 'closetcraft',
    date: '2025-04-10',
    readTime: '7 min read',
    href: '/blog/capsule-wardrobe-from-what-you-own',
  },
]

export const appBySlug = (slug: string) => APPS.find((a) => a.slug === slug)!
