import { appBySlug } from '../../components/data'
import SubscriptionCalculator from '../../components/tools/SubscriptionCalculator'
import type { ToolContent } from '../../templates/ToolPage'

const SLUG = 'subscription-cost-calculator'

export const subscriptionCostCalculator: ToolContent = {
  slug: SLUG,
  app: appBySlug('kanso'),
  seo: {
    title: 'Subscription Cost Calculator: How Much Do You Really Spend? | Kanso',
    description:
      'Free subscription cost calculator. Add your streaming, apps, and memberships to see your real monthly and yearly total, and which free trials end soon. No sign-up.',
    canonical: `https://helpfulbench.com/tools/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Free Tools', href: '/tools' },
    { label: 'Subscription cost calculator', href: `/tools/${SLUG}` },
  ],
  title: 'Subscription Cost Calculator',
  titleTail: 'how much do you really spend?',
  intro: 'Add each service, its price, and how often it bills. Your monthly and yearly totals update as you type.',
  Tool: SubscriptionCalculator,
  cta: {
    title: 'Get trial alerts on your iPhone',
    body: 'Kanso reminds you before free trials convert and subscriptions renew, so you only pay for what you still use.',
    points: ['Free for 5 active items', 'Pro $14.99 once', 'No bank login'],
  },
  howTo: {
    title: 'How to use the subscription cost calculator',
    steps: [
      { title: 'List every recurring charge', body: 'Check your App Store subscriptions, email receipts, and the last two months of bank or card statements.' },
      { title: 'Enter the price and billing cycle', body: 'Choose weekly, monthly, every 3 months, or yearly. The calculator converts everything to a monthly and yearly figure.' },
      { title: 'Mark free trials', body: 'Turn on “Trial” and add the end date to see which trials convert soon and what they would cost.' },
      { title: 'Decide what to keep', body: 'Sort by your biggest costs, and cancel anything you would not sign up for again today.' },
    ],
    sections: [
      {
        title: 'Why subscription costs are easy to underestimate',
        paragraphs: [
          'Each charge looks small on its own, and they arrive on different days and cycles. A weekly plan, a yearly renewal, and a few monthly apps are hard to add up in your head.',
          'Free trials add to the problem. Many convert to paid automatically unless you cancel before the end date, which is easy to forget.',
        ],
      },
      {
        title: 'How to find subscriptions you have forgotten',
        paragraphs: ['A quick audit usually turns up at least one charge you no longer use.'],
        list: [
          'On iPhone, open Settings, tap your name, then Subscriptions.',
          'Search your email for “receipt”, “renewal”, and “trial”.',
          'Scan two months of card statements for repeating amounts.',
          'Check family or shared plans you may be paying for twice.',
        ],
      },
    ],
  },
  faq: {
    items: [
      { q: 'Is this calculator free?', a: 'Yes. It is free, needs no sign-up, and works entirely in your browser.' },
      { q: 'Do you save what I enter?', a: 'No. Nothing you type is saved or sent anywhere. Refreshing the page clears it.' },
      {
        q: 'How do you calculate the monthly cost of weekly or yearly plans?',
        a: 'Weekly prices are multiplied by 52 and divided by 12. Plans billed every 3 months are divided by 3, and yearly plans by 12. The yearly total is the monthly total times 12.',
      },
      { q: 'Does the calculator include taxes?', a: 'Only if you include them in the price. Enter the amount you are actually charged for the most accurate total.' },
      { q: 'How can I get reminded before a free trial ends?', a: 'Add a calendar reminder a few days before the end date, or use an app like Kanso that reminds you before trials convert and subscriptions renew.' },
    ],
  },
}
