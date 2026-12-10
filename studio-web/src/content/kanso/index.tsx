import { appBySlug } from '../../components/data'
import type { LandingContent } from '../../templates/AppLandingPage'
import {
  CalendarScreen,
  CancelGuideScreen,
  KansoInsightsScreen,
  RadarScreen,
  ScanReceiptScreen,
  WidgetsScreen,
} from './screens'

const app = appBySlug('kanso')

const FAQ = [
  {
    q: 'Does Kanso connect to my bank account?',
    a: 'No. Kanso never asks for bank logins, card numbers, or Plaid credentials. You add subscriptions in seconds from the built-in catalog or by scanning a receipt screenshot on your iPhone.',
  },
  {
    q: 'How do free-trial alerts work?',
    a: 'Apple and most services require canceling at least 24 hours before a trial ends. Kanso schedules local notifications 3 days, 24 hours, and 2 hours ahead of the deadline so you have plenty of time to decide.',
  },
  {
    q: 'Can Kanso cancel subscriptions automatically for me?',
    a: 'No — and any private app that does not hold your Apple ID or bank password cannot legitimately cancel on your behalf. Instead, Kanso gives you a verified 1-tap cancel guide that opens Apple Subscriptions or the service cancel page directly.',
  },
  {
    q: 'What is included in Free vs Pro?',
    a: 'The free version covers up to 5 active subscriptions or free trials (canceled items do not count against the limit), full 3-stage trial alerts, all cancel guides, and CSV export. Pro ($14.99 once or $7.99/year) unlocks unlimited items, unlimited receipt scans, widgets, full insights, and JSON backup.',
  },
  {
    q: 'What currencies does Kanso support?',
    a: 'Kanso supports 20+ currencies including USD, EUR, GBP, JPY, KRW, and VND, and converts totals into your chosen base currency automatically.',
  },
]

