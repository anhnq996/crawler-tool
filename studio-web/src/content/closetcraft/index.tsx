import { appBySlug } from '../../components/data'
import type { LandingContent } from '../../templates/AppLandingPage'
import {
  CanvasScreen,
  ClosetGridScreen,
  CutoutScreen,
  InsightsScreen,
  PlanPackingScreen,
  SuggestScreen,
} from './screens'

const app = appBySlug('closetcraft')

const FAQ = [
  {
    q: 'Are my clothing photos uploaded to a server?',
    a: 'No. Background removal runs directly on your iPhone using Apple Vision. Your photos and outfit plans stay on your device and never touch our servers.',
  },
  {
    q: 'How good is the free background removal?',
    a: 'It uses the built-in iOS subject-isolation engine, so sweaters, shirts, shoes, and bags cut out cleanly in about a second without cloud credits or watermarks. You can always keep the original photo if you prefer.',
  },
  {
    q: 'What is included in the free version vs Pro?',
    a: 'The free version gives you up to 60 clothing items, 25 saved outfits, unlimited on-device background removal, wear calendar logging, and CSV export. ClosetCraft Pro ($19.99 once or $9.99/year) unlocks unlimited items and outfits, trip packing lists, full cost-per-wear insights, widgets, and JSON backup.',
  },
  {
    q: 'Can I add bags, shoes, and accessories?',
    a: 'Yes. Accessories have 8 dedicated types (bags, jewelry, hats, belts, socks, eyewear, scarves, and other), and you can toggle whether to include accessories when generating outfits.',
  },
  {
    q: 'Is there a social feed or influencer marketplace?',
    a: 'No. ClosetCraft has no public profiles, no followers, and no sponsored clothing links. It is built purely as a private tool for your own wardrobe.',
  },
]

