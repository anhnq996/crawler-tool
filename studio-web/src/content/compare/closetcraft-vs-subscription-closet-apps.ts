import { appBySlug } from '../../components/data'
import { comparisonTitle, type ComparisonContent } from '../../templates/ComparisonPage'

const app = appBySlug('closetcraft')
const SLUG = 'closetcraft-vs-subscription-closet-apps'

export const closetcraftVsSubscriptionClosetApps: ComparisonContent = {
  app,
  competitors: [
    { name: 'Indyx / Whering', monogram: 'IW', maker: 'Social & stylist wardrobe apps' },
    { name: 'Credit-Based Apps', monogram: 'CB', maker: 'Pay-per-cutout AI closets' },
  ],
  seo: {
    title: 'ClosetCraft vs Subscription & Social Closet Apps (2026)',
    description:
      'Compare ClosetCraft with popular digital closet apps: free on-device background removal, no social feed, trip packing, cost-per-wear, and pay-once pricing.',
    canonical: `https://helpfulbench.com/compare/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Compare', href: '/compare' },
    { label: 'ClosetCraft vs. subscription closet apps', href: `/compare/${SLUG}` },
  ],
  hero: {
    eyebrow: 'Comparison',
    title: comparisonTitle(['Subscription & Social Closet Apps'], 2026),
    intro:
      'Digital wardrobe apps often charge AI credits for background removal or turn your closet into another social feed. Here is how ClosetCraft compares.',
    byline: 'By the HelpfulBench team. We make ClosetCraft.',
    updated: { iso: '2026-12-01', label: 'December 1, 2026' },
  },
  verdict: {
    summary:
      'Choose ClosetCraft if you want a completely private iPhone wardrobe with unlimited free background removal, a clean outfit canvas, trip packing, and a one-time $19.99 Pro upgrade. Choose social wardrobe platforms like Indyx or Whering if you want community styling feeds, human stylist bookings, or Android support.',
    picks: [
      { label: 'Choose ClosetCraft if', body: 'you want free on-device cutouts, zero social noise, and pay-once ownership.', primary: true },
      { label: 'Choose Indyx / Whering if', body: 'you enjoy community lookbooks, stylist feedback, or cross-platform web access.' },
      { label: 'Choose Credit-Based Apps if', body: 'you need cloud AI try-on avatars and do not mind recurring credits.' },
    ],
  },
  table: {
    title: 'ClosetCraft vs social and subscription closet apps',
    caption: 'Feature, privacy, and pricing comparison of digital closet apps',
    columns: [
      { name: 'ClosetCraft', note: 'HelpfulBench', highlight: true },
      { name: 'Social Wardrobe Apps', note: 'Indyx, Whering style' },
      { name: 'Credit-Based AI Closets', note: 'Monthly subscriptions' },
    ],
    rows: [
      { label: 'Background removal', cells: [{ mark: 'yes', text: 'Free & unlimited on-device' }, { mark: 'yes', text: 'Cloud processed' }, { mark: 'partial', text: 'Credit limits or paid tier' }] },
      { label: 'Social feed & ads', cells: [{ mark: 'yes', text: 'None' }, { mark: 'no', text: 'Social feed & brand links' }, { mark: 'partial', text: 'Upsells & shopping promos' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No' }, { mark: 'no', text: 'Required' }, { mark: 'no', text: 'Required' }] },
      { label: 'Works offline', cells: [{ mark: 'yes', text: '100% offline' }, { mark: 'no', text: 'Cloud synced' }, { mark: 'no', text: 'Cloud dependent' }] },
      { label: 'Trip packing from outfits', cells: [{ mark: 'yes', text: 'Auto-deduplicated (Pro)' }, { mark: 'partial', text: 'Packing lists' }, { mark: 'partial', text: 'Usually paid add-on' }] },
      { label: 'Price', cells: ['Free (60 items), or $19.99 once', 'Free + paid stylist / Pro', '$6–15 per month'] },
    ],
  },
  whoShouldSwitch: {
    title: 'Who should switch to ClosetCraft',
    intro: 'ClosetCraft was designed after reading hundreds of complaints about slow cloud closets and paywalled background removal.',
    switchTitle: 'ClosetCraft fits best if you…',
    switchItems: [
      'want fast, unlimited background removal without uploading photos of your bedroom',
      'have no interest in followers, public profiles, or shopping feeds',
      'want to plan outfits on a calendar and convert trips into a packing checklist',
      'prefer owning your tool with one $19.99 payment rather than paying forever',
    ],
    stayTitle: 'You may prefer another app if you…',
    stayItems: [
      { text: 'want to hire a human stylist to build outfits for you', who: 'Indyx' },
      { text: 'love sharing outfits with friends and browsing public closets', who: 'Whering' },
      { text: 'use an Android phone or want desktop web editing', who: 'Cross-platform apps' },
    ],
  },
  prosCons: {
    title: 'Pros and cons',
    entries: [
      {
        app,
        bestFor: 'Private wardrobe organization & calm outfit planning',
        pros: ['Free unlimited on-device cutouts via Apple Vision', 'Accessories-first outfit generator + free-form canvas', 'Multiple outfits per day & auto-deduplicated trip packing', 'Pay-once $19.99 Pro with Family Sharing'],
        cons: ['iPhone only (no Android or web app)', 'No community styling or virtual try-on avatars'],
      },
      {
        competitor: { name: 'Social & Stylist Closet Apps', monogram: 'SS', maker: 'Cloud wardrobe platforms' },
        bestFor: 'Community inspiration & stylist consultations',
        pros: ['Android, iOS, and web sync across devices', 'Access to human stylists and social lookbooks'],
        cons: ['Requires an account and cloud photo uploads', 'Shopping prompts and recurring Pro subscriptions'],
      },
    ],
  },
  migration: {
    title: 'How to start cleanly in ClosetCraft',
    intro: 'You do not need to photograph every single drawer on day one.',
    steps: [
      {
        title: 'Start with 15–20 pieces you wore this week',
        body: 'Snap photos from your camera roll or directly on a hanger. On-device background removal cuts each piece cleanly in about a second.',
      },
      {
        title: 'Tag seasons and accessories',
        body: 'Add shoes, bags, and outerwear so the Smart Suggester builds complete head-to-toe outfits.',
      },
      {
        title: 'Log outfits as you get dressed',
        body: 'One tap on the Wear Calendar updates wear counts and cost-per-wear automatically without tedious manual spreadsheets.',
      },
    ],
  },
  methodology: {
    reviewed: 'December 1, 2026',
    method:
      'We compared public App Store listings, background-removal limits, privacy policies, and subscription tiers across leading wardrobe organizer apps.',
    disclosure: 'HelpfulBench builds ClosetCraft. We credit social and stylist platforms honestly where their features differ.',
    sources: [
      { label: 'ClosetCraft Privacy Policy', href: '/apps/closetcraft/privacy' },
      { label: 'Cost Per Wear Calculator', href: '/tools/cost-per-wear-calculator' },
    ],
    corrections: { label: 'Send us a correction', href: '/contact' },
  },
  faq: {
    title: 'Frequently asked questions',
    items: [
      {
        q: 'Why is background removal free in ClosetCraft when others charge credits?',
        a: 'Because it runs 100% on your iPhone using Apple Vision rather than costing us cloud GPU fees per image.',
      },
      {
        q: 'Can I try ClosetCraft without paying?',
        a: 'Yes. The free tier includes up to 60 clothing items, 25 outfits, unlimited free background removal, and CSV export.',
      },
      {
        q: 'How do I back up my closet if everything is local?',
        a: 'ClosetCraft keeps automatic rotating local snapshots and supports full JSON backup & restore to iCloud Drive or Files.',
      },
    ],
  },
  cta: {
    title: 'Your closet, private and ad-free',
    body: 'Start free for up to 60 pieces with unlimited on-device cutouts, or unlock unlimited Pro once for $19.99.',
    secondary: { label: 'Learn about ClosetCraft', href: '/apps/closetcraft' },
  },
}
