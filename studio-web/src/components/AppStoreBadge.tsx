import { AppleLogo } from './Icons'

type Props = {
  href?: string
  /** Visually hidden app name, so the link reads "Download PulseLog on the App Store". */
  appName?: string
  tone?: 'dark' | 'light'
  size?: 'md' | 'lg'
  className?: string
}

/** Download-on-the-App-Store button in HTML (crawlable, no image). Swap for Apple's official badge SVG before launch. */
export default function AppStoreBadge({ href = '#', appName, tone = 'dark', size = 'md', className = '' }: Props) {
  const tones =
    tone === 'dark'
      ? 'bg-ink text-white hover:bg-[#1e293b] ring-1 ring-ink hover:shadow-[0_12px_24px_-12px_rgba(15,23,42,0.55)]'
      : 'bg-white text-ink hover:bg-[#f1f5f9] ring-1 ring-[#cbd5e1] hover:shadow-[0_12px_24px_-12px_rgba(15,23,42,0.2)]'
  const sizes = size === 'lg' ? 'h-14 pl-4 pr-5 gap-3 rounded-[13px]' : 'h-12 pl-3.5 pr-4 gap-2.5 rounded-[11px]'
  return (
    <a
      href={href}
      rel="noopener"
      className={`hb-btn-sheen inline-flex shrink-0 items-center ${tones} ${sizes} ${className}`}
    >
      <AppleLogo width={size === 'lg' ? 28 : 24} height={size === 'lg' ? 28 : 24} className="-mt-0.5" />
      <span className="flex flex-col text-left leading-none">
        <span className={`${size === 'lg' ? 'text-[11px]' : 'text-[10px]'} font-medium tracking-[0.01em] opacity-90`}>
          Download {appName && <span className="sr-only">{appName} </span>}on the
        </span>
        <span className={`${size === 'lg' ? 'text-[22px]' : 'text-[19px]'} mt-[3px] font-semibold tracking-[-0.025em]`}>
          App Store
        </span>
      </span>
    </a>
  )
}
