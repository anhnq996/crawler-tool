import { appBySlug } from '../../components/data'
import type { LandingContent } from '../../templates/AppLandingPage'
import {
  CalendarScreen,
  CancelGuideScreen,
  SubWardInsightsScreen,
  RadarScreen,
  ScanReceiptScreen,
  WidgetsScreen,
} from './screens'

const app = appBySlug('subward')

const FAQ = [
  {
    q: 'Does SubWard connect to my bank account?',
    a: 'No. SubWard never asks for bank logins, card numbers, or Plaid credentials. You add subscriptions in seconds from the 60+ built-in catalog or by scanning a receipt or iOS Subscriptions screenshot on your iPhone.',
  },
  {
    q: 'How do Free-Trial Radar alerts work?',
    a: 'Apple and most services require canceling at least 24 hours before a trial ends. SubWard calculates the real cancel deadline and schedules local alerts 3 days, 24 hours, and 2 hours ahead.',
  },
  {
    q: 'Can SubWard cancel subscriptions automatically for me?',
    a: 'No — any private app without your Apple ID or bank password cannot cancel on your behalf. Instead, SubWard routes by how you are billed and opens the verified Apple Subscriptions or provider cancel page in one tap.',
  },
  {
    q: 'What is included in Free vs SubWard Pro?',
    a: 'Free covers up to 5 active subscriptions or trials (canceled items never count), full 3-stage Free-Trial Radar alerts, 60+ service catalog, Honest Cancel Guides, 30+ currencies, Calendar, PDF/Excel/CSV export, and 1 complimentary Smart Scan. Pro ($14.99 one-time Lifetime with Family Sharing, or $10.00/year) unlocks unlimited items, unlimited Smart Scan & bulk import, Widgets, Spending Insights & 12-month forecast charts, custom reminders, and JSON backup.',
  },
  {
    q: 'What currencies and languages does SubWard support?',
    a: 'SubWard supports 30+ currencies (USD, EUR, GBP, JPY, KRW, VND, and more) with offline exchange rates and 23 languages.',
  },
]

