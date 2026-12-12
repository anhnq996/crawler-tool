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
    a: 'Yes. Unlimited manual logging, Today view, AHA/ACC categorization, 30-day trend charts, Home & Lock Screen Widgets, 30-day CSV export, and 1 complimentary monitor scan stay free forever with zero ads. PulseLog Pro ($12.99 one-time Lifetime with Family Sharing, or $6.99/year) unlocks printable Doctor PDF reports, unlimited monitor OCR scanning, two-way Apple Health sync, Family Profiles, full history, and JSON backup/restore.',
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
    title: 'PulseLog: Blood Pressure & Heart Diary for iPhone',
    subtitle: 'Log readings in seconds, check AHA/ACC ranges, scan your cuff monitor on-device, and export Doctor PDFs. Zero ads, zero account.',
    screen: <TodayScreen />,
    trust: ['Unlimited free logging', 'Annual $6.99/yr · Lifetime $12.99', 'Data stays on your iPhone'],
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
        fix: 'No ads, ever. Core logging stays free forever, or unlock Pro once for $12.99 ($6.99/yr).',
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
        tag: 'Pro',
        title: 'Apple Health two-way sync',
        body: 'Optionally read and write blood pressure and heart rate with Apple Health, so readings from other apps and devices stay organized in one private place.',
        points: ['Off until you enable it', 'Choose what to read and write', 'Home & Lock Screen Widgets included at $0'],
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
    title: 'Transparent pricing. Free forever or Pro.',
    intro: 'Start with unlimited manual logging and 30-day charts at $0. Unlock Doctor PDFs, unlimited OCR, Apple Health sync & Family Profiles annually ($6.99/yr) or once forever ($12.99).',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Everything you need to keep a calm, ad-free daily BP log.',
        features: [
          'Unlimited manual readings',
          'AHA/ACC classification & 30-day charts',
          'Home & Lock Screen Widgets',
          '1 complimentary BP Monitor Camera OCR scan',
          '30-day CSV export · zero ads, zero account',
        ],
        ctaNote: 'Open and start logging immediately.',
      },
      {
        name: 'Annual Pro',
        price: '$6.99',
        cadence: 'per year',
        description: 'All Pro tools billed annually — cancel anytime.',
        featuresLabel: 'Everything in Free, plus:',
        features: [
          'Printable multi-page Doctor PDF reports',
          'Unlimited BP Monitor Camera OCR scanning',
          'Two-way Apple Health sync',
          'Multi-Profile tracking (Self, Mom, Dad)',
          'Full history & JSON Backup / Restore',
        ],
        ctaNote: 'Auto-renews annually · cancel anytime in Apple ID Settings.',
      },
      {
        name: 'Lifetime Pro',
        price: '$12.99',
        cadence: 'one time, lifetime',
        description: 'Pay once and keep every Pro feature permanently.',
        featuresLabel: 'Everything in Annual Pro, forever:',
        features: [
          'One-time payment — zero recurring charges',
          'Apple Family Sharing included (up to 6 members)',
          'Doctor PDF reports & unlimited Camera OCR',
          'Apple Health sync & Multi-Profile support',
          'Full unlimited history & portable JSON backup',
        ],
        highlight: true,
        tag: 'Best Value',
        ctaNote: 'Pay once. Family Sharing included on iOS.',
      },
    ],
    comparison: {
      title: 'Free vs. PulseLog Pro',
      freeLabel: 'Free',
      proLabel: 'Pro',
      rows: [
        { feature: 'Unlimited manual logging', free: '✓', pro: '✓' },
        { feature: 'AHA/ACC classification & 30-day trends', free: '✓', pro: '✓' },
        { feature: 'Home & Lock Screen Widgets', free: '✓', pro: '✓' },
        { feature: 'BP Monitor Camera OCR scans', free: '1 scan', pro: 'Unlimited' },
        { feature: 'Printable Doctor PDF Report', free: '—', pro: '✓' },
        { feature: 'Apple Health two-way sync', free: '—', pro: '✓' },
        { feature: 'Multi-Profile (Self, Mom, Dad)', free: '1 profile', pro: 'Unlimited' },
        { feature: 'Full history & JSON Backup / Restore', free: '30 days', pro: '✓' },
      ],
    },
    note: 'PulseLog Pro Lifetime ($12.99) includes Apple Family Sharing. Annual Pro ($6.99/yr) is also available and cancels anytime in Apple Account Settings.',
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
      { label: 'Price', cells: ['$0 free, $6.99/yr or $12.99 once', '$3–10 per month'] },
    ],
  },
  faq: {
    title: 'PulseLog questions, answered',
    intro: 'Honest answers about what PulseLog can and cannot do.',
    items: FAQ,
  },
  cta: {
    title: 'Start your blood pressure log today',
    body: 'Free to download with unlimited manual entries. Upgrade to Pro for $6.99/yr or pay once for $12.99.',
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
