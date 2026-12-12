import type { CSSProperties, ReactNode } from 'react'
import AppIcon from '../AppIcon'
import AppStoreBadge from '../AppStoreBadge'
import Breadcrumb, { type Crumb } from '../Breadcrumb'
import StarRating from '../StarRating'
import DeviceFrame from './DeviceFrame'
import { CheckIcon } from '../Icons'
import type { AppInfo } from '../data'
import { ParallaxStage, Reveal } from '../MotionPrimitives'
import { interpolate } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type HeroContent = {
  title: string
  subtitle: string
  /** Screen contents rendered inside the device frame. */
  screen: ReactNode
  trust?: string[]
}

type Props = { app: AppInfo; breadcrumb: Crumb[]; hero: HeroContent; ui?: UiMessages }

export default function LandingHero({ app, breadcrumb, hero, ui = enUi }: Props) {
  const vars = { '--accent': app.accent, '--accent-soft': app.accentSoft } as CSSProperties
  return (
    <section aria-labelledby="hero-title" style={vars} className="relative overflow-hidden">
      <div className="mx-auto max-w-[1200px] px-5 pt-6 @3xl:px-10 @3xl:pt-8">
        <Breadcrumb items={breadcrumb} ariaLabel={ui.common.breadcrumbAria} />
      </div>
      <div className="mx-auto grid max-w-[1200px] items-center gap-12 px-5 pt-10 @3xl:px-10 @5xl:grid-cols-[1.05fr_0.95fr] @5xl:gap-10 @5xl:pt-14">
        <div className="max-w-[620px]">
          <Reveal immediate y={14} duration={0.5}>
            <p className="flex items-center gap-3">
              <AppIcon app={app} size={44} />
              <span className="flex flex-col leading-tight">
                <span className="text-[16px] font-semibold tracking-[-0.01em] text-ink">{app.appStoreTitle ?? app.name}</span>
                <span className="text-[13px] text-ink-muted">{app.short}</span>
              </span>
            </p>
          </Reveal>
          <Reveal immediate delay={0.07} y={18} duration={0.62}>
            <h1
              id="hero-title"
              className="mt-7 text-[40px] leading-[1.04] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[64px] @3xl:leading-[1.0]"
            >
              {hero.title}
            </h1>
          </Reveal>
          <Reveal immediate delay={0.14} y={16} duration={0.58}>
            <p className="mt-5 max-w-[540px] text-[18px] leading-relaxed text-ink-soft @3xl:mt-6 @3xl:text-[20px]">{hero.subtitle}</p>
          </Reveal>
          <Reveal immediate delay={0.2} y={16} duration={0.58}>
            <div className="mt-8 flex flex-wrap items-center gap-x-5 gap-y-4">
              <AppStoreBadge href={app.appStoreUrl} appName={app.name} size="lg" ui={ui} />
              <a
                href="#pricing"
                className="hb-btn-sheen inline-flex h-14 items-center rounded-[13px] bg-white px-5 text-[15px] font-medium text-ink ring-1 ring-line-strong hover:bg-canvas"
              >
                {ui.common.seePricing}
              </a>
              <StarRating
                rating={app.rating}
                count={app.ratingCount}
                displayCount={interpolate(ui.common.ratingsCount, { count: app.ratingCount })}
                ui={ui}
              />
            </div>
          </Reveal>
          {hero.trust && (
            <Reveal immediate delay={0.26} y={14} duration={0.56}>
              <ul className="mt-8 flex flex-wrap gap-x-5 gap-y-2.5 border-t border-line pt-6">
                {hero.trust.map((t) => (
                  <li key={t} className="flex items-center gap-1.5 text-[14px] font-medium text-ink-soft">
                    <CheckIcon width={16} height={16} strokeWidth={2.5} className="text-(--accent)" />
                    {t}
                  </li>
                ))}
              </ul>
            </Reveal>
          )}
        </div>

        <Reveal immediate delay={0.18} y={30} scale={0.97} duration={0.78}>
          <div aria-hidden className="relative mx-auto h-[440px] w-full max-w-[520px] overflow-hidden @3xl:h-[600px]">
            <div className="absolute inset-x-0 top-[12%] bottom-0 rounded-t-[32px] bg-(--accent-soft)" />
            <div className="hb-glow-orb absolute top-[18%] left-1/2 size-[70%] -translate-x-1/2 rounded-full blur-3xl" style={{ background: app.accent, opacity: 0.16 }} />
            <ParallaxStage distance={18} className="absolute top-0 left-1/2 -translate-x-1/2">
              <DeviceFrame
                dark={app.slug === 'stillhum'}
                className="w-[230px] transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] hover:-translate-y-1.5 @3xl:w-[300px]"
              >
                {hero.screen}
              </DeviceFrame>
            </ParallaxStage>
          </div>
        </Reveal>
      </div>
      <div className="h-px bg-line" />
    </section>
  )
}
