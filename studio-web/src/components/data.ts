export type AppGlyph =
  | 'pulse'
  | 'hanger'
  | 'kanso'
  | 'spark'
  | 'scan'
  | 'remote'
  | 'radar'
  | 'decibel'
  | 'clip'
  | 'wave'
  | 'clock'
  | 'crib'
  | 'shield'
  | 'lens'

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

export const LEGAL_APPS: AppInfo[] = [
  ...APPS,
  {
    slug: 'cleanroll',
    name: 'CleanRoll',
    category: 'Photo & Video',
    short: 'Private photo & video cleaner',
    tagline: 'Find duplicates, blurry shots, and large videos on-device without uploading a single photo.',
    description:
      'Scan your Photo Library locally with Apple Vision, rescue staged items from the Review Bin free anytime, and free up space with zero ads.',
    rating: 4.8,
    ratingCount: '0',
    price: '$12.99',
    freeTier: true,
    accent: '#0284C7',
    accentSoft: '#E0F2FE',
    glyph: 'spark',
    href: '/apps/cleanroll/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'vaultscan',
    name: 'VaultScan',
    category: 'Productivity',
    short: 'Offline PDF scanner & OCR',
    tagline: 'Scan paper documents, run on-device OCR, and export watermark-free PDFs offline.',
    description:
      'Capture multi-page documents with VisionKit, lock your local library with Face ID, and export clean PDFs without cloud accounts.',
    rating: 4.8,
    ratingCount: '0',
    price: '$14.99',
    freeTier: true,
    accent: '#0F766E',
    accentSoft: '#CCFBF1',
    glyph: 'scan',
    href: '/apps/vaultscan/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'beamremote',
    name: 'BeamRemote',
    category: 'Utilities',
    short: 'Universal Wi-Fi TV remote',
    tagline: 'Control Smart TVs over your home Wi-Fi with zero ads, no login, and full core controls free.',
    description:
      'Discover Samsung, LG, Roku, and Android TVs on your local network via Bonjour and send commands directly across your home Wi-Fi.',
    rating: 4.8,
    ratingCount: '0',
    price: '$9.99',
    freeTier: true,
    accent: '#4F46E5',
    accentSoft: '#E0E7FF',
    glyph: 'remote',
    href: '/apps/beamremote/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'signalping',
    name: 'SignalPing',
    category: 'Utilities',
    short: 'Offline Bluetooth device finder',
    tagline: 'Locate nearby earbuds, styluses, and BLE accessories offline using live signal strength.',
    description:
      'Scan Bluetooth Low Energy devices locally on your iPhone with live distance cues and optional on-device last-seen map pins.',
    rating: 4.8,
    ratingCount: '0',
    price: '$7.99',
    freeTier: true,
    accent: '#2563EB',
    accentSoft: '#DBEAFE',
    glyph: 'radar',
    href: '/apps/signalping/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'decibellab',
    name: 'DecibelLab',
    category: 'Utilities',
    short: 'Real-time decibel & spectrum meter',
    tagline: 'Measure live sound levels and FFT frequency spectra in memory without recording audio.',
    description:
      'Monitor dBA, dBC, and dBZ sound pressure levels on-device using Accelerate vDSP filters for personal and informational reference.',
    rating: 4.8,
    ratingCount: '0',
    price: '$8.99',
    freeTier: true,
    accent: '#D97706',
    accentSoft: '#FEF3C7',
    glyph: 'decibel',
    href: '/apps/decibellab/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'clipslim',
    name: 'ClipSlim',
    category: 'Photo & Video',
    short: 'On-device video compressor',
    tagline: 'Shrink large iPhone videos offline with Apple AVFoundation and zero cloud uploads.',
    description:
      'Compress single clips or batches locally on your iPhone, preview estimated output sizes, and save compressed copies to Photos.',
    rating: 4.8,
    ratingCount: '0',
    price: '$8.99',
    freeTier: true,
    accent: '#7C3AED',
    accentSoft: '#EDE9FE',
    glyph: 'clip',
    href: '/apps/clipslim/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'hushdrift',
    name: 'HushDrift',
    category: 'Health',
    short: 'Procedural white noise & sleep sounds',
    tagline: 'Synthesize seamless sleep soundscapes locally in real time with zero permissions required.',
    description:
      'Mix procedural white, pink, brown, and green noise, rain, ocean, and fan generators in RAM with smooth fade sleep timers.',
    rating: 4.8,
    ratingCount: '0',
    price: '$9.99',
    freeTier: true,
    accent: '#334155',
    accentSoft: '#E2E8F0',
    glyph: 'wave',
    href: '/apps/hushdrift/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'shiftledger',
    name: 'ShiftLedger',
    category: 'Productivity',
    short: 'Private work hours & shift tracker',
    tagline: 'Track shifts, breaks, overtime, and optional local work-site geofences on your iPhone.',
    description:
      'Log work hours and estimated earnings privately in SwiftData with optional on-device geofence reminders and CSV or PDF timesheets.',
    rating: 4.8,
    ratingCount: '0',
    price: '$12.99',
    freeTier: true,
    accent: '#059669',
    accentSoft: '#D1FAE5',
    glyph: 'clock',
    href: '/apps/shiftledger/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'cribnote',
    name: 'CribNote',
    category: 'Lifestyle',
    short: 'Private baby feed, sleep & growth log',
    tagline: 'Track feeds, sleep, diapers, and WHO growth percentiles privately without accounts or ads.',
    description:
      'Keep every feeding, nap, diaper, and growth log locally on your iPhone with pediatrician PDF reports and optional file-based partner sync.',
    rating: 4.8,
    ratingCount: '0',
    price: '$12.99',
    freeTier: true,
    accent: '#E11D48',
    accentSoft: '#FFE4E6',
    glyph: 'crib',
    href: '/apps/cribnote/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'aegisvault',
    name: 'AegisVault',
    category: 'Utilities',
    short: 'AES-256 encrypted photo & video vault',
    tagline: 'Lock private photos and videos with Apple CryptoKit AES-GCM encryption and Face ID.',
    description:
      'Protect sensitive media locally with Face ID, an App-Switcher Privacy Curtain, an optional Decoy PIN space, and encrypted backups.',
    rating: 4.8,
    ratingCount: '0',
    price: '$11.99',
    freeTier: true,
    accent: '#1E293B',
    accentSoft: '#E2E8F0',
    glyph: 'shield',
    href: '/apps/aegisvault/privacy',
    appStoreUrl: '#',
  },
  {
    slug: 'cuelens',
    name: 'CueLens',
    category: 'Photo & Video',
    short: 'On-device teleprompter & voice sync',
    tagline: 'Record 1080p or 4K video behind a floating script with on-device speech scrolling.',
    description:
      'Import scripts locally, adjust scrolling at 1 WPM precision, and scroll hands-free using Apple on-device Speech Recognition.',
    rating: 4.8,
    ratingCount: '0',
    price: '$14.99',
    freeTier: true,
    accent: '#DC2626',
    accentSoft: '#FEE2E2',
    glyph: 'lens',
    href: '/apps/cuelens/privacy',
    appStoreUrl: '#',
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
export const legalAppBaseBySlug = (slug: string) => LEGAL_APPS.find((a) => a.slug === slug)!
