import Link from 'next/link'
import { AppleLogo } from './Icons'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = {
  href?: string
  /** Visually hidden app name, so screen readers hear the app name with the App Store link. */
  appName?: string
  tone?: 'dark' | 'light'
  size?: 'md' | 'lg'
  className?: string
  ui?: UiMessages
}

/** Download-on-the-App-Store button in HTML (crawlable, no image). */
export default function AppStoreBadge({ href = '/apps', appName, tone = 'dark', size = 'md', className = '', ui = enUi }: Props) {
  const tones =
    tone === 'dark'
      ? 'bg-ink text-white hover:bg-[#1e293b] ring-1 ring-ink hover:shadow-[0_12px_24px_-12px_rgba(15,23,42,0.55)]'
      : 'bg-white text-ink hover:bg-[#f1f5f9] ring-1 ring-[#cbd5e1] hover:shadow-[0_12px_24px_-12px_rgba(15,23,42,0.2)]'
  const sizes = size === 'lg' ? 'h-14 pl-4 pr-5 gap-3 rounded-[13px]' : 'h-12 pl-3.5 pr-4 gap-2.5 rounded-[11px]'
  const classes = `hb-btn-sheen inline-flex shrink-0 items-center ${tones} ${sizes} ${className}`
  const content = (
    <>
      <AppleLogo width={size === 'lg' ? 28 : 24} height={size === 'lg' ? 28 : 24} className="-mt-0.5" />
      <span className="flex flex-col text-left leading-none">
        <span className={`${size === 'lg' ? 'text-[11px]' : 'text-[10px]'} font-medium tracking-[0.01em] opacity-90`}>
          {ui.common.downloadOnThe}
          {appName && <span className="sr-only"> ({appName})</span>}
        </span>
        <span className={`${size === 'lg' ? 'text-[22px]' : 'text-[19px]'} mt-[3px] font-semibold tracking-[-0.025em]`}>
          {ui.common.appStore}
        </span>
      </span>
    </>
  )

  if (href.startsWith('/')) {
    return (
      <Link href={href} className={classes}>
        {content}
      </Link>
    )
  }

  return (
    <a href={href} rel="noopener noreferrer" target={href.startsWith('http') ? '_blank' : undefined} className={classes}>
      {content}
    </a>
  )
}