export const kansoContent: LandingContent = {
  app,
  seo: {
    title: 'Subscription & Free Trial Tracker, No Bank Login | Kanso',
    description:
      'Track every subscription and free trial on one calm screen. Alerts before trials charge you, receipt scanning on-device, and 1-tap cancel guides. No bank login, pay once.',
    canonical: 'https://helpfulbench.com/apps/kanso',
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Apps', href: '/apps' },
    { label: 'Kanso', href: '/apps/kanso' },
  ],
  hero: {
    title: 'Subscription & Free Trial Tracker — no bank login',
    subtitle:
      'Every subscription and free trial on one calm screen. Get alerted before trials convert, and cancel in one tap.',
    screen: <RadarScreen />,
    trust: ['No bank login', 'Free up to 5 active', 'Pro is $14.99 once'],
  },
  pain: {
    eyebrow: 'Why Kanso',
    title: 'Free trials are designed to be forgotten',
    intro: 'Catching just one forgotten annual trial pays for Kanso many times over.',
    fixLabel: 'With Kanso',
    items: [
      {
        pain: 'You sign up for a 7-day trial, forget to cancel 24 hours early, and get billed for a full year.',
        fix: 'Multi-stage alerts at 3 days, 24 hours, and 2 hours before the cancel deadline.',
      },
      {
        pain: 'Most subscription trackers want your bank username and password or charge a monthly fee themselves.',
        fix: 'Zero bank connections and zero accounts. Everything stays offline on your iPhone.',
      },
      {
        pain: 'When you decide to cancel, finding the exact cancellation page takes ten minutes of digging.',
        fix: 'Verified 1-tap cancel guides take you straight to Apple Subscriptions or the provider cancel page.',
      },
    ],
  },
  features: {
    eyebrow: 'Features',
    title: 'Built to stop accidental renewals before they happen',
    intro: 'Fast entry, honest cancel guides, and a clear view of what leaves your wallet every month.',
    items: [
      {
        eyebrow: 'Fast entry',
        title: '55+ service templates & on-device scan',
        body: 'Pick from popular global and regional services — or snap a receipt or App Store screenshot. Kanso extracts the price, cycle, and renewal date locally on your iPhone.',
        points: ['Pre-filled cancel links and icons', 'Apple Vision OCR runs 100% offline', 'Works with USD, EUR, VND, JPY, KRW & more'],
        screen: <ScanReceiptScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Follow through',
        title: 'Honest 1-tap cancel guides',
        body: 'When a trial alert fires, tap once to open Apple Subscriptions or the exact provider cancellation screen, follow the checklist, and log your savings.',
        points: ['No fake auto-cancel promises', 'Direct deep link to Apple ID Subscriptions', 'Records annualized money saved'],
        screen: <CancelGuideScreen />,
      },
      {
        eyebrow: 'Forecast',
        title: 'Visual billing calendar',
        body: 'See every upcoming renewal and trial end-date on a clean month grid, along with your total remaining spend for the rest of the month.',
        points: ['Separates trials from regular renewals', 'Color dots per service', 'Monthly and yearly totals at a glance'],
        screen: <CalendarScreen />,
      },
      {
        eyebrow: 'Insights',
        tag: 'Pro',
        title: 'Spend by category & money saved',
        body: 'See how much goes to streaming, AI tools, music, and cloud storage — and watch your cumulative savings grow every time you cancel an unused trial.',
        points: ['Tracks cumulative canceled savings', 'Highlights monthly vs annual switch savings', 'CSV & JSON export anytime'],
        screen: <KansoInsightsScreen />,
      },
      {
        eyebrow: 'Always visible',
        tag: 'Pro',
        title: 'Home & Lock Screen widgets',
        body: 'Keep your next renewing subscription or expiring free trial right on your Home Screen or Lock Screen without opening the app.',
        points: ['Small & Medium Home widgets', 'Lock Screen countdown gauge', '20+ currencies supported'],
        screen: <WidgetsScreen />,
        darkScreen: true,
      },
    ],
  },
  screenshots: {
    eyebrow: 'Screenshots',
    title: 'A closer look at Kanso',
    intro: 'Calm numbers, clear trial warnings, and nothing cluttered.',
    items: [
      { title: 'Radar', caption: 'Monthly spend, urgent trials, and upcoming charges.', screen: <RadarScreen /> },
      { title: 'Receipt scan', caption: 'Extract prices and dates straight from screenshots.', screen: <ScanReceiptScreen />, dark: true },
      { title: 'Cancel guide', caption: 'Step-by-step instructions with a direct link.', screen: <CancelGuideScreen /> },
      { title: 'Calendar', caption: 'Spot heavy billing weeks before they hit.', screen: <CalendarScreen /> },
      { title: 'Insights', caption: 'Category breakdown and canceled trial savings.', screen: <KansoInsightsScreen /> },
      { title: 'Widgets', caption: 'Countdowns on your Home and Lock Screen.', screen: <WidgetsScreen />, dark: true },
    ],
  },
  pricing: {
    eyebrow: 'Pricing',
    title: 'A subscription tracker that is not another subscription',
    intro: 'Start free with up to 5 active items. Upgrade once when you want unlimited tracking.',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Enough to catch your active free trials and core bills.',
        features: [
          'Up to 5 active subscriptions or trials',
          'Canceled items do not count against your 5 slots',
          'Full 3-stage trial alerts (3d, 24h, 2h)',
          'All verified 1-tap cancel guides',
          '20+ currencies & CSV export',
        ],
        ctaNote: 'No ads, no bank login, no account needed.',
      },
      {
        name: 'Pro',
        price: '$14.99',
        cadence: 'one time, lifetime',
        description: 'For tracking every service, receipt, and currency without limits.',
        featuresLabel: 'Everything in Free, plus:',
        features: [
          'Unlimited subscriptions & free trials',
          'Unlimited on-device receipt & screenshot scans',
          'Home & Lock Screen countdown widgets',
          'Full category & savings insights',
          'JSON backup & restore',
        ],
        highlight: true,
        tag: 'Lifetime',
        ctaNote: 'Or $7.99/year if you prefer. Family Sharing included on Lifetime.',
      },
    ],
    note: 'Example: canceling four unused $5/month trials saves $240/year — far more than the one-time $14.99 Pro unlock.',
  },
  compare: {
    eyebrow: 'Compare',
    title: 'Kanso vs bank-linked subscription trackers',
    intro: 'How Kanso compares to Rocket Money and manual trackers like Bobby.',
    caption: 'Kanso compared with bank-linked and manual subscription apps',
    link: { label: 'Read the full comparison', href: '/compare/bobby-rocket-money-alternative' },
    columns: [
      { name: 'Kanso', highlight: true },
      { name: 'Bank-linked apps', note: 'e.g. Rocket Money' },
    ],
    rows: [
      { label: 'Bank login required', cells: [{ mark: 'yes', text: 'Never asked' }, { mark: 'no', text: 'Core to how it works' }] },
      { label: 'Free-trial alerts', cells: [{ mark: 'yes', text: '3d, 24h & 2h before deadline' }, { mark: 'partial', text: 'Mostly post-charge alerts' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Required' }] },
      { label: 'Price', cells: ['Free, or $14.99 once', 'Monthly subscription'] },
    ],
  },
  faq: {
    title: 'Kanso questions, answered',
    intro: 'Honest answers about privacy, trial alerts, and cancellation.',
    items: FAQ,
  },
  cta: {
    title: 'Never pay for a forgotten trial again',
    body: 'Free for up to 5 active items with full trial alerts. Upgrade once for $14.99 — no bank login required.',
    secondary: { label: 'See pricing', href: '#pricing' },
  },
  schema: {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'Kanso',
    operatingSystem: 'iOS',
    applicationCategory: 'FinanceApplication',
    description: 'Private subscription and free trial tracker for iPhone with no bank login and pay-once Pro.',
    offers: [
      { '@type': 'Offer', name: 'Free', price: '0', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'Pro lifetime', price: '14.99', priceCurrency: 'USD' },
    ],
    aggregateRating: { '@type': 'AggregateRating', ratingValue: app.rating, ratingCount: 1400 },
  },
}