export const closetcraftContent: LandingContent = {
  app,
  seo: {
    title: 'Digital Closet & Outfit Planner for iPhone — Private, No Ads | ClosetCraft',
    description:
      'Organize your wardrobe with free on-device background removal, smart outfit suggestions, a wear calendar, and trip packing lists. No social feed, no ads.',
    canonical: 'https://helpfulbench.com/apps/closetcraft',
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Apps', href: '/apps' },
    { label: 'ClosetCraft', href: '/apps/closetcraft' },
  ],
  hero: {
    title: 'Digital Closet & Outfit Planner — private, no ads',
    subtitle:
      'Snap your clothes, get clean cutouts for free on your iPhone, build outfits, and pack for trips. No social feed, no account.',
    screen: <ClosetGridScreen />,
    trust: ['Free background removal', 'No social feed', 'Pro is $19.99 once'],
  },
  pain: {
    eyebrow: 'Why ClosetCraft',
    title: "Closet apps shouldn't feel like social media",
    intro: 'Your wardrobe is personal. Getting dressed should be calm, fast, and free of feeds or credit limits.',
    fixLabel: 'With ClosetCraft',
    items: [
      {
        pain: 'Other closet apps lock background removal behind credits or monthly subscriptions.',
        fix: 'Unlimited on-device background removal is free forever on your iPhone.',
      },
      {
        pain: 'Many wardrobe apps push influencer feeds, shoppable links, and noisy notifications.',
        fix: 'Zero social feed, zero ads, and zero accounts. Just the clothes you already own.',
      },
      {
        pain: 'It is easy to keep wearing the same 10 items while half your closet gathers dust.',
        fix: 'Cost-per-wear tracking and unworn alerts help you rotate and rediscover forgotten pieces.',
      },
    ],
  },
  features: {
    eyebrow: 'Features',
    title: 'Everything you need to wear more of what you own',
    intro: 'Five quiet tools built around your actual wardrobe.',
    items: [
      {
        eyebrow: 'On-device AI',
        title: 'Free background removal',
        body: 'Photograph any garment on your bed or a hanger. ClosetCraft strips the background right on your iPhone and detects the dominant color automatically.',
        points: ['Unlimited cutouts in the free tier', 'Zero cloud uploads or AI credits', 'Works completely offline'],
        screen: <CutoutScreen />,
      },
      {
        eyebrow: 'Outfit ideas',
        title: 'Smart suggester with accessories',
        body: 'Pick the season and occasion, pin one piece you want to wear, and shuffle combinations from your clean clothes — including bags, shoes, and jewelry.',
        points: ['Pin any garment and shuffle around it', 'Skips items marked in laundry', 'Toggle accessories on or off'],
        screen: <SuggestScreen />,
      },
      {
        eyebrow: 'Lookbook',
        title: 'Free-form outfit canvas',
        body: 'Arrange cutouts freely like a digital magazine layout. Drag, pinch to scale, rotate, and adjust layer order with zero snap-back.',
        points: ['Smooth layering and rotation', 'Save looks by occasion and season', 'Reuse saved outfits on your calendar'],
        screen: <CanvasScreen />,
      },
      {
        eyebrow: 'Calendar & travel',
        tag: 'Pro for Trips',
        title: 'Wear calendar and trip packing',
        body: 'Log morning, daytime, evening, or workout outfits on the calendar. For trips, pick your outfits and get a deduplicated packing checklist automatically.',
        points: ['Multiple outfits per day', 'Auto-counted wears for every piece', 'Shows how many outfits each item covers'],
        screen: <PlanPackingScreen />,
      },
      {
        eyebrow: 'Wardrobe math',
        tag: 'Pro',
        title: 'Cost per wear & unworn alerts',
        body: 'See total closet value, your best-value pieces, and items that have gone untouched for 90 days so you know what to wear next — or let go.',
        points: ['Cost-per-wear leaderboard', 'Category and color palette breakdown', 'Automatic local snapshots & JSON backup'],
        screen: <InsightsScreen />,
      },
    ],
  },
  screenshots: {
    eyebrow: 'Screenshots',
    title: 'Inside ClosetCraft',
    intro: 'Warm, quiet screens designed to put your clothes in focus.',
    items: [
      { title: 'Closet', caption: 'Browse clean cutouts by category, season, or laundry status.', screen: <ClosetGridScreen /> },
      { title: 'Cutout', caption: 'On-device background removal with zero uploads.', screen: <CutoutScreen /> },
      { title: 'Suggest', caption: 'Pin a favorite piece and shuffle outfit ideas.', screen: <SuggestScreen /> },
      { title: 'Canvas', caption: 'Layer, rotate, and scale outfits naturally.', screen: <CanvasScreen /> },
      { title: 'Trip packing', caption: 'Deduplicated checklists built straight from your outfits.', screen: <PlanPackingScreen /> },
      { title: 'Insights', caption: 'Track cost per wear and spot neglected pieces.', screen: <InsightsScreen /> },
    ],
  },
  pricing: {
    eyebrow: 'Pricing',
    title: 'Generous free tier. Pay once for Pro.',
    intro: 'Start cataloging your closet for free. Upgrade once if you need unlimited items and trip packing.',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Everything needed to digitize a capsule or everyday closet.',
        features: [
          'Up to 60 clothing items & 25 outfits',
          'Unlimited free background removal',
          'Smart outfit suggester & canvas',
          'Wear calendar & CSV export',
          'No ads, no account',
        ],
        ctaNote: 'Download and photograph your first pieces right away.',
      },
      {
        name: 'Pro',
        price: '$19.99',
        cadence: 'one time, lifetime',
        description: 'Built for full wardrobes and frequent travelers.',
        featuresLabel: 'Everything in Free, plus:',
        features: [
          'Unlimited clothing items & outfits',
          'Smart trip packing checklists',
          'Full cost-per-wear & unworn insights',
          'Home Screen widgets',
          'Full JSON backup & restore',
        ],
        highlight: true,
        tag: 'Lifetime',
        ctaNote: 'Or $9.99/year if you prefer. Family Sharing included on Lifetime.',
      },
    ],
    note: 'Pro Lifetime is a single in-app purchase with Family Sharing. All future updates are included.',
  },
  compare: {
    eyebrow: 'Compare',
    title: 'ClosetCraft vs subscription closet apps',
    intro: 'Why we left out social feeds, cloud lock-in, and credit walls.',
    caption: 'ClosetCraft compared with typical subscription and social closet apps',
    link: { label: 'Read the full comparison', href: '/compare/closetcraft-vs-subscription-closet-apps' },
    columns: [
      { name: 'ClosetCraft', highlight: true },
      { name: 'Typical closet apps', note: 'Social or subscription' },
    ],
    rows: [
      { label: 'Background removal', cells: [{ mark: 'yes', text: 'Free & unlimited on-device' }, { mark: 'partial', text: 'Credits or Pro tier' }] },
      { label: 'Social feed / ads', cells: [{ mark: 'yes', text: 'None, ever' }, { mark: 'no', text: 'Feeds, shop links, or ads' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Usually required' }] },
      { label: 'Price', cells: ['Free, or $19.99 once', '$5–15 per month'] },
    ],
  },
  faq: {
    title: 'ClosetCraft questions, answered',
    intro: 'Straight answers about privacy, background removal, and pricing.',
    items: FAQ,
  },
  cta: {
    title: 'Fall in love with your closet again',
    body: 'Free for up to 60 pieces with unlimited on-device background removal. Upgrade once for $19.99 anytime.',
    secondary: { label: 'See pricing', href: '#pricing' },
  },
  schema: {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'ClosetCraft',
    operatingSystem: 'iOS',
    applicationCategory: 'LifestyleApplication',
    description: 'Private digital closet and outfit planner with free on-device background removal for iPhone.',
    offers: [
      { '@type': 'Offer', name: 'Free', price: '0', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'Pro lifetime', price: '19.99', priceCurrency: 'USD' },
    ],
    aggregateRating: { '@type': 'AggregateRating', ratingValue: app.rating, ratingCount: 860 },
  },
}
