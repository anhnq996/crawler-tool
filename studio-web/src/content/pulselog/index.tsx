import { appBySlug } from '../../components/data'
import type { LandingContent } from '../../templates/AppLandingPage'
import { FamilyScreen, HealthScreen, ReportScreen, ScanScreen, TodayScreen, TrendsScreen } from './screens'

const app = appBySlug('pulselog')

const FAQ = [
  {
    q: 'Can my iPhone measure blood pressure?',
    a: "No. An iPhone can't measure blood pressure on its own, and apps that claim to do it with the camera or a fingertip on the lens are not accurate. Some smartwatches can flag possible high blood pressure patterns, but they don't give you a reading. For real numbers you need a validated upper-arm cuff monitor. PulseLog helps you record, scan, and understand the readings from that monitor.",
  },
  {
    q: 'Is PulseLog free?',
    a: 'Yes. Manual logging, charts, Apple Health sync, and Face ID lock are free with no ads. PulseLog Pro is a one-time $12.99 purchase that adds monitor scanning, doctor PDF reports, morning vs evening trends, and family profiles. It is not a subscription, and Family Sharing is supported.',
  },
  {
    q: 'Do I need an account, and where is my data stored?',
    a: 'No account is needed. Your readings are stored on your iPhone. If you turn on iCloud backup, they are encrypted in your own iCloud account, which we cannot access. We do not run servers that collect your health data.',
  },
  {
    q: 'Which blood pressure monitors work with scanning?',
    a: 'Scanning works with most digital monitors that show systolic, diastolic, and pulse on a standard display. PulseLog reads the numbers on your device and always asks you to confirm before saving. You can also enter a reading by hand in a couple of taps.',
  },
  {
    q: 'Can I share my readings with my doctor?',
    a: 'Yes. PulseLog Pro creates a clean PDF with your averages, a morning vs evening breakdown, a chart, and a full table of readings for any date range. Send it by email, AirDrop, or print it before your appointment.',
  },
]

