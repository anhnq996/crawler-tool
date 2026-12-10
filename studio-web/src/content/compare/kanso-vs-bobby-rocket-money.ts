import { appBySlug } from '../../components/data'
import { comparisonTitle, type ComparisonContent } from '../../templates/ComparisonPage'

const app = appBySlug('kanso')
const SLUG = 'bobby-rocket-money-alternative'

/*
 * Competitor facts below reflect public App Store listings and official websites as we understand them.
 * VERIFY every competitor claim and price against current sources before publishing.
 */
export const kansoVsBobbyRocketMoney: ComparisonContent = {
  app,
  competitors: [
    { name: 'Bobby', monogram: 'B', maker: 'Manual subscription tracker' },
    { name: 'Rocket Money', monogram: 'RM', maker: 'Bank-linked money app' },
  ],
  seo: {
    title: 'Best Bobby & Rocket Money Alternative (2026): No Ads, Pay Once | Kanso',
    description:
      'An honest comparison of Kanso, Bobby, and Rocket Money for tracking subscriptions and free trials: price, bank login, ads, offline use, and who each app suits best.',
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
      'Kanso, Bobby, and Rocket Money all help you keep track of recurring charges, but they work very differently. Here is a plain comparison, including where the other apps are the better choice.',
    byline: 'By the HelpfulBench team. We make Kanso.',
    updated: { iso: '2026-01-15', label: 'January 15, 2026' },
  },
  verdict: {
    summary:
      'If you want a private subscription and free-trial tracker with no bank login, no ads, and a single price, Kanso is a good fit. If you want subscriptions found automatically, or help cancelling and negotiating bills, Rocket Money does things Kanso does not. Bobby is a solid manual tracker, and if it already works for you there is little reason to switch.',
    picks: [
      { label: 'Choose Kanso if', body: 'you want free-trial reminders and privacy, and prefer paying once.', primary: true },
      { label: 'Choose Bobby if', body: 'you want a simple manual list and are happy with how it works today.' },
      { label: 'Choose Rocket Money if', body: 'you are comfortable linking your bank and want automatic detection and cancellation help.' },
    ],
  },
  table: {
    title: 'Kanso vs Bobby vs Rocket Money at a glance',
    caption: 'Feature, privacy, and price comparison of Kanso, Bobby, and Rocket Money',
    columns: [
      { name: 'Kanso', note: 'HelpfulBench', highlight: true },
      { name: 'Bobby', note: 'Manual tracker' },
      { name: 'Rocket Money', note: 'Bank-linked' },
    ],
    rows: [
      { label: 'How subscriptions are added', cells: ['Catalog, manual, or receipt scan', 'You enter them', 'Detected from linked accounts'] },
      { label: 'Free-trial end-date reminders', cells: [{ mark: 'yes', text: '3d, 24h & 2h deadline alerts' }, { mark: 'partial', text: 'Renewal reminders' }, { mark: 'partial', text: 'Alerts on charges' }] },
      { label: 'Bank login required', cells: [{ mark: 'yes', text: 'No' }, { mark: 'yes', text: 'No' }, { mark: 'partial', text: 'Yes, core to how it works' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No' }, { mark: 'yes', text: 'No' }, { mark: 'partial', text: 'Yes' }] },
      { label: 'Ads', cells: [{ mark: 'yes', text: 'None' }, { mark: 'yes', text: 'None' }, { mark: 'partial', text: 'No banners; Premium upsells' }] },
      { label: 'Works offline', cells: [{ mark: 'yes', text: 'Yes' }, { mark: 'yes', text: 'Yes' }, { mark: 'no', text: 'Needs a connection' }] },
      { label: 'Cancellation support', cells: [{ mark: 'partial', text: '1-tap cancel guides' }, { mark: 'no', text: 'No' }, { mark: 'yes', text: 'Concierge & bill negotiation' }] },
      { label: 'Platforms', cells: ['iPhone', 'iPhone', 'iOS, Android, web'] },
      { label: 'Price', cells: ['Free (5 active), or $14.99 once', 'Free tier, one-time upgrade', 'Free tier, Premium monthly'] },
    ],
    footnote:
      'Prices in USD as listed in January 2026 and may vary by region. Rocket Money Premium uses pay-what-you-choose monthly pricing, and its bill negotiation service charges a share of any savings. Check each app’s App Store listing for current details.',
  },
  whoShouldSwitch: {
    title: 'Who should switch',
    intro: 'Switching only makes sense if Kanso fixes something that bothers you about your current app.',
    switchTitle: 'Kanso is a good fit if you…',
    switchItems: [
      'would rather not share bank logins with a third party',
      'mostly want to catch free trials before they convert to paid',
      'prefer one payment over another monthly subscription',
      'want your data to stay on your iPhone and work offline',
    ],
    stayTitle: 'You may be better off staying if you…',
    stayItems: [
      { text: 'want subscriptions found for you automatically', who: 'Rocket Money' },
      { text: 'want an app to cancel or negotiate bills on your behalf', who: 'Rocket Money' },
      { text: 'use Android or need access on the web', who: 'Rocket Money' },
      { text: 'are happy with a simple manual list you already have', who: 'Bobby' },
    ],
  },
  prosCons: {
    title: 'Pros and cons of each app',
    entries: [
      {
        app,
        bestFor: 'Private trial and renewal tracking',
        pros: ['Free up to 5 active items, $14.99 lifetime Pro', 'Alerts timed to Apple 24h cancel rules', 'On-device receipt & screenshot scanner', '1-tap cancel guides, works offline'],
        cons: ['No automatic bank-feed detection', 'iPhone only', 'No concierge bill negotiation'],
      },
      {
        competitor: { name: 'Bobby', monogram: 'B', maker: 'Manual subscription tracker' },
        bestFor: 'A simple, visual subscription list',
        pros: ['Clean, simple manual tracker', 'No bank login needed', 'Free tier lets you try it', 'One-time upgrade rather than a subscription'],
        cons: ['Subscriptions are entered by hand', 'Full use requires the paid upgrade', 'iPhone only'],
      },
      {
        competitor: { name: 'Rocket Money', monogram: 'RM', maker: 'Bank-linked money app' },
        bestFor: 'Hands-off tracking and cancellation help',
        pros: ['Finds recurring charges automatically', 'Can help cancel subscriptions and negotiate bills', 'Budgeting tools beyond subscriptions', 'Available on iOS, Android, and web'],
        cons: ['Requires an account and linked bank accounts', 'Many features need monthly Premium', 'Bill negotiation takes a share of savings', 'Needs an internet connection'],
      },
    ],
  },
  migration: {
    title: 'How to switch to Kanso',
    intro: 'There is no automatic import, so plan for a short manual setup. Most people track a few dozen items or fewer.',
    steps: [
      {
        title: 'List what you currently pay for',
        body: 'Write down each subscription with its price, billing cycle, and next renewal date. Check the last two months of bank statements to catch anything missing.',
        notes: [
          { label: 'From Bobby', body: 'Open your subscription list and copy each entry.' },
          { label: 'From Rocket Money', body: 'Open the recurring charges or subscriptions view and note each item.' },
        ],
      },
      {
        title: 'Add them to Kanso',
        body: 'Enter each subscription with its price, cycle, and next renewal date. Kanso schedules a reminder before each renewal.',
      },
      {
        title: 'Add active free trials',
        body: 'For each trial, add the end date so Kanso can remind you before it converts to a paid plan.',
      },
      {
        title: 'Close out your old app',
        body: 'Once everything is in Kanso, tidy up the app you are leaving.',
        notes: [
          { label: 'Bobby', body: 'Data is stored on your device, so deleting the app removes it. Keep a copy first if you want one.' },
          {
            label: 'Rocket Money',
            body: 'Cancel any Premium plan where you started it, unlink your bank accounts, then delete your account from the app’s settings.',
          },
        ],
      },
    ],
  },
  methodology: {
    reviewed: 'January 15, 2026',
    method:
      'We compared each app’s current App Store listing, official website, and published pricing, focusing on price, privacy, and core subscription-tracking features. We did not test bill negotiation.',
    disclosure: 'HelpfulBench makes Kanso. We have tried to be fair and to say clearly where other apps do more.',
    sources: [
      { label: 'Bobby on the App Store', href: '#' },
      { label: 'Rocket Money on the App Store', href: '#' },
      { label: 'Rocket Money pricing (official site)', href: '#' },
    ],
    corrections: { label: 'Send us a correction', href: '/contact' },
  },
  faq: {
    title: 'Frequently asked questions',
    items: [
      {
        q: 'Is Kanso a good alternative to Rocket Money?',
        a: 'It depends on what you use Rocket Money for. If you rely on automatic detection, cancellation help, or bill negotiation, Rocket Money does more. If you mainly want to track subscriptions and free trials without linking your bank or paying monthly, Kanso covers that.',
      },
      {
        q: 'Does Kanso need access to my bank account?',
        a: 'No. You add subscriptions yourself. Kanso never connects to your bank, and it does not require an account.',
      },
      {
        q: 'Can Kanso cancel subscriptions for me?',
        a: 'No. Kanso reminds you before renewals and trial end dates. You cancel with the provider directly, or in iPhone Settings under your name, then Subscriptions, for App Store purchases.',
      },
      {
        q: 'Can I import my subscriptions from Bobby or Rocket Money?',
        a: 'Not automatically. You add them by hand, which usually takes a few minutes. See the steps above.',
      },
      {
        q: 'Is there a free version of Kanso?',
        a: 'Yes. Kanso is free for up to 5 active subscriptions or free trials (canceled items do not count), with full trial reminders and cancel guides. Pro is a one-time $14.99 purchase with Family Sharing (or $7.99/year).',
      },
    ],
  },
  cta: {
    title: 'Track subscriptions without handing over your bank login',
    body: 'Free for up to 5 active items. Upgrade once for $14.99 — no ads, no account, no bank connection.',
    secondary: { label: 'Learn about Kanso', href: '/apps/kanso' },
  },
  trademarkNote:
    'Bobby and Rocket Money are trademarks of their respective owners. HelpfulBench is not affiliated with or endorsed by them. Information is provided for comparison and may change; check each provider for current details.',
}
