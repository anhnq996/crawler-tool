import { appBySlug } from '../../components/data'
import CostPerWearCalculator from '../../components/tools/CostPerWearCalculator'
import type { ToolContent } from '../../templates/ToolPage'

const SLUG = 'cost-per-wear-calculator'

export const costPerWearCalculator: ToolContent = {
  slug: SLUG,
  app: appBySlug('closetcraft'),
  seo: {
    title: 'Cost Per Wear Calculator: Is It Worth It? | ClosetCraft',
    description:
      'Free cost per wear calculator. Enter what you paid, how often you wear it, and how long you will keep it to see the real cost of each piece. Compare items side by side.',
    canonical: `https://helpfulbench.com/tools/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Free Tools', href: '/tools' },
    { label: 'Cost per wear calculator', href: `/tools/${SLUG}` },
  ],
  title: 'Cost Per Wear Calculator',
  titleTail: 'what does each piece really cost?',
  intro: 'Enter the price, how often you wear it, and how long you expect to keep it. Add more items to compare them.',
  Tool: CostPerWearCalculator,
  cta: {
    title: 'See cost per wear for your whole closet',
    body: 'ClosetCraft tracks what you wear and plans outfits from clothes you already own, so you get more from every piece.',
    points: ['Free up to 60 items', 'Pro $19.99 once', 'No ads'],
  },
  howTo: {
    title: 'How to calculate cost per wear',
    steps: [
      { title: 'Enter the price you paid', body: 'Use the actual amount, including any alterations if you want a fuller picture.' },
      { title: 'Estimate how often you wear it', body: 'Think in a typical month. A seasonal coat might average 4 to 8 wears a month across the year.' },
      { title: 'Choose how many years you will keep it', body: 'Be realistic. Well-made basics often last several years; trend pieces may not.' },
      { title: 'Compare pieces', body: 'Add more items to see which ones give you the best value, and which need more outfits.' },
    ],
    sections: [
      {
        title: 'The cost per wear formula',
        paragraphs: [
          'Cost per wear is the price divided by the number of times you wear something. This calculator estimates total wears as wears per month × 12 × years kept.',
          'For example, a $180 coat worn 8 times a month for 4 years is worn about 384 times, or roughly $0.47 per wear. A $40 top worn once a month for a year costs about $3.33 per wear.',
        ],
      },
      {
        title: 'How to lower your cost per wear',
        paragraphs: ['The cheapest piece is often the one you already own and wear often.'],
        list: [
          'Build new outfits around pieces you rarely wear.',
          'Care for clothes so they last longer: wash cool, air dry, repair early.',
          'Before buying, ask how many times you will realistically wear it.',
          'Choose versatile colors and cuts that pair with what you have.',
        ],
      },
    ],
  },
  faq: {
    items: [
      { q: 'What is a good cost per wear?', a: 'It depends on your budget and the item. Comparing pieces in your own closet is more useful than a fixed number.' },
      { q: 'Should I include cleaning and repairs?', a: 'You can. Add those costs to the price for a more complete figure. The calculator uses whatever price you enter.' },
      { q: 'Is a more expensive item always better value?', a: 'No. It is better value only if you wear it enough. Use the comparison to see how many wears an item needs to match another.' },
      { q: 'Do you save my items?', a: 'No. Nothing is saved or sent. Refreshing the page clears your list.' },
      { q: 'How can I track wears automatically?', a: 'Apps like ClosetCraft let you log outfits as you wear them, so cost per wear updates over time.' },
    ],
  },
}
