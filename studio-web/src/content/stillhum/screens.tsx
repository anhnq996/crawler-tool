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

/** Real iPhone 6.9" screenshots of StillHum synced from app-screenshots/white-noise. */
export function MixerScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/mixer.png"
      alt="StillHum nocturnal mixer showing 50 offline sounds (12 DSP + 38 real recordings), active channels, and EQ button"
      priority
    />
  )
}

export function LibraryScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/paywall.png"
      alt="StillHum Free vs. Pro overview showing 9 core free sounds, all 50 offline sounds, and 15-second live Pro previews"
    />
  )
}

export function EqScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/mixer.png"
      alt="StillHum active sound channel with per-channel 3-band EQ control and offline sound library"
    />
  )
}

export function TimerScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/timer.png"
      alt="StillHum Sleep Timer with custom duration and smooth fade-in and fade-out envelope sliders"
    />
  )
}

export function PresetsScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/presets.png"
      alt="StillHum Soundscape Presets including Sleep, Baby & Nursery, and Tinnitus Relief multi-layer mixes"
    />
  )
}

export function StillHumWidgetsScreen() {
  return (
    <ScreenImg
      src="/app-screenshots/stillhum/settings.png"
      alt="StillHum Settings showing Free Plan, Mix With Other Audio, Dim Nightstand Orb, and Smooth S-Curve fade"
    />
  )
}
