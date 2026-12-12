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

/** Real iPhone 6.9" screenshots of PulseLog synced from app-screenshots/blood-pressure-tracker. */
export function TodayScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/today.png"
      alt="PulseLog Today dashboard showing latest blood pressure reading, 7-day average, morning vs. evening split, and Scan Monitor action"
      priority
    />
  )
}

export function ScanScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/today.png"
      alt="PulseLog quick log and on-device Scan Monitor entry on iPhone"
    />
  )
}

export function TrendsScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/trends.png"
      alt="PulseLog 30-day systolic and diastolic blood pressure trend chart with Pulse Pressure and MAP summary"
    />
  )
}

export function ReportScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/history.png"
      alt="PulseLog History and one-tap printable Doctor PDF Report export screen"
    />
  )
}

export function FamilyScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/settings.png"
      alt="PulseLog Settings with multi-profile management, daily reminders, and Apple Health sync"
    />
  )
}

export function HealthScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/pulselog/paywall.png"
      alt="PulseLog transparent Free vs. Pro feature comparison and pay-once Lifetime pricing"
    />
  )
}
