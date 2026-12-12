import { useId } from 'react'

type Props = { className?: string; tone?: 'ink' | 'light' }

export default function Logo({ className = '', tone = 'ink' }: Props) {
  const uid = useId().replace(/:/g, '')
  const color = tone === 'ink' ? 'text-ink' : 'text-white'
  const rimOpacity = tone === 'ink' ? '0.16' : '0.28'

  return (
    <span className={`inline-flex items-center gap-2.5 ${color} ${className}`}>
      <svg
        width="30"
        height="30"
        viewBox="0 0 512 512"
        fill="none"
        aria-hidden
        className="shrink-0 drop-shadow-[0_2px_6px_rgba(15,23,42,0.18)]"
      >
        <defs>
          <linearGradient id={`${uid}-bg`} x1="40" y1="20" x2="472" y2="492" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#1E3A8A" />
            <stop offset="50%" stopColor="#111C44" />
            <stop offset="100%" stopColor="#0B1226" />
          </linearGradient>
          <radialGradient id={`${uid}-glow`} cx="50%" cy="30%" r="62%" fx="50%" fy="30%">
            <stop offset="0%" stopColor="#3B82F6" stopOpacity="0.34" />
            <stop offset="100%" stopColor="#3B82F6" stopOpacity="0" />
          </radialGradient>
          <linearGradient id={`${uid}-plank`} x1="256" y1="152" x2="256" y2="208" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#FFFFFF" />
            <stop offset="100%" stopColor="#E2E8F0" />
          </linearGradient>
          <linearGradient id={`${uid}-leg`} x1="256" y1="224" x2="256" y2="368" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#F8FAFC" />
            <stop offset="100%" stopColor="#CBD5E1" />
          </linearGradient>
          <linearGradient id={`${uid}-brace`} x1="208" y1="292" x2="304" y2="292" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#38BDF8" />
            <stop offset="55%" stopColor="#3B82F6" />
            <stop offset="100%" stopColor="#2563EB" />
          </linearGradient>
          <linearGradient id={`${uid}-dot`} x1="368" y1="100" x2="412" y2="144" gradientUnits="userSpaceOnUse">
            <stop offset="0%" stopColor="#6EE7B7" />
            <stop offset="100%" stopColor="#10B981" />
          </linearGradient>
        </defs>

        <rect x="8" y="8" width="496" height="496" rx="112" fill={`url(#${uid}-bg)`} />
        <rect x="8" y="8" width="496" height="496" rx="112" fill={`url(#${uid}-glow)`} />
        <rect
          x="14"
          y="14"
          width="484"
          height="484"
          rx="106"
          stroke="#FFFFFF"
          strokeOpacity={rimOpacity}
          strokeWidth="6"
        />
        <circle cx="256" cy="256" r="190" stroke="#93C5FD" strokeOpacity="0.18" strokeWidth="5" />
        <circle cx="390" cy="122" r="26" fill={`url(#${uid}-dot)`} stroke="#FFFFFF" strokeOpacity="0.95" strokeWidth="6" />
        <rect x="96" y="152" width="320" height="58" rx="24" fill={`url(#${uid}-plank)`} />
        <rect x="136" y="226" width="58" height="144" rx="22" fill={`url(#${uid}-leg)`} />
        <rect x="318" y="226" width="58" height="144" rx="22" fill={`url(#${uid}-leg)`} />
        <rect x="208" y="276" width="96" height="36" rx="18" fill={`url(#${uid}-brace)`} />
      </svg>
      <span className="text-[17px] font-semibold tracking-[-0.025em]">
        Helpful<span className="font-normal opacity-65">Bench</span>
      </span>
    </span>
  )
}