export const pulselogContent: LandingContent = {
  app,
  seo: {
    title: 'PulseLog: Private Blood Pressure Tracker',
    description:
      'Private iPhone blood pressure diary in 23 languages. Log readings fast, scan cuff monitors on-device, sync Apple Health, and export Doctor PDFs.',
    canonical: 'https://helpfulbench.com/apps/pulselog',
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Apps', href: '/apps' },
    { label: 'PulseLog', href: '/apps/pulselog' },
  ],
  hero: {
    title: 'Blood Pressure Tracker & Log for iPhone',
    subtitle: 'Log readings in seconds, scan your cuff monitor, share a doctor-ready PDF. No ads, no account.',
    screen: <TodayScreen />,
    trust: ['Free to download', 'Pro is $12.99 once', 'Data stays on your iPhone'],
  },
  pain: {
    eyebrow: 'Why PulseLog',
    title: 'Tired of paper logs and ad-filled apps?',
    intro: 'Keeping a blood pressure log should take seconds, not willpower.',
    fixLabel: 'With PulseLog',
    items: [
      {
        pain: 'Paper logs get smudged, lost, or left at home on the day of your appointment.',
        fix: 'Every reading is saved with the time, arm, and notes, and is ready to share as a PDF.',
      },
      {
        pain: 'Free tracker apps bury your numbers under banner ads and constant upgrade prompts.',
        fix: 'No ads, ever. Core logging is free, and Pro is one $12.99 purchase you keep for good.',
      },
      {
        pain: 'Many apps make you sign up and upload your health data to their servers.',
        fix: 'No account at all. Readings stay on your iPhone unless you choose to share them.',
      },
    ],
  },
  features: {
    eyebrow: 'Features',
    title: 'Everything you need for a clear blood pressure record',
    intro: 'Five things PulseLog does well, and nothing that gets in the way.',
    items: [
      {
        eyebrow: 'Fast entry',
        tag: 'Pro',
        title: 'Scan your monitor',
        body: "Point your camera at your cuff monitor's display. PulseLog reads systolic, diastolic, and pulse in about a second, and you confirm before it saves.",
        points: ['Works with most digital monitors', 'Processed on-device, photos never kept', 'Manual entry is always one tap away'],
        screen: <ScanScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Share',
        tag: 'Pro',
        title: 'Doctor PDF report',
        body: 'Turn weeks of readings into a one-page summary your doctor can scan in a minute, with averages, a chart, and the full reading table.',
        points: ['Pick any date range', 'Email, AirDrop, or print', 'Includes your notes and arm position'],
        screen: <ReportScreen />,
      },
      {
        eyebrow: 'Insights',
        tag: 'Pro',
        title: 'Morning vs evening trends',
        body: 'Blood pressure often changes through the day. See your morning and evening averages side by side, and how they shift month to month.',
        points: ['Clear 7, 30, and 90-day views', 'Plain-language summaries', 'Colors follow standard ranges'],
        screen: <TrendsScreen />,
      },
      {
        eyebrow: 'Household',
        tag: 'Pro',
        title: 'Family profiles',
        body: 'Track readings for a partner or parent on the same iPhone. Each profile keeps its own history, reminders, and reports.',
        points: ['Unlimited profiles', 'Separate PDF reports', 'Quick switch from the Today screen'],
        screen: <FamilyScreen />,
      },
      {
        eyebrow: 'Integrations',
        title: 'Apple Health sync',
        body: 'Optionally read and write blood pressure and heart rate with Apple Health, so readings from other apps and devices appear in one place.',
        points: ['Off until you turn it on', 'Choose exactly what to share', 'Free for everyone'],
        screen: <HealthScreen />,
      },
    ],
  },
  screenshots: {
    eyebrow: 'Screenshots',
    title: 'A closer look at PulseLog',
    intro: 'Calm screens, large numbers, and nothing you have to dig for.',
    items: [
      { title: 'Today', caption: 'Your latest reading and weekly range at a glance.', screen: <TodayScreen /> },
      { title: 'Scan', caption: 'Capture a reading straight from your monitor.', screen: <ScanScreen />, dark: true },
      { title: 'Trends', caption: 'Morning and evening averages, side by side.', screen: <TrendsScreen /> },
      { title: 'Report', caption: 'A doctor-ready PDF for any date range.', screen: <ReportScreen /> },
      { title: 'Family', caption: 'Separate profiles on one iPhone.', screen: <FamilyScreen /> },
      { title: 'Apple Health', caption: 'Optional two-way sync you control.', screen: <HealthScreen /> },
    ],
  },
  pricing: {
    eyebrow: 'Pricing',
    title: 'Free to start. Pay once for Pro.',
    intro: 'No subscription, no trial that quietly renews, no ads in either version.',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Everything you need to keep a reliable daily log.',
        features: ['Unlimited manual readings', 'Today view and 30-day charts', 'Apple Health sync', 'Face ID lock', 'No ads, no account'],
        ctaNote: 'Download and start logging right away.',
      },
      {
        name: 'Pro',
        price: '$12.99',
        cadence: 'one time, lifetime',
        description: 'Faster logging and reports for appointments.',
        featuresLabel: 'Everything in Free, plus:',
        features: ['Scan your cuff monitor', 'Doctor-ready PDF reports', 'Morning vs evening trends', 'Family profiles', 'Full history and CSV export'],
        highlight: true,
        tag: 'Lifetime',
        ctaNote: 'Unlock Pro inside the app after downloading.',
      },
    ],
    note: 'Pro is a one-time in-app purchase with Family Sharing. Every future update is included.',
  },
  compare: {
    eyebrow: 'Compare',
    title: 'PulseLog vs typical blood pressure apps',
    intro: 'How PulseLog stacks up against the ad-supported and subscription trackers in the App Store.',
    caption: 'PulseLog compared with typical blood pressure tracking apps',
    link: { label: 'Read the full comparison', href: '/compare/pulselog-vs-cloud-health-apps' },
    columns: [
      { name: 'PulseLog', highlight: true },
      { name: 'Typical BP apps', note: 'Ad-supported or subscription' },
    ],
    rows: [
      { label: 'Ads', cells: [{ mark: 'yes', text: 'None, ever' }, { mark: 'no', text: 'Common in free tiers' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Usually required' }] },
      { label: 'Doctor PDF report', cells: [{ mark: 'yes', text: 'Included in Pro' }, { mark: 'partial', text: 'Often subscription-only' }] },
      { label: 'Price', cells: ['Free, or $12.99 once', '$3–10 per month'] },
    ],
  },
  faq: {
    title: 'PulseLog questions, answered',
    intro: 'Honest answers about what PulseLog can and cannot do.',
    items: FAQ,
  },
  cta: {
    title: 'Start your blood pressure log today',
    body: 'Free to download. Upgrade to Pro once for $12.99 and keep it for good.',
    secondary: { label: 'See pricing', href: '#pricing' },
  },
  disclaimer: {
    title: 'Medical disclaimer.',
    body: 'PulseLog is not a medical device and does not measure blood pressure. It is a logging tool for readings taken with a separate monitor, and is not intended to diagnose, treat, cure, or prevent any condition. Always talk to a qualified healthcare professional about your readings and before changing any medication or treatment. If you think you are having a medical emergency, call your local emergency number.',
  },
  schema: {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'PulseLog',
    operatingSystem: 'iOS 17+',
    applicationCategory: 'HealthApplication',
    description: 'Private blood pressure tracker and pulse diary for iPhone in 23 languages with monitor OCR, Apple Health sync, and Doctor PDF reports.',
    offers: [
      { '@type': 'Offer', name: 'Free', price: '0', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'PulseLog Pro Annual', price: '6.99', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'PulseLog Pro Lifetime', price: '12.99', priceCurrency: 'USD' },
    ],
    aggregateRating: { '@type': 'AggregateRating', ratingValue: app.rating, ratingCount: 2100 },
  },
}
