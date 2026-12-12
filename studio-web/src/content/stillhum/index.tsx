import { appBySlug } from '../../components/data'
import type { LandingContent } from '../../templates/AppLandingPage'
import {
  EqScreen,
  LibraryScreen,
  MixerScreen,
  PresetsScreen,
  StillHumWidgetsScreen,
  TimerScreen,
} from './screens'

const app = appBySlug('stillhum')

const FAQ = [
  {
    q: 'Does StillHum work 100% offline on flights?',
    a: 'Yes. All 50 sounds — 12 real-time procedural DSP generators and 38 bundled stereo field recordings — live directly inside the app with zero streaming, zero cloud license checks, and zero accounts.',
  },
  {
    q: 'Will StillHum ever play mid-night ads or audio interruptions?',
    a: 'Never. StillHum has zero ads in both the Starter and Pro versions, and handles background playback, phone-call recovery, and headphone-unplug safety pause cleanly.',
  },
  {
    q: 'What is included in Starter vs StillHum Pro?',
    a: 'Starter ($0 forever) includes 9 core sounds, 15-second live Pro previews inside your mix, 4 built-in presets, and smooth S-curve/linear sleep timers with zero ads. StillHum Pro ($14.99 one-time Lifetime with Family Sharing, or $8.99/year with a 7-day free trial) unlocks all 50 sounds, up to 6 simultaneous channels, per-channel 3-band EQ, all 12 presets (including Baby Nursery & Tinnitus Relief), unlimited custom mixes, JSON/CSV backup, and Home & Lock Screen Widgets.',
  },
  {
    q: 'Are there audible loop seams in the rain or ocean tracks?',
    a: 'No. Procedural sounds are synthesized continuously in real time via AVAudioSourceNode, and all 38 CC0/Public Domain field recordings use 100ms equal-power stereo crossfade buffers so transitions stay invisible.',
  },
  {
    q: 'Does StillHum collect audio, microphone, or personal data?',
    a: 'No. StillHum requests zero microphone, camera, or location permissions and runs with zero third-party analytics SDKs.',
  },
]

