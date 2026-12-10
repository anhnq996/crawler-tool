import { appBySlug } from '../../components/data'
import FreeTrialCalculator from '../../components/tools/FreeTrialCalculator'
import type { ToolContent } from '../../templates/ToolPage'

const SLUG = 'free-trial-end-date'

export const freeTrialEndDate: ToolContent = {
  slug: SLUG,
  app: appBySlug('kanso'),
  seo: {
    title: 'Free Trial End-Date Calculator: When Should You Cancel? | Kanso',
    description:
      'Find the exact date a 3-day, 7-day, 14-day, or 1-month free trial converts to a paid plan, plus the safe deadline to cancel on Apple App Store or Google Play.',
    canonical: `https://helpfulbench.com/tools/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Free Tools', href: '/tools' },
    { label: 'Free trial end-date calculator', href: `/tools/${SLUG}` },
  ],
  title: 'Free Trial End-Date Calculator',
  titleTail: 'find the exact day to cancel',
  intro: 'Enter when you started a trial and its length. See the conversion date, the safe cancel-by date, and download a calendar reminder.',
  Tool: FreeTrialCalculator,
  cta: {
    title: 'Get reminded 3 days, 24h, and 2h before a trial charges you',
    body: 'Kanso watches every free trial on your iPhone and opens the official cancel page in one tap. No bank login, no account.',
    points: ['Free for 5 active items', 'Pro $14.99 once', '100% on-device'],
  },
  howTo: {
    title: 'How to avoid getting billed when a free trial ends',
    steps: [
      { title: 'Pick the start date and length', body: 'Use the exact day you tapped Start Free Trial — including 3-day and 7-day trials common in iPhone apps.' },
      { title: 'Check the 24-hour store buffer', body: 'Apple App Store and Google Play require canceling at least 24 hours before the renewal timestamp.' },
      { title: 'Set a reminder one day earlier', body: 'Download the .ics calendar file right above, or track trials automatically inside Kanso.' },
      { title: 'Cancel directly in store settings', body: 'On iPhone, open Settings, tap your name, then Subscriptions — deleting an app icon does not cancel a trial.' },
    ],
    sections: [
      {
        title: 'Why deleting an app does not cancel its free trial',
        paragraphs: [
          'App subscriptions and trials are managed by your Apple ID or Google account, not by the app binary on your Home Screen. Removing the app leaves billing active.',
          'Once you cancel a trial through iOS Subscriptions, most apps let you keep using the trial features until the original end date without charging your card.',
        ],
      },
      {
        title: 'The 24-hour renewal rule explained',
        paragraphs: ['Store billing systems queue renewal charges up to 24 hours ahead of the timestamp when you subscribed.'],
        list: [
          'For a 7-day trial started Monday morning, cancel by Sunday morning at the latest.',
          'For a 3-day trial, decide on day 2 so timezone differences never catch you.',
          'For 1-month trials started on the 31st, shorter months end on the 28th or 30th.',
        ],
      },
    ],
  },
  faq: {
    items: [
      { q: 'Does deleting an app cancel the free trial?', a: 'No. You must cancel inside iPhone Settings → your name → Subscriptions, Google Play Subscriptions, or the service website.' },
      { q: 'Why does the calculator tell me to cancel a day early?', a: 'Apple and Google billing rules state you must cancel at least 24 hours before the end of the trial period to guarantee you are not charged.' },
      { q: 'If I cancel right away, do I lose access immediately?', a: 'On the Apple App Store and Google Play, you almost always keep trial access until the trial end date. A small number of direct websites end access immediately, so check the cancel confirmation screen.' },
      { q: 'Do you save the trial dates I enter here?', a: 'No. Everything runs in your browser and nothing is sent to a server.' },
    ],
  },
}
