import { appBySlug, type AppInfo } from '../../components/data'
import type { FaqItem } from '../../components/FaqAccordion'

export type PrivacyDoc = {
  app: AppInfo
  updated: string
  summary: [string, string, string]
  sections: { id: string; title: string; body: string[]; list?: string[] }[]
}

export type SupportDoc = {
  app: AppInfo
  intro: string
  email: string
  groups: { title: string; items: FaqItem[] }[]
}

export const PRIVACY_DOCS: Record<string, PrivacyDoc> = {
  pulselog: {
    app: appBySlug('pulselog'),
    updated: 'December 1, 2026',
    summary: ['No personal data collected', 'No ads or analytics SDKs', 'Readings stay on your iPhone'],
    sections: [
      {
        id: 'data-collection',
        title: '1. Data we collect',
        body: [
          'PulseLog does not require an account, email address, or login. We do not operate servers that store your blood pressure readings, pulse entries, medications, notes, or family profiles.',
          'All readings and profile details are stored locally on your iPhone using Apple SwiftData.',
        ],
      },
      {
        id: 'apple-health',
        title: '2. Apple Health data',
        body: [
          'Apple Health integration is off by default. If you choose to enable two-way sync in Settings, PulseLog reads and writes blood pressure and heart rate samples directly with Apple HealthKit on your device.',
          'Health data is never used for advertising, analytics, or shared with third parties.',
        ],
      },
      {
        id: 'camera-photos',
        title: '3. Camera & photo library (monitor OCR)',
        body: [
          'When you scan a blood pressure monitor display, image processing runs 100% on-device using Apple Vision. Photos of your monitor are processed in memory to read numbers and are never uploaded or retained on external servers.',
        ],
      },
      {
        id: 'purchases',
        title: '4. Purchases & backups',
        body: [
          'In-app purchases (PulseLog Pro Lifetime or Annual) are processed entirely by Apple StoreKit. We never see your payment card details.',
          'If you export a Doctor PDF report, CSV, or JSON backup, the file goes only where you explicitly send it via the iOS Share Sheet.',
        ],
      },
      {
        id: 'medical-note',
        title: '5. Medical companion notice',
        body: [
          'PulseLog is a personal logbook for readings measured with a validated cuff monitor. It does not measure blood pressure with your phone camera and does not provide medical diagnoses.',
        ],
      },
      {
        id: 'contact',
        title: '6. Contact',
        body: ['Questions about privacy? Email support@helpfulbench.com and we will respond within 2 business days.'],
      },
    ],
  },
  closetcraft: {
    app: appBySlug('closetcraft'),
    updated: 'December 1, 2026',
    summary: ['Clothing photos stay on-device', 'No social tracking or ads', 'Offline local backups'],
    sections: [
      {
        id: 'data-collection',
        title: '1. Data we collect',
        body: [
          'ClosetCraft requires zero account creation and collects no personal profile data, analytics events, or ad identifiers.',
          'Your garment catalog, cutout images, outfits, wear calendar, and trip packing lists live locally on your iPhone.',
        ],
      },
      {
        id: 'camera-photos',
        title: '2. Photos & on-device background removal',
        body: [
          'Garment cutout processing runs directly on your iPhone using Apple Vision (VNGenerateForegroundInstanceMaskRequest). Photos are never uploaded to cloud servers or external AI APIs.',
        ],
      },
      {
        id: 'backups',
        title: '3. Automatic local snapshots & exports',
        body: [
          'ClosetCraft maintains rotating local recovery snapshots on-device to prevent accidental data loss. CSV exports and JSON backups are generated locally and saved only where you choose.',
        ],
      },
      {
        id: 'purchases',
        title: '4. Purchases',
        body: [
          'ClosetCraft Pro (Lifetime or Annual) is handled securely through Apple App Store / StoreKit 2 with optional Family Sharing for Lifetime.',
        ],
      },
      {
        id: 'contact',
        title: '5. Contact',
        body: ['Need help with your data or backups? Email support@helpfulbench.com.'],
      },
    ],
  },
  kanso: {
    app: appBySlug('kanso'),
    updated: 'December 1, 2026',
    summary: ['Zero bank logins', 'Zero ads or trackers', 'Receipt scans stay on-device'],
    sections: [
      {
        id: 'data-collection',
        title: '1. Data we collect',
        body: [
          'Kanso never connects to your bank, never asks for card credentials, and never requires an account. Your subscriptions, free trials, prices, and savings history are stored locally on your iPhone.',
        ],
      },
      {
        id: 'receipt-scan',
        title: '2. Receipt & screenshot scanner',
        body: [
          'When you scan an App Store screenshot or receipt, text recognition runs 100% locally on your iPhone using Apple Vision OCR. Receipt images are not uploaded anywhere.',
        ],
      },
      {
        id: 'notifications',
        title: '3. Notifications',
        body: [
          'Trial and renewal alerts are scheduled locally on your device using iOS UserNotifications — no remote push servers receive your subscription list.',
        ],
      },
      {
        id: 'purchases',
        title: '4. Purchases & exports',
        body: [
          'Kanso Pro purchases are processed exclusively by Apple StoreKit. CSV and JSON exports are created on-device when you trigger them.',
        ],
      },
      {
        id: 'contact',
        title: '5. Contact',
        body: ['Questions or privacy requests? Email support@helpfulbench.com.'],
      },
    ],
  },
}

