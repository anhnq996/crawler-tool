import { appBySlug } from '../../components/data'
import WhiteNoiseMixer from '../../components/tools/WhiteNoiseMixer'
import type { ToolContent } from '../../templates/ToolPage'

const SLUG = 'white-noise-mixer'

export const whiteNoiseMixer: ToolContent = {
  slug: SLUG,
  app: appBySlug('stillhum'),
  seo: {
    title: 'White, Pink & Brown Noise Generator | StillHum',
    description:
      'Listen to real-time procedural white, pink, brown, and green noise in your browser with a tone warmth filter and sleep timer. Zero ads, zero uploads.',
    canonical: `https://helpfulbench.com/tools/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Free Tools', href: '/tools' },
    { label: 'White noise generator', href: `/tools/${SLUG}` },
  ],
  title: 'White, Pink & Brown Noise Generator',
  titleTail: 'compare sleep noise colors live',
  intro: 'Test real-time white, pink, brown, and green noise right in your browser, adjust tone warmth, and set a fade-out sleep timer.',
  Tool: WhiteNoiseMixer,
  cta: {
    title: 'Blend 50 offline sleep sounds on your iPhone',
    body: 'StillHum combines 12 procedural DSP generators and 38 stereo field recordings with 3-band EQ, S-curve fade timers, and zero ads.',
    points: ['9 core sounds at $0', '50 sounds in Pro ($14.99 once)', '100% offline'],
  },
  howTo: {
    title: 'How to pick the right noise color for sleep or focus',
    steps: [
      { title: 'Switch between White, Pink, Brown, and Green', body: 'Start with Pink or Brown noise for overnight sleep; try White noise if sudden hallway or traffic spikes wake you up.' },
      { title: 'Dial down harsh hiss with Tone Warmth', body: 'Slide Tone Warmth higher to softly roll off treble frequencies so speakers sound calm rather than sharp.' },
      { title: 'Set a sleep timer', body: 'Choose 15, 30, 45, or 60 minutes — or run continuously while you study or work.' },
      { title: 'Keep volume comfortable', body: 'Use the lowest level that masks distracting spikes, especially in a nursery or overnight with headphones.' },
    ],
    sections: [
      {
        title: 'Why noise colors sound different to your ears',
        paragraphs: [
          'White noise distributes equal energy across every frequency (0 dB per octave), which makes high frequencies feel bright and hissy. Pink noise rolls off at -3 dB per octave so each octave carries equal perceived energy, similar to steady rain.',
          'Brown noise drops even faster (-6 dB per octave), emphasizing deep low-frequency rumble like distant thunder or an airplane cabin. Green noise centers around natural mid-range frequencies near 500 Hz.',
        ],
      },
      {
        title: 'Procedural DSP vs short MP3 loops',
        paragraphs: ['Many free sleep apps repeat a 10-second audio clip. Light sleepers often detect the click or repeating rhythm right as they drift off.'],
        list: [
          'Procedural DSP synthesizes every sample mathematically in real time with zero loop seams.',
          'StillHum pairs 12 procedural generators with 38 stereo CC0 field recordings crossfaded over 100ms equal-power buffers.',
          'Everything works offline in Airplane Mode with zero streaming or mid-night ad breaks.',
        ],
      },
    ],
  },
  faq: {
    items: [
      { q: 'Which noise color is best for falling asleep?', a: 'Most adults prefer pink noise or brown noise for sleep because they soften bright high frequencies compared with flat white noise.' },
      { q: 'Does this browser generator work offline once loaded?', a: 'Yes. All four noise colors are synthesized directly inside your browser using the Web Audio API without streaming audio from a server.' },
      { q: 'How is the StillHum iPhone app different from this web tool?', a: 'StillHum adds 38 bundled stereo field recordings (rain, ocean, fire, forest), 6-channel multi-layer mixing, per-channel 3-band RBJ Biquad EQ, Lock Screen background audio, and Home & Lock Screen Widgets.' },
    ],
  },
}