export const stillhumContent: LandingContent = {
  app,
  seo: {
    title: 'StillHum: Offline White Noise & Sleep Mixer',
    description:
      'Blend 50 offline sleep sounds (12 procedural DSP + 38 stereo recordings) on iPhone. Zero ads, 3-band EQ, smooth fade sleep timer, and $14.99 Lifetime Pro.',
    canonical: 'https://helpfulbench.com/apps/stillhum',
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Apps', href: '/apps' },
    { label: 'StillHum', href: '/apps/stillhum' },
  ],
  hero: {
    title: 'StillHum: Offline White Noise & Sleep Soundscape Mixer',
    subtitle:
      'Combine 12 pure procedural noise generators and 38 bundled stereo field recordings. Zero mid-night ads, zero streaming, and a pay-once Lifetime option.',
    screen: <MixerScreen />,
    trust: ['50 offline sounds', '9 core sounds at $0', 'Lifetime Pro $14.99'],
  },
  pain: {
    eyebrow: 'Why StillHum',
    title: 'Sleep apps should never wake you up',
    intro: 'Built from real listener frustrations with ad-filled and subscription-locked white noise apps.',
    fixLabel: 'With StillHum',
    items: [
      {
        pain: 'Ad-supported sleep apps blast loud pop-ups or stop playing when your screen locks.',
        fix: 'Zero ads in every tier, native background audio, and smooth S-curve fade sleep timers.',
      },
      {
        pain: 'Short looped recordings click or repeat every 10 seconds, keeping light sleepers awake.',
        fix: 'Real-time procedural DSP synthesis plus 100ms equal-power stereo crossfade buffers.',
      },
      {
        pain: 'Big sleep apps demand $50–$70/year subscriptions and an internet connection just to play rain.',
        fix: '100% offline on flights. Start with 9 core sounds at $0, or own all 50 sounds forever for $14.99.',
      },
    ],
  },
  features: {
    eyebrow: 'Features',
    title: '50 hybrid sounds tuned for uninterrupted rest',
    intro: 'Real-time DSP math meets curated field acoustics, all inside one calm nocturnal studio.',
    items: [
      {
        eyebrow: 'Hybrid engine',
        title: '12 procedural DSP + 38 bundled stereo recordings',
        body: 'Synthesize pure White, Voss-McCartney Pink, Brown, Green, Box Fan, and Womb & Heartbeat audio in real time — or layer 38 bundled CC0/Public Domain field recordings completely offline.',
        points: ['9 core sounds unlocked at $0 forever', '15-second live Pro previews directly inside your mix', 'Works in Airplane Mode with zero downloads'],
        screen: <LibraryScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Multi-layer mixer',
        tag: 'Pro',
        title: 'Blend up to 6 simultaneous channels',
        body: 'Combine soft pink noise with distant rain on a roof and a quiet box fan. Save unlimited custom mixes for bedtime, deep focus, travel, or baby naps.',
        points: ['Independent volume sliders per layer', '4 single-layer presets included at $0', '12 curated presets including Baby Nursery & Tinnitus Relief'],
        screen: <MixerScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Acoustic shaping',
        tag: 'Pro',
        title: 'Per-channel 3-band RBJ Biquad EQ',
        body: 'Roll off harsh high frequencies or boost warm lows on every individual layer so your soundscape fits your ears and speaker.',
        points: ['Low, Mid, and High tone sculpting per channel', 'Ideal for sensitive ears and tinnitus masking', 'Zero latency native Apple AVAudioEngine processing'],
        screen: <EqScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Sleep reliability',
        title: 'Smooth fade timers & interruption safety',
        body: 'Drift off with gentle S-curve or linear fade-in and fade-out envelopes. StillHum recovers automatically after phone calls and pauses safely if headphones unplug.',
        points: ['Full sleep timer & fade curves included at $0', 'Lock Screen Now Playing & remote controls', 'Sleep session history log on-device'],
        screen: <TimerScreen />,
        darkScreen: true,
      },
      {
        eyebrow: 'Quick access',
        tag: 'Pro',
        title: 'Home & Lock Screen Widgets + open backups',
        body: 'Launch your favorite bedtime mix from your Home or Lock Screen in one tap, and back up your custom mixes anytime via portable JSON/CSV.',
        points: ['Small & Medium Home widgets', 'Lock Screen circular & rectangular controls', 'Available in 23 languages with zero account required'],
        screen: <StillHumWidgetsScreen />,
        darkScreen: true,
      },
    ],
  },
  screenshots: {
    eyebrow: 'Screenshots',
    title: 'Inside StillHum',
    intro: 'Dark, eye-friendly screens designed for bedside use without glare.',
    items: [
      { title: 'Mixer', caption: 'Layer up to 6 sounds with live waveform feedback.', screen: <MixerScreen />, dark: true },
      { title: '50 Sounds', caption: '12 pure DSP generators and 38 offline field recordings.', screen: <LibraryScreen />, dark: true },
      { title: '3-Band EQ', caption: 'Warm up harsh hiss per channel in real time.', screen: <EqScreen />, dark: true },
      { title: 'Sleep Timer', caption: 'Smooth S-curve fade-out and call recovery.', screen: <TimerScreen />, dark: true },
      { title: 'Presets', caption: '12 presets for deep sleep, focus, baby, and tinnitus.', screen: <PresetsScreen />, dark: true },
      { title: 'Widgets', caption: 'Start your bedtime mix from the Lock Screen.', screen: <StillHumWidgetsScreen />, dark: true },
    ],
  },
  pricing: {
    eyebrow: 'Pricing',
    title: 'Calm sleep without a $70/year subscription',
    intro: 'Start with 9 core offline sounds and sleep timers at $0. Try Pro free for 7 days ($8.99/yr) or unlock Lifetime once for $14.99.',
    plans: [
      {
        name: 'Free',
        price: '$0',
        cadence: 'forever',
        description: 'Everything you need for calm, ad-free nightly sleep.',
        features: [
          '9 core sounds (White, Pink, Brown, Green, Rain, Ocean & more)',
          '15-second live previews of all 41 Pro sounds',
          '4 built-in presets & smooth fade-in/fade-out sleep timer',
          '100% offline background audio playback',
          'Zero ads, zero hardware permissions, zero tracking',
        ],
        ctaNote: 'Open and press play — no sign-up required.',
      },
      {
        name: 'Annual Pro',
        price: '$8.99',
        cadence: 'per year',
        description: '7 days free, then $8.99/year — cancel anytime.',
        featuresLabel: 'Everything in Free, plus:',
        tag: '7-Day Free Trial',
        features: [
          'All 50 offline sounds (12 pure DSP + 38 CC0 stereo recordings)',
          'Mix up to 6 simultaneous sound channels',
          'Per-channel 3-band RBJ Biquad EQ & 5 EQ presets',
          'All 12 presets (Baby Nursery & Tinnitus) + unlimited custom mixes',
          'JSON/CSV backup & Home/Lock Screen Widgets',
        ],
        ctaNote: 'Includes 7-day free trial · cancel anytime in Apple Account Settings.',
      },
      {
        name: 'Lifetime Pro',
        price: '$14.99',
        cadence: 'one time, lifetime',
        description: 'The complete 50-sound offline studio you own for good.',
        featuresLabel: 'Everything in Annual Pro, forever:',
        features: [
          'Pay once — zero recurring subscriptions ever',
          'Apple Family Sharing included (up to 6 family members)',
          'All 50 offline sounds bundled right inside the app',
          '6-layer mixer, 3-band EQ & unlimited saved mixes',
          'Portable JSON/CSV backup & Home/Lock Screen Widgets',
        ],
        highlight: true,
        tag: 'Best Value',
        ctaNote: 'One-time purchase with Family Sharing included.',
      },
    ],
    comparison: {
      title: 'Free vs. StillHum Pro',
      freeLabel: 'Free',
      proLabel: 'Pro',
      rows: [
        { feature: 'Zero Ads & 100% Offline', free: '✓', pro: '✓' },
        { feature: 'Full Smooth Fade Sleep Timer', free: '✓', pro: '✓' },
        { feature: 'Sound Library', free: '9 sounds', pro: 'All 50' },
        { feature: '15s Live Preview for Pro Sounds', free: '✓', pro: '✓' },
        { feature: 'Simultaneous Mixed Layers', free: '1 layer', pro: 'Up to 6' },
        { feature: '3-Band Biquad EQ & 5 EQ Presets', free: '—', pro: '✓' },
        { feature: 'All Presets, Custom Mixes & Backup', free: '4 presets', pro: 'Unlimited' },
        { feature: 'Home & Lock Screen Widgets', free: '—', pro: '✓' },
      ],
    },
    note: 'StillHum Pro Lifetime ($14.99) includes Family Sharing. Annual Pro ($8.99/yr) starts with a 7-day free trial and can be canceled anytime.',
  },
  compare: {
    eyebrow: 'Compare',
    title: 'StillHum vs subscription sleep apps',
    intro: 'Why we skipped accounts, streaming DRM, mid-night ads, and $70/year renewals.',
    caption: 'StillHum compared with typical subscription and ad-supported white noise apps',
    link: { label: 'Read the full comparison', href: '/compare/stillhum-vs-subscription-white-noise-apps' },
    columns: [
      { name: 'StillHum', highlight: true },
      { name: 'Subscription sleep apps', note: 'e.g. Calm, BetterSleep' },
    ],
    rows: [
      { label: 'Works 100% offline', cells: [{ mark: 'yes', text: 'All 50 sounds bundled' }, { mark: 'partial', text: 'Requires downloads or login' }] },
      { label: 'Ads or audio interruptions', cells: [{ mark: 'yes', text: 'None, ever' }, { mark: 'no', text: 'Ads in free tiers / upsells' }] },
      { label: 'Account required', cells: [{ mark: 'yes', text: 'No account' }, { mark: 'no', text: 'Usually required' }] },
      { label: 'Price', cells: ['$0 starter, $14.99 once ($8.99/yr)', '$40–$70 per year'] },
    ],
  },
  faq: {
    title: 'StillHum questions, answered',
    intro: 'Straight answers about offline audio, DSP synthesis, and pricing.',
    items: FAQ,
  },
  cta: {
    title: 'Sleep through the night with zero ads',
    body: 'Start with 9 offline sounds at $0, audition Pro sounds live for 15 seconds, or unlock all 50 sounds once for $14.99.',
    secondary: { label: 'See pricing', href: '#pricing' },
  },
  schema: {
    '@context': 'https://schema.org',
    '@type': 'SoftwareApplication',
    name: 'StillHum',
    operatingSystem: 'iOS 17+',
    applicationCategory: 'HealthApplication',
    description: '100% offline hybrid white noise and sleep soundscape mixer for iPhone with 50 sounds, 3-band EQ, and pay-once Lifetime Pro.',
    offers: [
      { '@type': 'Offer', name: 'Free', price: '0', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'StillHum Pro Annual', price: '8.99', priceCurrency: 'USD' },
      { '@type': 'Offer', name: 'StillHum Pro Lifetime', price: '14.99', priceCurrency: 'USD' },
    ],
    aggregateRating: { '@type': 'AggregateRating', ratingValue: app.rating, ratingCount: 920 },
  },
}
