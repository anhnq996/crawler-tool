import { appBySlug, POSTS, type AppInfo, type PostInfo } from '../../components/data'
import type { FaqItem } from '../../components/FaqAccordion'

export type BlogSection = {
  id: string
  title: string
  paragraphs: string[]
  list?: string[]
  tip?: string
}

export type BlogArticle = {
  post: PostInfo
  app: AppInfo
  seo: { title: string; description: string }
  intro: string
  sections: BlogSection[]
  inlineCta: {
    title: string
    body: string
    toolLink?: { label: string; href: string }
  }
  faq: FaqItem[]
}

const bySlug = (slug: string) => POSTS.find((p) => p.slug === slug)!

export const BLOG_ARTICLES: Record<string, BlogArticle> = {
  'accurate-blood-pressure-at-home': {
    post: bySlug('accurate-blood-pressure-at-home'),
    app: appBySlug('pulselog'),
    seo: {
      title: 'How to Take an Accurate Blood Pressure Reading at Home',
      description:
        'A calm, practical checklist for measuring blood pressure accurately at home: timing, posture, cuff placement, and what to bring to your doctor.',
    },
    intro:
      'Small differences in posture, cuff placement, or timing can swing a systolic blood pressure reading by 10 to 20 mmHg. Following a simple five-minute routine ensures the log you share with your doctor reflects your real baseline.',
    sections: [
      {
        id: 'before-you-sit',
        title: '1. Prepare 30 minutes before measuring',
        paragraphs: [
          'Caffeine, nicotine, exercise, and a full bladder all push blood pressure temporarily upward. Try to measure before morning coffee or at least 30 minutes afterward.',
          'Empty your bladder first — a full bladder alone can raise readings by roughly 10 to 15 mmHg.',
        ],
        list: [
          'Avoid coffee, tea, energy drinks, and smoking for 30 minutes prior',
          'Skip brisk exercise right before sitting down to measure',
          'Take readings at roughly the same times morning and evening',
        ],
      },
      {
        id: 'posture-and-cuff',
        title: '2. Sit quietly and check your cuff fit',
        paragraphs: [
          'Rest quietly in a chair for five full minutes with your back supported and both feet flat on the floor. Crossing your legs or ankles quietly inflates systolic numbers.',
          'Place the cuff on bare skin — not over a sweater or shirt sleeve — with your arm supported on a table so the middle of the cuff rests at heart level.',
        ],
        tip: 'Measure twice, one minute apart. Recording both or logging the settled reading gives your physician far cleaner trend data than a single rushed measurement.',
      },
      {
        id: 'what-to-log',
        title: '3. Log context alongside the numbers',
        paragraphs: [
          'A reading by itself tells only half the story. Noting whether you took a morning reading before medication, felt stressed, or used your left vs. right arm makes patterns obvious across 7 and 30 days.',
          'When bringing logs to an appointment, doctors prefer clear morning vs. evening averages alongside a chronological table rather than loose paper scraps.',
        ],
      },
    ],
    inlineCta: {
      title: 'Keep a clean blood pressure diary on your iPhone',
      body: 'PulseLog lets you log readings in seconds, scan digital cuff displays on-device, and generate a doctor-ready PDF report without ads or accounts.',
      toolLink: { label: 'Try the free Blood Pressure Category Checker', href: '/tools/blood-pressure-chart' },
    },
    faq: [
      {
        q: 'Which arm should I use for blood pressure?',
        a: 'Measure both arms the first few times. If one arm consistently reads higher, use that arm going forward unless your doctor advises otherwise.',
      },
      {
        q: 'Why is my morning reading different from my evening reading?',
        a: 'Blood pressure follows a natural daily rhythm and frequently shifts between waking hours and evening rest. Tracking morning and evening averages separately helps spot patterns.',
      },
      {
        q: 'Can my iPhone camera measure blood pressure directly?',
        a: 'No. Phone cameras cannot measure blood pressure accurately. Always use a validated upper-arm cuff monitor.',
      },
    ],
  },
  'quiet-cost-of-forgotten-subscriptions': {
    post: bySlug('quiet-cost-of-forgotten-subscriptions'),
    app: appBySlug('kanso'),
    seo: {
      title: 'The Quiet Cost of Forgotten Subscriptions',
      description:
        'Why small recurring charges and free trials slip past notice, and a 15-minute audit to keep only what you actually use.',
    },
    intro:
      'Most people estimate their monthly subscription spending at half of what actually leaves their accounts. Individually, $4.99 here and $12.99 there look harmless — until you add up an entire year.',
    sections: [
      {
        id: 'why-we-miss-them',
        title: 'Why small recurring bills go unnoticed',
        paragraphs: [
          'Subscriptions arrive on staggered billing cycles: weekly fitness apps, monthly streaming services, quarterly software tools, and annual cloud plans. Because no single day looks dramatic, the yearly total stays invisible.',
          'Free trials compound the issue. Many 7-day trials roll automatically into a full-year charge unless canceled at least 24 hours before the renewal timestamp.',
        ],
      },
      {
        id: 'fifteen-minute-audit',
        title: 'Run a 15-minute subscription audit',
        paragraphs: [
          'You do not need to hand your bank password to a third-party platform to find recurring charges. Run through three places once every quarter:',
        ],
        list: [
          'Open iPhone Settings → your name → Subscriptions to see every App Store plan and trial',
          'Check Google Play Subscriptions if you use Android or shared family devices',
          'Search your email inbox for "receipt", "renewal", and "free trial"',
          'Scan the last 60 days of credit card statements for repeating monthly or yearly amounts',
        ],
        tip: 'Ask one simple question for every line item: "If this expired today, would I go out of my way to sign up again?" If not, cancel it right away.',
      },
      {
        id: 'timing-trial-cancels',
        title: 'Catch trials 24 hours before the deadline',
        paragraphs: [
          'On the App Store and Google Play, canceling a trial immediately after subscribing almost always preserves full access until the trial end date while preventing surprise renewals.',
          'If you prefer deciding closer to the end, set reminders at least 24 hours ahead of the billing timestamp — never on the morning of renewal.',
        ],
      },
    ],
    inlineCta: {
      title: 'Track every trial and subscription without a bank login',
      body: 'Kanso stays 100% on your iPhone, alerts you 3 days, 24h, and 2h before a free trial ends, and opens the official cancel page in one tap.',
      toolLink: { label: 'Add up your subscriptions with our free calculator', href: '/tools/subscription-cost-calculator' },
    },
    faq: [
      {
        q: 'Does deleting an app cancel its subscription?',
        a: 'No. Deleting an app removes it from your Home Screen only. Subscriptions continue renewing through your Apple ID, Google Play, or web account until canceled.',
      },
      {
        q: 'How early should I cancel a free trial?',
        a: 'At least 24 hours before the trial end timestamp on Apple App Store and Google Play.',
      },
    ],
  },
  'capsule-wardrobe-from-what-you-own': {
    post: bySlug('capsule-wardrobe-from-what-you-own'),
    app: appBySlug('closetcraft'),
    seo: {
      title: 'Build a Capsule Wardrobe From What You Already Own',
      description:
        'Skip the shopping list. Use cost-per-wear and the pieces you reach for every week to assemble a practical capsule wardrobe from your existing closet.',
    },
    intro:
      'Most capsule wardrobe guides start with a shopping list of 30 neutral basics. In reality, your best capsule is almost certainly already hanging in your closet — buried behind pieces you rarely wear.',
    sections: [
      {
        id: 'audit-what-you-wear',
        title: '1. Start with the 15 pieces you wore last month',
        paragraphs: [
          'Instead of pulling everything onto your bed, look backward at the last two to four weeks. Which tops, trousers, shoes, and bags did you genuinely reach for without thinking?',
          'Those pieces already fit your real weather, commute, comfort standard, and personal style.',
        ],
      },
      {
        id: 'spot-neglected-pieces',
        title: '2. Pair one neglected piece with two proven favorites',
        paragraphs: [
          'Clothes go unworn for two very different reasons: either they do not fit comfortably anymore, or you simply forgot how to style them.',
          'Before donating or replacing anything, try pairing an unworn piece with two items you wear constantly. If it works, save the outfit so getting dressed takes zero guesswork.',
        ],
        tip: 'Track wears for 30 days. Seeing a $180 coat drop below $1 per wear while an impulse $40 top sits at $20 per wear changes how you shop forever.',
      },
      {
        id: 'pack-light-for-trips',
        title: '3. Build trip packing lists from outfits, not individual items',
        paragraphs: [
          'Overpacking happens when you toss random shirts and extra shoes into a suitcase "just in case." Pick one outfit per time slot on your trip, then deduplicate the shared jeans, jacket, and sneakers into one compact checklist.',
        ],
        list: [
          'Choose 1–2 pairs of shoes that match every planned look',
          'Re-wear outerwear and denim across 3–4 days',
          'Let outfit count drive what goes in the bag',
        ],
      },
    ],
    inlineCta: {
      title: 'Organize your real closet privately on iPhone',
      body: 'ClosetCraft removes garment backgrounds on-device for free, helps you remix outfits with accessories, and tracks cost per wear without social feeds or ads.',
      toolLink: { label: 'Try the free Cost Per Wear Calculator', href: '/tools/cost-per-wear-calculator' },
    },
    faq: [
      {
        q: 'How many pieces should a capsule wardrobe have?',
        a: 'There is no magic rule. Anywhere from 25 to 45 pieces per season — excluding workout gear and sleepwear — gives plenty of variety without decision fatigue.',
      },
      {
        q: 'What counts as a good cost per wear?',
        a: 'Everyday basics and shoes often reach $0.50 to $2.00 per wear over a few years, while occasional pieces naturally sit higher.',
      },
    ],
  },
}
