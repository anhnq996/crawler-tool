import { appBySlug } from '../../components/data'
import BloodPressureChecker from '../../components/tools/BloodPressureChecker'
import type { ToolContent } from '../../templates/ToolPage'

const SLUG = 'blood-pressure-chart'

export const bloodPressureChart: ToolContent = {
  slug: SLUG,
  app: appBySlug('pulselog'),
  seo: {
    title: 'Blood Pressure Chart by Age & Category Checker | PulseLog',
    description:
      'Check which blood pressure category your reading falls into, with a clear chart of adult ranges and what they mean at every age. Free, private, no sign-up.',
    canonical: `https://helpfulbench.com/tools/${SLUG}`,
  },
  breadcrumb: [
    { label: 'Home', href: '/' },
    { label: 'Free Tools', href: '/tools' },
    { label: 'Blood pressure chart', href: `/tools/${SLUG}` },
  ],
  title: 'Blood Pressure Chart by Age & Category Checker',
  intro: 'Enter the two numbers from your monitor to see which category the reading falls into, and how it compares on the chart.',
  Tool: BloodPressureChecker,
  badges: ['Free', 'No sign-up', 'Nothing is saved or sent'],
  cta: {
    title: 'Keep a blood pressure log your doctor can read',
    body: 'PulseLog records readings in seconds, scans your cuff monitor, and creates a doctor-ready PDF. Your data stays on your iPhone.',
    points: ['Free to download', 'Pro $12.99 once', 'No ads'],
  },
  howTo: {
    title: 'How to check your blood pressure category',
    steps: [
      { title: 'Take a reading the right way', body: 'Sit quietly for five minutes with your back supported, feet flat, and the cuff on your bare upper arm at heart level.' },
      { title: 'Enter both numbers', body: 'Type the systolic (top) and diastolic (bottom) numbers in mmHg. Age is optional.' },
      { title: 'Read the category', body: 'The checker highlights the matching row on the chart. If your two numbers fall in different categories, the higher one applies.' },
      { title: 'Look at the pattern, not one number', body: 'Repeat over several days and share the average with your doctor. A single reading is not a diagnosis.' },
    ],
    sections: [
      {
        title: 'Does normal blood pressure change with age?',
        paragraphs: [
          'For adults, the categories on this chart are the same at every age. A reading of 128/76 is “Elevated” whether you are 25 or 75.',
          'Average blood pressure does tend to rise with age, and your doctor may set a personal target based on your age and health. Children and teens are assessed differently, using percentile charts based on age, sex, and height.',
        ],
      },
      {
        title: 'What the numbers mean',
        paragraphs: [
          'Systolic, the top number, is the pressure in your arteries when your heart beats. Diastolic, the bottom number, is the pressure between beats. Both are measured in millimeters of mercury (mmHg).',
        ],
        list: [
          'Normal: below 120 and below 80',
          'Elevated: 120–129 and below 80',
          'High, Stage 1: 130–139 or 80–89',
          'High, Stage 2: 140 or higher, or 90 or higher',
          'Severe: higher than 180 and/or higher than 120',
        ],
      },
    ],
  },
  faq: {
    items: [
      {
        q: 'Can my iPhone measure blood pressure?',
        a: 'No. An iPhone cannot measure blood pressure by itself, and apps that claim to do it through the camera are not accurate. You need a validated upper-arm cuff monitor. Some smartwatches can flag possible high blood pressure patterns, but they do not give you a reading.',
      },
      { q: 'Which number matters more, systolic or diastolic?', a: 'Both matter. The category is set by whichever number is in the higher range.' },
      {
        q: 'Is this chart different for older adults?',
        a: 'The adult categories are the same at every age. Your doctor may recommend a different personal target based on your health and other conditions.',
      },
      { q: 'Do you store my readings?', a: 'No. This page does not save or send anything you enter. Refreshing the page clears it.' },
      {
        q: 'What should I do if my reading is very high?',
        a: 'If it is above 180/120 and you have symptoms such as chest pain, shortness of breath, back pain, numbness, weakness, vision changes, or trouble speaking, call emergency services. Without symptoms, wait five minutes and measure again, and contact your doctor right away if it is still that high.',
      },
    ],
  },
  disclaimer: {
    title: 'Medical disclaimer.',
    body: 'This tool is for general information only and is not medical advice. It does not diagnose any condition. Categories follow the 2017 ACC/AHA adult guideline and may differ from the targets your doctor sets for you. Always talk to a qualified healthcare professional about your readings. In an emergency, call your local emergency number.',
  },
}
