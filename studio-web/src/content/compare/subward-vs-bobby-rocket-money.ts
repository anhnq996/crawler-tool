import { appBySlug } from '../../components/data'
import { comparisonTitle, type ComparisonContent } from '../../templates/ComparisonPage'

const app = appBySlug('subward')
const SLUG = 'bobby-rocket-money-alternative'

export const subwardVsBobbyRocketMoney: ComparisonContent = {
  app,
  competitors: [
    { name: 'Bobby', monogram: 'B', maker: 'Manual subscription tracker' },
    { name: 'Rocket Money', monogram: 'RM', maker: 'Bank-linked money app' },
  ],
  seo: {
    title: 'SubWard vs Bobby & Rocket Money (2026)',
    description:
      'Honest comparison of SubWard, Bobby, and Rocket Money for tracking subscriptions and trials: bank login, deadline alerts, offline use, and pricing.',
    canonical: `https://helpfulbench.com/compare/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Compare', href: '/compare' },
    { label: 'Bobby & Rocket Money alternative', href: `/compare/${SLUG}` },
  ],
  hero: {
    eyebrow: 'Comparison',
    title: comparisonTitle(['Bobby', 'Rocket Money'], 2026),
    intro:
      'SubWard, Bobby, and Rocket Money all track recurring bills, but with very different trade-offs on bank logins, free-trial deadlines, and pricing.',
    byline: 'By the HelpfulBench team. We make SubWard.',
    updated: { iso: '2026-12-11', label: 'December 11, 2026' },
  },
  verdict: {
    summary:
      'Choose SubWard if you want a private subscription and free-trial tracker with no bank login, deadline-aware 3-stage alerts, on-device Smart Scan, and a single $14.99 Lifetime price. Choose Rocket Money if you want automatic bank detection and bill negotiation. Bobby remains a simple manual list if it already fits your routine.',
    picks: [
      { label: 'Choose SubWard if', body: 'you want deadline-aware trial alerts, Smart Scan, and privacy with pay-once Pro.', primary: true },
      { label: 'Choose Bobby if', body: 'you want a minimal manual list and are happy with how it works today.' },
      { label: 'Choose Rocket Money if', body: 'you are comfortable linking bank accounts for automatic detection and bill negotiation.' },
    ],
  },
  table: {
    title: 'SubWard vs Bobby vs Rocket Money at a glance',
    caption: 'Feature, privacy, and price comparison of SubWard, Bobby, and Rocket Money',
    columns: [
      { name: 'SubWard', note: 'HelpfulBench', highlight: true },
      { name: 'Bobby', note: 'Manual tracker' },
      { name: 'Rocket Money', note: 'Bank-linked' },
    ],
    rows: [
      { label: 'How subscriptions are added', cells: ['60+ catalog, manual, or Smart Scan', 'You enter them', 'Detected from linked banks'] },
      { label: 'Free-trial deadline alerts', cells: [{ mark: 'yes', text: '3d, 24h & 2h before deadline' }, { mark: 'partial', text: 'Renewal reminders' }, { mark: 'partial', text: 'Alerts on charges' }] },
      { label: 'Bank login required', cells: [{ mark: 'yes', text: 'No' }, { mark: 'yes', text: 'No' }, { mark: 'partial', text: 'Yes, core to how it works' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No' }, { mark: 'yes', text: 'No' }, { mark: 'partial', text: 'Yes' }] },
      { label: 'Ads', cells: [{ mark: 'yes', text: 'None' }, { mark: 'yes', text: 'None' }, { mark: 'partial', text: 'Premium upsells' }] },
      { label: 'Works offline', cells: [{ mark: 'yes', text: 'Yes (30+ currencies)' }, { mark: 'yes', text: 'Yes' }, { mark: 'no', text: 'Needs a connection' }] },
      { label: 'Cancellation support', cells: [{ mark: 'partial', text: 'Honest 1-tap cancel guides' }, { mark: 'no', text: 'No' }, { mark: 'yes', text: 'Concierge & bill negotiation' }] },
      { label: 'Platforms', cells: ['iPhone (23 languages)', 'iPhone', 'iOS, Android, web'] },
      { label: 'Price', cells: ['$0 (5 active), $14.99 once ($10/yr)', 'Free tier, one-time upgrade', 'Free tier, Premium monthly'] },
    ],
    footnote:
      'Prices in USD as reviewed in December 2026 and may vary by region. Check each app’s App Store listing for current details.',
  },
  whoShouldSwitch: {
    title: 'Who should switch to SubWard',
    intro: 'Switching only makes sense if SubWard solves something that frustrates you in your current app.',
    switchTitle: 'SubWard is a good fit if you…',
    switchItems: [
      'would rather not share bank logins with a third party',
      'want 3-stage alerts timed to Apple’s 24-hour free-trial cancel deadline',
      'want on-device Smart Scan to import receipts & iOS subscription screenshots fast',
      'prefer one $14.99 Lifetime payment over another monthly subscription',
    ],
    stayTitle: 'You may be better off staying if you…',
    stayItems: [
      { text: 'want recurring charges detected automatically from bank feeds', who: 'Rocket Money' },
      { text: 'want an app to negotiate bills on your behalf', who: 'Rocket Money' },
      { text: 'use Android or need a desktop web dashboard', who: 'Rocket Money' },
      { text: 'are happy with a minimal manual list you already maintain', who: 'Bobby' },
    ],
  },
  prosCons: {
    title: 'Pros and cons of each app',
    entries: [
      {
        app,
        bestFor: 'Private trial & renewal tracking without bank logins',
        pros: ['Up to 5 active items at $0, $14.99 Lifetime Pro ($10/yr optional)', '3-stage alerts timed to Apple 24h cancel rules', 'On-device Smart Scan + bulk screenshot import', 'Honest 1-tap cancel guides, 30+ currencies, PDF/Excel/CSV export'],
        cons: ['No automatic bank-feed detection', 'iPhone only', 'No concierge bill negotiation'],
      },
      {
        competitor: { name: 'Bobby', monogram: 'B', maker: 'Manual subscription tracker' },
        bestFor: 'A minimal visual subscription list',
        pros: ['Clean, simple manual tracker', 'No bank login needed', 'Free starter tier', 'One-time upgrade'],
        cons: ['Manual entry only', 'Limited trial deadline tooling', 'iPhone only'],
      },
      {
        competitor: { name: 'Rocket Money', monogram: 'RM', maker: 'Bank-linked money app' },
        bestFor: 'Hands-off bank tracking and cancellation help',
        pros: ['Finds recurring charges automatically', 'Offers concierge cancellation & bill negotiation', 'Available on iOS, Android, and web'],
        cons: ['Requires an account and bank linking', 'Many features require monthly Premium', 'Bill negotiation takes a share of savings'],
      },
    ],
  },
  migration: {
    title: 'How to switch to SubWard',
    intro: 'With on-device Smart Scan, moving your iOS subscriptions takes under two minutes.',
    steps: [
      {
        title: 'Screenshot your active subscriptions',
        body: 'Open iPhone Settings → Apple Account → Subscriptions and take a screenshot, or note charges from your last two bank statements.',
        notes: [
          { label: 'From Bobby', body: 'Open your subscription list and screenshot or copy each entry.' },
          { label: 'From Rocket Money', body: 'Open the recurring charges view to check every active service.' },
        ],
      },
      {
        title: 'Import into SubWard with Smart Scan',
        body: 'Feed your screenshot into SubWard’s on-device Smart Scan (1 complimentary scan included) or pick from the 60+ service catalog.',
      },
      {
        title: 'Set your active free trials',
        body: 'Mark any trial end date so SubWard automatically calculates the 24-hour cancel deadline and schedules 3-day, 24-hour, and 2-hour alerts.',
      },
      {
        title: 'Close out your old app',
        body: 'Once your list is verified in SubWard, tidy up the app you are leaving.',
        notes: [
          { label: 'Bobby', body: 'Data lives on-device; keep a copy before deleting if needed.' },
          { label: 'Rocket Money', body: 'Cancel Premium, unlink bank accounts, then delete your account in settings.' },
        ],
      },
    ],
  },
  methodology: {
    reviewed: 'December 11, 2026',
    method:
      'We compared each app’s current App Store listing, official privacy labels, and published pricing, focusing on bank-login requirements, trial-deadline alerts, offline operation, and pricing model.',
    disclosure: 'HelpfulBench makes SubWard. We note clearly where bank-linked apps like Rocket Money do more.',
    sources: [
      { label: 'Apple Support: Cancel a subscription from Apple', href: 'https://support.apple.com/en-us/118428' },
      { label: 'SubWard Privacy Policy', href: '/apps/subward/privacy' },
    ],
    corrections: { label: 'Send us a correction', href: '/contact' },
  },
  faq: {
    title: 'Frequently asked questions',
    items: [
      {
        q: 'Is SubWard a good alternative to Rocket Money?',
        a: 'If you rely on automatic bank detection or bill negotiation, Rocket Money does more. If you want to track subscriptions and free trials privately without linking your bank or paying monthly, SubWard is built for that.',
      },
      {
        q: 'Does SubWard need access to my bank account?',
        a: 'No. SubWard never connects to your bank, never scans your email, and never requires an account.',
      },
      {
        q: 'Can SubWard cancel subscriptions for me?',
        a: 'No. SubWard alerts you ahead of deadlines and opens the official Apple Subscriptions or provider cancel page in one tap.',
      },
      {
        q: 'What is included in SubWard’s starter tier vs Pro?',
        a: 'Starter ($0) tracks up to 5 active items with unlimited canceled history, full 3-stage trial alerts, Honest Cancel Guides, PDF/Excel/CSV export, and 1 complimentary Smart Scan. Pro is $14.99 one-time Lifetime with Family Sharing (or $10.00/year).',
      },
    ],
  },
  cta: {
    title: 'Track subscriptions without handing over your bank login',
    body: 'Start with 5 active items at $0. Unlock unlimited tracking and Smart Scan once for $14.99.',
    secondary: { label: 'Learn about SubWard', href: '/apps/subward' },
  },
  trademarkNote:
    'Bobby and Rocket Money are trademarks of their respective owners. HelpfulBench is not affiliated with or endorsed by them.',
}