export const SUPPORT_DOCS: Record<string, SupportDoc> = {
  pulselog: {
    app: appBySlug('pulselog'),
    intro: 'Help with monitor scanning, Doctor PDF reports, Apple Health sync, and restoring Pro purchases.',
    email: 'support@helpfulbench.com',
    groups: [
      {
        title: 'Getting started & scanning',
        items: [
          {
            q: 'How do I scan my blood pressure monitor?',
            a: 'Tap "+ Log", switch to "Scan Monitor", and fit the LCD numbers inside the frame in good lighting. Always review the detected SYS, DIA, and Pulse values before tapping Save.',
          },
          {
            q: 'Can PulseLog measure blood pressure with my finger on the camera?',
            a: 'No. No iPhone camera or optical sensor can reliably measure blood pressure. PulseLog logs readings from a physical cuff monitor.',
          },
          {
            q: 'How do I switch language to Vietnamese?',
            a: 'Open Settings inside PulseLog → Language, and switch between System Default, English, and Tiếng Việt immediately without restarting.',
          },
        ],
      },
      {
        title: 'Reports, HealthKit & Purchases',
        items: [
          {
            q: 'How do I create a Doctor PDF report?',
            a: 'Go to the History tab, tap "Create Report" on the Doctor Report card, pick your date range (7D, 30D, 90D, or custom), and share via AirDrop, Email, or Print.',
          },
          {
            q: 'How do I restore my Pro purchase on a new iPhone?',
            a: 'Open Settings → tap "Restore Purchases" while signed in with the same Apple ID used originally. No account or login is needed.',
          },
          {
            q: 'How do I export or back up my readings?',
            a: 'Open Settings → Data & Backup. You can export CSV (last 30 days Free, full history Pro) or create a full JSON backup file.',
          },
        ],
      },
    ],
  },
  closetcraft: {
    app: appBySlug('closetcraft'),
    intro: 'Help with free background removal, outfit canvas, trip packing, and closet backups.',
    email: 'support@helpfulbench.com',
    groups: [
      {
        title: 'Background removal & Closet',
        items: [
          {
            q: 'Why did a garment cutout include part of the background?',
            a: 'Lay the garment flat on a contrasting solid surface (like a white sheet or wood floor) in bright indirect light. You can tap "Use Original" anytime if preferred.',
          },
          {
            q: 'How do I edit an outfit on the Canvas?',
            a: 'Open Outfits, tap an outfit and choose Edit Canvas. Drag to move, pinch to resize or rotate, and use Bring Forward / Send Back to layer pieces.',
          },
        ],
      },
      {
        title: 'Backups & Purchases',
        items: [
          {
            q: 'How do I recover if I deleted something by accident?',
            a: 'Go to Insights → gear icon (Settings) → Restore from Automatic Snapshot to roll back to your previous local snapshot, or import a JSON backup.',
          },
          {
            q: 'How do I restore ClosetCraft Pro?',
            a: 'Open Settings inside the app and tap "Restore Purchases" using the Apple ID that purchased Lifetime or Annual Pro.',
          },
        ],
      },
    ],
  },
  kanso: {
    app: appBySlug('kanso'),
    intro: 'Help with trial reminders, receipt scanning, 1-tap cancel guides, and restoring Pro.',
    email: 'support@helpfulbench.com',
    groups: [
      {
        title: 'Trials & Cancel guides',
        items: [
          {
            q: 'Why did Kanso remind me 24 hours before my trial end date?',
            a: 'Apple App Store and most subscription providers require canceling at least 24 hours ahead of the renewal time so you are not charged.',
          },
          {
            q: 'How do canceled subscriptions affect the 5-item Free limit?',
            a: 'Only active subscriptions and active free trials count toward the 5 free slots. Once you mark an item canceled, its slot frees up immediately.',
          },
        ],
      },
      {
        title: 'Receipt scanning & Purchases',
        items: [
          {
            q: 'How do I scan a receipt or Apple Subscriptions screenshot?',
            a: 'Tap "+", then tap "Scan Receipt / Screenshot" at the top of Quick Add. Choose a photo or take a picture and verify the extracted price, cycle, and date.',
          },
          {
            q: 'How do I restore Kanso Pro?',
            a: 'Open Settings → Restore Purchases while signed into the Apple ID used for your purchase.',
          },
        ],
      },
    ],
  },
}