export const subwardContent: LandingContent = {
  app,
  seo: {
    title: 'SubWard: Private Subscription & Trial Tracker',
    description:
      'Track subscriptions and free trials on one calm iPhone screen. Deadline-aware trial alerts, on-device Smart Scan, and 1-tap cancel guides. No bank login.',
    canonical: 'https://helpfulbench.com/apps/subward',
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Apps', href: '/apps' },
    { label: 'SubWard', href: '/apps/subward' },
  ],
  hero: {
    title: 'SubWard: Subscription & Free Trial Tracker',
    subtitle:
      'Every subscription and free trial on one calm screen. Get deadline-aware alerts before trials convert, scan receipts on-device, and cancel in one tap.',
    screen: <RadarScreen />,
    trust: ['No bank login', 'Up to 5 active at $0', 'Lifetime Pro $14.99'],
  },
  pain: {
    eyebrow: 'Why SubWard',
    title: 'Free trials are designed to be forgotten',
    intro: 'Catching just one forgotten annual trial pays for SubWard many times over.',
    fixLabel: 'With SubWard',
    items: [
      {
        pain: 'You start a 7-day trial, forget to cancel 24 hours early, and get billed for a full year.',
        fix: 'Free-Trial Radar alerts you 3 days, 24 hours, and 2 hours before the real cancel deadline.',
      },
      {
        pain: 'Most subscription trackers ask for your bank username and password or charge a monthly fee.',
        fix: 'Zero bank connections and zero accounts. Everything stays privately on your iPhone.',
      },
      {
        pain: 'When you decide to cancel, finding the right cancellation page takes ten minutes of digging.',
        fix: 'Honest 1-tap cancel guides open Apple Subscriptions or the exact provider cancel page.',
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
        title: '60+ service catalog & on-device Smart Scan',
        body: 'Pick from 60+ global and regional services — or screenshot your iOS Subscriptions list or any receipt. SubWard extracts services, prices, cycles, and renewal dates locally via Apple Vision.',
        points: ['Pre-filled cancel links and icons', 'Apple Vision OCR runs 100% offline (1 complimentary scan included)', 'Supports 30+ currencies including USD, EUR, GBP, JPY, KRW & VND'],
        screen: <ScanReceiptScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Follow through',
        title: 'Honest 1-tap cancel guides',
        body: 'When a trial alert fires, SubWard routes by billing channel (App Store, direct web, carrier) and opens the verified management page with step-by-step instructions.',
        points: ['No fake auto-cancel promises', 'Direct deep link to Apple ID Subscriptions', 'Records cumulative "Saved So Far" totals'],
        screen: <CancelGuideScreen />,
      },
      {
        eyebrow: 'Forecast',
        title: 'Visual billing calendar & open exports',
        body: 'See every upcoming renewal and trial end-date on a clean month grid, and export your data anytime to PDF, Excel, or CSV.',
        points: ['Separates trials from regular renewals', 'Expired trials convert automatically', 'PDF, Excel & CSV export included at $0'],
        screen: <CalendarScreen />,
      },
      {
        eyebrow: 'Insights',
        tag: 'Pro',
        title: 'Spending insights & 12-month forecast',
        body: 'See how much goes to streaming, AI tools, music, and cloud storage — and watch your cumulative savings grow every time you cancel an unused trial.',
        points: ['Tracks cumulative canceled savings', '12-month cash-flow forecast charts', 'Full JSON backup & restore'],
        screen: <SubWardInsightsScreen />,
      },
      {
        eyebrow: 'Always visible',
        tag: 'Pro',
        title: 'Home & Lock Screen widgets',
        body: 'Keep your next renewing subscription or expiring trial right on your Home Screen or Lock Screen without opening the app.',
        points: ['Small & Medium Home widgets', 'Lock Screen countdown gauge', '30+ currencies & 23 languages'],
        screen: <WidgetsScreen />,
        darkScreen: true,
      },
    ],
  },
  screenshots: {
    eyebrow: 'Screenshots',
    title: 'A closer look at SubWard',
    intro: 'Calm numbers, clear trial warnings, and nothing cluttered.',
    items: [
      { title: 'Radar', caption: 'Monthly spend, urgent trials, and upcoming charges.', screen: <RadarScreen /> },
      { title: 'Smart Scan', caption: 'Extract prices and dates straight from screenshots.', screen: <ScanReceiptScreen />, dark: true },
      { title: 'Cancel guide', caption: 'Step-by-step instructions with a verified link.', screen: <CancelGuideScreen /> },
      { title: 'Calendar', caption: 'Spot heavy billing weeks before they hit.', screen: <CalendarScreen /> },
      { title: 'Insights', caption: 'Category breakdown, 12-month forecast, and savings.', screen: <SubWardInsightsScreen /> },
      { title: 'Widgets', caption: 'Countdowns on your Home and Lock Screen.', screen: <WidgetsScreen />, dark: true },
    ],
  },
  pricing: {
    eyebrow: 'Pricing',
    title: 'A subscription tracker that is not another subscription',
    intro: 'Start at $0 with up to 5 active items. Upgrade with Annual Pro ($10.00/yr) or own Lifetime Pro forever ($14.99).',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Enough to catch your active free trials and core bills.',
        features: [
          'Up to 5 active subscriptions or trials (unlimited canceled history)',
          'Full 3-stage Free-Trial Radar alerts (3d, 24h, 2h)',
          '60+ service catalog & Honest 1-Tap Cancel Guides',
          '30+ currencies, Billing Calendar & PDF/Excel/CSV export',
          '1 complimentary Smart Scan OCR · zero bank logins',
        ],
        ctaNote: 'No ads, no bank login, no account needed.',
      },
      {
        name: 'Annual Pro',
        price: '$10.00',
        cadence: 'per year',
        description: 'Every Pro feature billed annually — cancel anytime.',
        featuresLabel: 'Everything in Free, plus:',
        features: [
          'Unlimited active subscriptions & free trials',
          'Unlimited Smart Scan OCR & bulk screenshot import',
          'Live Home & Lock Screen countdown widgets',
          'Spending Insights & 12-month forecast charts',
          'Custom multi-stage reminders & JSON backup',
        ],
        ctaNote: 'Auto-renews annually · cancel anytime in Apple Account Settings.',
      },
      {
        name: 'Lifetime Pro',
        price: '$14.99',
        cadence: 'one time, lifetime',
        description: 'For tracking every service, receipt, and currency without limits.',
        featuresLabel: 'Everything in Annual Pro, forever:',
        features: [
          'Pay once — no recurring billing ever',
          'Apple Family Sharing included',
          'Unlimited items, Smart Scan OCR & bulk import',
          'Live Home & Lock Screen Widgets + 12-Month Forecast',
          'Custom reminders (up to 5/sub) & JSON Backup/Restore',
        ],
        highlight: true,
        tag: 'Best Value',
        ctaNote: 'One-time purchase · Family Sharing included.',
      },
    ],
    comparison: {
      title: 'Free vs. SubWard Pro',
      freeLabel: 'Free',
      proLabel: 'Pro',
      rows: [
        { feature: 'Active subscriptions & trials', free: '5', pro: 'Unlimited' },
        { feature: 'Deadline-aware Trial Radar', free: '✓', pro: '✓' },
        { feature: 'Smart Scan Vision OCR', free: '1 scan', pro: 'Unlimited' },
        { feature: 'Home & Lock Screen Widgets', free: 'Preview', pro: 'Live' },
        { feature: 'Category Charts & 12-Mo Forecast', free: '—', pro: '✓' },
        { feature: 'Custom multi-stage reminders', free: '1/sub', pro: 'Up to 5' },
        { feature: 'PDF, Excel & CSV Export', free: '✓', pro: '✓' },
        { feature: 'JSON Backup & Restore', free: '—', pro: '✓' },
      ],
    },
    note: 'Example: canceling four unused $5/month trials saves $240/year — far more than the one-time $14.99 Pro unlock.',
  },
  compare: {
    eyebrow: 'Compare',
    title: 'SubWard vs bank-linked subscription trackers',
    intro: 'How SubWard compares to Rocket Money and manual trackers like Bobby.',
    caption: 'SubWard compared with bank-linked and manual subscription apps',
    link: { label: 'Read the full comparison', href: '/compare/bobby-rocket-money-alternative' },
    columns: [
      { name: 'SubWard', highlight: true },
      { name: 'Bank-linked apps', note: 'e.g. Rocket Money' },
    ],
    rows: [
      { label: 'Bank login required', cells: [{ mark: 'yes', text: 'Never asked' }, { mark: 'no', text: 'Core to how it works' }] },
      { label: 'Trial alerts', cells: [{ mark: 'yes', text: '3d, 24h & 2h before deadline' }, { mark: 'partial', text: 'Mostly post-charge alerts' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Required' }] },
      { label: 'Price', cells: ['$0 free, $10.00/yr or $14.99 once', 'Monthly subscription'] },
    ],
  },
  faq: {
    title: 'SubWard questions, answered',
    intro: 'Honest answers about privacy, trial alerts, and cancellation.',
    items: FAQ,
  },
  cta: {
    title: 'Never pay for a forgotten trial again',
    body: 'Track up to 5 active items at $0 with full trial alerts. Upgrade once for $14.99 — no bank login required.',
    secondary: { label: 'See pricing', href: '#pricing' },
  },
  schema: {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'SubWard',
    operatingSystem: 'iOS 17+',
    applicationCategory: 'FinanceApplication',
    description: 'Private subscription and free trial tracker for iPhone with no bank login, on-device Smart Scan, and pay-once Lifetime Pro.',
    offers: [
      { '@type': 'Offer', name: 'Free', price: '0', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'SubWard Pro Annual', price: '10.00', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'SubWard Pro Lifetime', price: '14.99', priceCurrency: 'USD' },
    ],
    aggregateRating: { '@type': 'AggregateRating', ratingValue: app.rating, ratingCount: 1400 },
  },
}
