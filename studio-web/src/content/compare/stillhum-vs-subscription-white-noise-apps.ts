import { appBySlug } from '../../components/data'
import { comparisonTitle, type ComparisonContent } from '../../templates/ComparisonPage'

const app = appBySlug('stillhum')
const SLUG = 'stillhum-vs-subscription-white-noise-apps'

export const stillhumVsSubscriptionWhiteNoiseApps: ComparisonContent = {
  app,
  competitors: [
    { name: 'Subscription Sleep Apps', monogram: 'SS', maker: 'e.g. Calm, BetterSleep' },
    { name: 'Ad-Supported Noise Apps', monogram: 'AN', maker: 'Banner & pop-up white noise' },
  ],
  seo: {
    title: 'StillHum vs Subscription White Noise Apps (2026)',
    description:
      'Compare StillHum with subscription and ad-supported white noise apps: offline playback, loop seams, 3-band EQ, zero ads, and pay-once Lifetime pricing.',
    canonical: `https://helpfulbench.com/compare/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Compare', href: '/compare' },
    { label: 'StillHum vs. subscription sleep apps', href: `/compare/${SLUG}` },
  ],
  hero: {
    eyebrow: 'Comparison',
    title: comparisonTitle(['Subscription & Ad-Filled Sleep Apps'], 2026),
    intro:
      'Most white noise apps either interrupt your sleep with loud ads or lock basic rain and fan sounds behind $50–$70/year accounts. Here is how StillHum compares.',
    byline: 'By the HelpfulBench team. We make StillHum.',
    updated: { iso: '2026-12-11', label: 'December 11, 2026' },
  },
  verdict: {
    summary:
      'Choose StillHum if you want a 100% offline, zero-ad hybrid white noise mixer with 50 bundled sounds (12 pure DSP + 38 stereo recordings), per-channel 3-band EQ, and a $14.99 Lifetime option. Choose Calm or BetterSleep if you primarily want celebrity bedtime stories, guided meditations, or daily voice coaching.',
    picks: [
      { label: 'Choose StillHum if', body: 'you want pure offline soundscapes, zero ads, 3-band EQ, and pay-once ownership.', primary: true },
      { label: 'Choose Subscription Sleep Apps if', body: 'you want narrated sleep stories, guided meditations, and video content.' },
      { label: 'Avoid Ad-Supported Noise Apps if', body: 'sudden banner audio or mid-night pop-ups wake you or your baby.' },
    ],
  },
  table: {
    title: 'StillHum vs subscription and ad-supported noise apps',
    caption: 'Feature, offline reliability, and pricing comparison for iPhone white noise apps',
    columns: [
      { name: 'StillHum', note: 'HelpfulBench', highlight: true },
      { name: 'Subscription Sleep Apps', note: 'e.g. Calm, BetterSleep' },
      { name: 'Ad-Supported Noise Apps', note: 'Free with ads' },
    ],
    rows: [
      { label: 'Works 100% offline', cells: [{ mark: 'yes', text: 'All 50 sounds bundled' }, { mark: 'partial', text: 'Selective downloads, login check' }, { mark: 'no', text: 'Needs network for ads' }] },
      { label: 'Mid-night ads / pop-ups', cells: [{ mark: 'yes', text: 'Zero ads, ever' }, { mark: 'partial', text: 'Upgrade prompts' }, { mark: 'no', text: 'Banners & loud interstitials' }] },
      { label: 'Audio engine', cells: [{ mark: 'yes', text: '12 real-time DSP + 38 CC0 stereo' }, { mark: 'partial', text: 'Streamed loops & voice tracks' }, { mark: 'partial', text: 'Short MP3 loops' }] },
      { label: 'Per-channel 3-band EQ', cells: [{ mark: 'yes', text: 'RBJ Biquad EQ (Pro)' }, { mark: 'no', text: 'Rare' }, { mark: 'no', text: 'None' }] },
      { label: 'Pro sound previews', cells: [{ mark: 'yes', text: '15s live preview inside mix' }, { mark: 'partial', text: 'Trial requires card' }, { mark: 'no', text: 'Locked or ad-gated' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Required' }, { mark: 'partial', text: 'Tracking IDs common' }] },
      { label: 'Price', cells: ['$0 (9 sounds), $14.99 once ($8.99/yr)', '$40–$70 per year', 'Ads or $4–$10/mo'] },
    ],
    footnote: 'Comparisons reflect typical App Store sleep and white noise apps reviewed in December 2026.',
  },
  whoShouldSwitch: {
    title: 'Who should switch to StillHum',
    intro: 'StillHum is focused strictly on acoustic quality, offline reliability, and zero distractions.',
    switchTitle: 'StillHum fits best if you…',
    switchItems: [
      'fly often or sleep in Airplane Mode and need 100% offline audio',
      'notice audible loop clicks in short MP3 rain tracks',
      'want per-channel EQ to tame high-frequency hiss for tinnitus or baby sleep',
      'prefer owning your sleep sound machine once for $14.99 instead of paying $70/year',
    ],
    stayTitle: 'You may prefer another app if you…',
    stayItems: [
      { text: 'fall asleep to narrated bedtime stories or guided mindfulness sessions', who: 'Calm / Headspace' },
      { text: 'want sleep-stage tracking from an Apple Watch or bedside radar', who: 'Sleep Tracker App' },
      { text: 'prefer a physical fan or mechanical white noise machine', who: 'Hardware Machine' },
    ],
  },
  prosCons: {
    title: 'Pros and cons',
    entries: [
      {
        app,
        bestFor: 'Pure offline soundscapes with zero ads and pay-once Pro',
        pros: ['9 core sounds + 15s live Pro previews + sleep timer at $0', 'All 50 sounds (12 DSP + 38 CC0 stereo) bundled offline', '6-channel mixer + per-channel 3-band EQ + 12 curated presets', '$14.99 Lifetime Pro (Family Sharing) or $8.99/yr with 7-day trial'],
        cons: ['No narrated sleep stories or guided meditations', 'iPhone & iPad (iOS 17+) only'],
      },
      {
        competitor: { name: 'Subscription Sleep Apps', monogram: 'SS', maker: 'Calm / BetterSleep category' },
        bestFor: 'Guided meditations and narrated sleep stories',
        pros: ['Large library of spoken stories and meditation courses', 'Cross-platform accounts'],
        cons: ['Expensive $40–$70/year recurring subscriptions', 'Account login and cloud streaming required'],
      },
    ],
  },
  migration: {
    title: 'How to set up your bedtime mix in StillHum',
    intro: 'No account creation needed — your first custom mix takes under 30 seconds.',
    steps: [
      {
        title: 'Pick a base noise color or field recording',
        body: 'Start with Voss-McCartney Pink Noise, Brown Noise, Rain, or Box Fan from the 9 starter sounds — or audition any of the 50 sounds live for 15 seconds.',
      },
      {
        title: 'Dial in warmth and volume',
        body: 'In StillHum Pro, layer up to 6 sounds and use the 3-band Tone EQ to soften sharp treble for sensitive ears or nurseries.',
      },
      {
        title: 'Set your S-curve sleep timer & widget',
        body: 'Choose a gentle fade-out timer and add the Lock Screen widget so bedtime playback is always one tap away.',
      },
    ],
  },
  methodology: {
    reviewed: 'December 11, 2026',
    method:
      'We compared popular App Store white noise and sleep apps on offline Airplane Mode playback, ad interruptions, loop seam quality, EQ controls, privacy labels, and annual vs lifetime pricing.',
    disclosure: 'HelpfulBench builds StillHum. We note clearly where story-led apps like Calm remain a better choice.',
    sources: [
      { label: 'American Academy of Pediatrics: Safe Nursery Sound Levels', href: 'https://publications.aap.org' },
      { label: 'StillHum Privacy Policy', href: '/apps/stillhum/privacy' },
    ],
    corrections: { label: 'Send us a correction', href: '/contact' },
  },
  faq: {
    title: 'Frequently asked questions',
    items: [
      {
        q: 'Does StillHum work on flights in Airplane Mode?',
        a: 'Yes. All 50 sounds (12 procedural DSP + 38 stereo field recordings) are bundled inside the app with zero network or license checks.',
      },
      {
        q: 'Why does StillHum combine procedural DSP with field recordings?',
        a: 'Procedural DSP gives infinitely seamless mathematical White, Pink, Brown, Green, Fan, and Womb audio with zero loop patterns, while 38 CC0 stereo recordings add authentic natural rain, ocean, forest, and fireplace texture.',
      },
      {
        q: 'How much does StillHum Pro cost?',
        a: 'StillHum Pro is $14.99 once for Lifetime ownership (with Apple Family Sharing), or $8.99/year with a 7-day free trial.',
      },
    ],
  },
  cta: {
    title: 'Own your offline sleep sound machine',
    body: 'Start with 9 core sounds and smooth fade timers at $0. Unlock all 50 sounds, 6-layer mixing, and 3-band EQ once for $14.99.',
    secondary: { label: 'Learn about StillHum', href: '/apps/stillhum' },
  },
  trademarkNote:
    'Calm, BetterSleep, and Headspace are trademarks of their respective owners. HelpfulBench is not affiliated with or endorsed by them.',
}
