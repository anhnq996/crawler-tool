type ScreenImgProps = {
  src: string
  alt: string
  priority?: boolean
}

function ScreenImg({ src, alt, priority = false }: ScreenImgProps) {
  return (
    <img
      src={src}
      alt={alt}
      width={660}
      height={1434}
      loading={priority ? 'eager' : 'lazy'}
      decoding="async"
      className="block h-full w-full object-cover object-top"
    />
  )
}

/** Real iPhone 6.9" screenshots of SubWard synced from app-screenshots/subward. */
export function RadarScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/radar.png"
      alt="SubWard Radar screen showing monthly spend, cumulative savings, and urgent free-trial cancellation deadlines"
      priority
    />
  )
}

export function ScanReceiptScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/scanner.png"
      alt="SubWard on-device Apple Vision Smart Scan for receipts and iOS Subscriptions screenshots"
    />
  )
}

export function CancelGuideScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/cancel-guide.png"
      alt="SubWard Honest Cancel Guide routing directly to Apple Subscriptions with a step-by-step checklist"
    />
  )
}

export function CalendarScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/calendar.png"
      alt="SubWard visual monthly billing calendar separating trials, renewals, and canceled plans"
    />
  )
}

export function SubWardInsightsScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/insights.png"
      alt="SubWard Spending Insights with projected yearly savings, category breakdown, and commitment split"
    />
  )
}

export function WidgetsScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/subward/settings.png"
      alt="SubWard Settings showing privacy-first local storage, currency, reminders, and export options"
    />
  )
}
