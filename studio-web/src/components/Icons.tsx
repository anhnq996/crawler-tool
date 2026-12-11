import type { SVGProps } from 'react'

type P = SVGProps<SVGSVGElement>

const base = (props: P) => ({
  width: 20,
  height: 20,
  viewBox: '0 0 24 24',
  fill: 'none',
  stroke: 'currentColor',
  strokeWidth: 1.75,
  strokeLinecap: 'round' as const,
  strokeLinejoin: 'round' as const,
  'aria-hidden': true,
  ...props,
})

export const CheckIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M5 12.5l4.5 4.5L19 7.5" />
  </svg>
)
export const XIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M6.5 6.5l11 11M17.5 6.5l-11 11" />
  </svg>
)
export const MinusIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M6 12h12" />
  </svg>
)
export const PlusIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M12 5v14M5 12h14" />
  </svg>
)
export const ChevronRightIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M9.5 6l6 6-6 6" />
  </svg>
)
export const ArrowRightIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M5 12h14M13 6l6 6-6 6" />
  </svg>
)
export const MenuIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M4 8h16M4 16h16" />
  </svg>
)
export const NoAdsIcon = (p: P) => (
  <svg {...base(p)}>
    <rect x="3.5" y="5.5" width="17" height="13" rx="3" />
    <path d="M4 4l16 16" />
  </svg>
)
export const NoAccountIcon = (p: P) => (
  <svg {...base(p)}>
    <circle cx="12" cy="8.5" r="3.5" />
    <path d="M5 19.5c1.2-3.2 3.8-5 7-5s5.8 1.8 7 5" />
  </svg>
)
export const DeviceIcon = (p: P) => (
  <svg {...base(p)}>
    <rect x="6.5" y="2.5" width="11" height="19" rx="2.75" />
    <path d="M10.5 18.5h3" />
    <path d="M10 10.5l1.5 1.5 2.75-3" />
  </svg>
)
export const TagIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M3.5 12.2V4.5a1 1 0 011-1h7.7a1 1 0 01.7.3l7.6 7.6a1 1 0 010 1.4l-7.7 7.7a1 1 0 01-1.4 0l-7.6-7.6a1 1 0 01-.3-.7z" />
    <circle cx="8" cy="8" r="1.4" />
  </svg>
)
export const AppleLogo = (p: P) => (
  <svg width={20} height={20} viewBox="0 0 24 24" fill="currentColor" aria-hidden {...p}>
    <path d="M16.37 12.6c-.02-2.2 1.8-3.26 1.88-3.31-1.03-1.5-2.62-1.7-3.18-1.73-1.35-.14-2.64.8-3.33.8-.69 0-1.74-.78-2.87-.76-1.47.02-2.83.86-3.59 2.18-1.53 2.66-.39 6.59 1.1 8.75.73 1.05 1.6 2.24 2.73 2.2 1.1-.05 1.51-.71 2.84-.71 1.32 0 1.7.71 2.86.69 1.18-.02 1.93-1.07 2.65-2.13.84-1.22 1.18-2.4 1.2-2.47-.03-.01-2.3-.88-2.32-3.5zM14.2 6.13c.6-.73 1.01-1.75.9-2.76-.87.04-1.92.58-2.54 1.31-.56.64-1.05 1.68-.92 2.67.97.08 1.96-.49 2.56-1.22z" />
  </svg>
)

export const ShieldIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M12 3l7.5 3v5.5c0 4.6-3.2 8.3-7.5 9.5-4.3-1.2-7.5-4.9-7.5-9.5V6L12 3z" />
    <path d="M9 12l2.2 2.2L15.5 10" />
  </svg>
)
export const TargetIcon = (p: P) => (
  <svg {...base(p)}>
    <circle cx="12" cy="12" r="8.5" />
    <circle cx="12" cy="12" r="4.5" />
    <circle cx="12" cy="12" r="0.8" fill="currentColor" />
  </svg>
)
export const ChartIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M4 4.5v15h16" />
    <path d="M7.5 15l3.5-4 3 2.5 5-6" />
  </svg>
)
export const CalculatorIcon = (p: P) => (
  <svg {...base(p)}>
    <rect x="5" y="3" width="14" height="18" rx="2.5" />
    <path d="M8.5 7.5h7M8.5 12h.01M12 12h.01M15.5 12h.01M8.5 16h.01M12 16h.01M15.5 16h.01" strokeWidth={2.2} />
  </svg>
)
export const CalendarIcon = (p: P) => (
  <svg {...base(p)}>
    <rect x="4" y="5" width="16" height="15" rx="2.5" />
    <path d="M4 9.5h16M8.5 3v4M15.5 3v4" />
    <path d="M9.5 14.5l1.8 1.8 3.2-3.3" />
  </svg>
)
export const SoundWaveIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M4 12v0M8 8v8M12 5v14M16 8v8M20 12v0" strokeWidth={2} />
  </svg>
)
export const ShirtIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M9 3.5L4 6l1.5 4.5L8 9.8V20.5h8V9.8l2.5.7L20 6l-5-2.5c-.4 1.4-1.6 2.4-3 2.4s-2.6-1-3-2.4z" />
  </svg>
)
export const StarIcon = (p: P) => (
  <svg width={16} height={16} viewBox="0 0 24 24" fill="currentColor" aria-hidden {...p}>
    <path d="M12 2.8l2.75 5.75 6.3.8-4.62 4.37 1.18 6.24L12 16.9l-5.61 3.06 1.18-6.24L2.95 9.35l6.3-.8L12 2.8z" />
  </svg>
)

export const ChevronLeftIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M14.5 6l-6 6 6 6" />
  </svg>
)
export const ChevronDownIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M6.5 9.5l5.5 5.5 5.5-5.5" />
  </svg>
)
export const GlobeIcon = (p: P) => (
  <svg {...base(p)}>
    <circle cx="12" cy="12" r="9" />
    <ellipse cx="12" cy="12" rx="4" ry="9" />
    <path d="M3.5 9.5h17M3.5 14.5h17" />
  </svg>
)
export const CameraIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M4 8.5A1.5 1.5 0 015.5 7h2l1.5-2.5h6L16.5 7h2A1.5 1.5 0 0120 8.5v9a1.5 1.5 0 01-1.5 1.5h-13A1.5 1.5 0 014 17.5v-9z" />
    <circle cx="12" cy="13" r="3.5" />
  </svg>
)
export const HeartIcon = (p: P) => (
  <svg width={20} height={20} viewBox="0 0 24 24" fill="currentColor" aria-hidden {...p}>
    <path d="M12 20.5s-7.5-4.6-7.5-10.2A4.3 4.3 0 0112 7.6a4.3 4.3 0 017.5 2.7c0 5.6-7.5 10.2-7.5 10.2z" />
  </svg>
)
export const DocIcon = (p: P) => (
  <svg {...base(p)}>
    <path d="M6.5 3h7l4 4v13a1 1 0 01-1 1h-10a1 1 0 01-1-1V4a1 1 0 011-1z" />
    <path d="M13.5 3v4h4M9 12h6M9 15.5h6" />
  </svg>
)

export const VALUE_ICONS = {
  ads: NoAdsIcon,
  account: NoAccountIcon,
  device: DeviceIcon,
  price: TagIcon,
} as const
