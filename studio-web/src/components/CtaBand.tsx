import Link from 'next/link'
import type { CSSProperties } from 'react'
import AppStoreBadge from './AppStoreBadge'
import { CheckIcon } from './Icons'
import { Reveal } from './MotionPrimitives'
import { DEFAULT_LOCALE, localePath, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = {
  title: string
  body?: string
  appName?: string
  appStoreUrl?: string
  secondary?: { label: string; href: string }
  /** ink: dark band. accent: app-colored band. soft: tinted light band. */
  variant?: 'ink' | 'accent' | 'soft'
  accent?: string
  accentSoft?: string
  locale?: Locale
  ui?: UiMessages
}

export default function CtaBand({
  title,
  body,
  appName,
  appStoreUrl = '#',
  secondary,
  variant = 'ink',
  accent = '#1D4ED8',
  accentSoft = '#E8EEFC',
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: Props) {
  const dark = variant !== 'soft'
  const bg = variant === 'ink' ? '#0F172A' : variant === 'accent' ? accent : accentSoft
  const vars = { '--accent': accent } as CSSProperties
  const trust = [ui.common.noAds, ui.common.noAccount, ui.common.dataStaysOnDevice]

  return (
    <section style={vars} className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
      <Reveal y={24} scale={0.985}>
        <div
          className="relative overflow-hidden rounded-[28px] px-6 py-12 @3xl:rounded-[32px] @3xl:px-16 @3xl:py-20"
          style={{ background: bg }}
        >
          <svg aria-hidden className="hb-spin-slow pointer-events-none absolute -top-24 -right-24 size-[420px] opacity-[0.09]" viewBox="0 0 32 32" fill="none">
            <path d="M25.5 9.2A12 12 0 1028 18" stroke={dark ? 'white' : accent} strokeWidth="1.2" strokeLinecap="round" />
          </svg>
          <div className="relative flex flex-col gap-8 @5xl:flex-row @5xl:items-end @5xl:justify-between">
            <div className="max-w-[620px]">
              <h2 className={`text-[30px] leading-[1.1] font-semibold tracking-[-0.03em] text-balance @3xl:text-[44px] ${dark ? 'text-white' : 'text-ink'}`}>
                {title}
              </h2>
              {body && <p className={`mt-4 text-[17px] leading-relaxed @3xl:text-[18px] ${dark ? 'text-white/75' : 'text-ink-soft'}`}>{body}</p>}
              <ul className="mt-6 flex flex-wrap gap-x-5 gap-y-2">
                {trust.map((t) => (
                  <li key={t} className={`flex items-center gap-1.5 text-[14px] font-medium ${dark ? 'text-white/85' : 'text-ink-soft'}`}>
                    <CheckIcon width={16} height={16} strokeWidth={2.5} className={dark ? 'text-white' : 'text-(--accent)'} />
                    {t}
                  </li>
                ))}
              </ul>
            </div>
            <div className="flex flex-wrap items-center gap-4">
              <AppStoreBadge href={appStoreUrl} appName={appName} tone={dark ? 'light' : 'dark'} size="lg" ui={ui} />
              {secondary &&
                (secondary.href.startsWith('/') ? (
                  <Link
                    href={localePath(secondary.href, locale)}
                    className={`hb-btn-sheen inline-flex h-14 items-center rounded-[13px] px-5 text-[15px] font-medium ${
                      dark ? 'text-white ring-1 ring-white/30 hover:bg-white/10' : 'text-ink ring-1 ring-line-strong hover:bg-white'
                    }`}
                  >
                    {secondary.label}
                  </Link>
                ) : (
                  <a
                    href={secondary.href}
                    className={`hb-btn-sheen inline-flex h-14 items-center rounded-[13px] px-5 text-[15px] font-medium ${
                      dark ? 'text-white ring-1 ring-white/30 hover:bg-white/10' : 'text-ink ring-1 ring-line-strong hover:bg-white'
                    }`}
                  >
                    {secondary.label}
                  </a>
                ))}
            </div>
          </div>
        </div>
      </Reveal>
    </section>
  )
}
