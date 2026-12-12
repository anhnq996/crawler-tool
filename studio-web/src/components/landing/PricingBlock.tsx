import type { CSSProperties } from 'react'
import AppStoreBadge from '../AppStoreBadge'
import SectionHeader from '../SectionHeader'
import { CheckIcon } from '../Icons'
import { Reveal, StaggerGroup, StaggerItem } from '../MotionPrimitives'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type Plan = {
  name: string
  price: string
  cadence: string
  description: string
  featuresLabel?: string
  features: string[]
  highlight?: boolean
  tag?: string
  ctaNote?: string
}

export type PricingComparison = {
  title: string
  freeLabel: string
  proLabel: string
  rows: { feature: string; free: string; pro: string }[]
}

export type PricingContent = {
  eyebrow?: string
  title: string
  intro?: string
  plans: Plan[]
  comparison?: PricingComparison
  note?: string
}

export default function PricingBlock({
  content,
  appName,
  appStoreUrl,
  accent,
  accentSoft,
  ui = enUi,
}: {
  content: PricingContent
  appName: string
  appStoreUrl: string
  accent: string
  accentSoft: string
  ui?: UiMessages
}) {
  const vars = { '--accent': accent, '--accent-soft': accentSoft } as CSSProperties
  const isThreeCol = content.plans.length >= 3
  return (
    <section id="pricing" aria-labelledby="pricing-title" style={vars} className="mx-auto max-w-[1200px] scroll-mt-20 px-5 py-20 @3xl:px-10 @3xl:py-28">
      <SectionHeader id="pricing-title" align="center" eyebrow={content.eyebrow} title={content.title} intro={content.intro} />
      <StaggerGroup className={`mx-auto grid gap-5 ${isThreeCol ? 'max-w-[1120px] @3xl:grid-cols-3' : 'max-w-[920px] @3xl:grid-cols-2'}`}>
        {content.plans.map((p) => (
          <StaggerItem key={p.name} className="h-full">
            <div
              className={`hb-card-lift relative flex h-full flex-col rounded-[28px] bg-white p-7 @3xl:p-8 ${
                p.highlight
                  ? 'shadow-[0_0_0_2px_var(--accent),0_30px_60px_-36px_rgba(15,23,42,0.35)] hover:shadow-[0_0_0_2px_var(--accent),0_36px_72px_-32px_rgba(15,23,42,0.42)]'
                  : 'shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_22px_44px_-26px_rgba(15,23,42,0.18)]'
              }`}
            >
              <div className="flex items-center justify-between gap-3">
                <h3 id={`plan-${p.name.toLowerCase().replace(/[^a-z0-9]+/g, '-')}`} className="text-[20px] font-semibold tracking-[-0.015em] text-ink">{p.name}</h3>
                {p.tag && <span className="shrink-0 rounded-full bg-(--accent) px-3 py-1 text-[12px] font-semibold text-white">{p.tag}</span>}
              </div>
              <p className="mt-5 flex flex-wrap items-baseline gap-2">
                <span className="text-[44px] leading-none font-semibold tracking-[-0.04em] text-ink tabular-nums">{p.price}</span>
                <span className="text-[15px] text-ink-muted">{p.cadence}</span>
              </p>
              <p className="mt-4 text-[15px] leading-relaxed text-ink-soft">{p.description}</p>
              <div className="my-6 h-px bg-line" />
              {p.featuresLabel && <p className="mb-3.5 text-[14px] font-semibold text-ink">{p.featuresLabel}</p>}
              <ul className="space-y-3">
                {p.features.map((f) => (
                  <li key={f} className="flex items-start gap-3 text-[15px] text-ink">
                    <span className={`mt-0.5 grid size-5 shrink-0 place-items-center rounded-full ${p.highlight ? 'bg-(--accent) text-white' : 'bg-(--accent-soft) text-(--accent)'}`}>
                      <CheckIcon width={12} height={12} strokeWidth={3} />
                    </span>
                    {f}
                  </li>
                ))}
              </ul>
              <div className="mt-auto pt-8">
                <AppStoreBadge href={appStoreUrl} appName={appName} ui={ui} />
                {p.ctaNote && <p className="mt-3 text-[13px] text-ink-muted">{p.ctaNote}</p>}
              </div>
            </div>
          </StaggerItem>
        ))}
      </StaggerGroup>

      {content.comparison && (
        <Reveal delay={0.1} y={16}>
          <div className="mx-auto mt-10 max-w-[920px] overflow-hidden rounded-[24px] bg-white shadow-[0_0_0_1px_var(--color-line)]">
            <div className="flex items-center justify-between border-b border-line px-6 py-4 @3xl:px-8">
              <h3 className="text-[17px] font-semibold text-ink">{content.comparison.title}</h3>
              <div className="flex items-center gap-6 text-[13px] font-semibold">
                <span className="w-16 text-center text-ink-muted">{content.comparison.freeLabel}</span>
                <span className="w-16 text-center text-(--accent)">{content.comparison.proLabel}</span>
              </div>
            </div>
            <ul className="divide-y divide-line">
              {content.comparison.rows.map((row) => (
                <li key={row.feature} className="flex items-center justify-between gap-4 px-6 py-3.5 text-[14px] @3xl:px-8">
                  <span className="font-medium text-ink">{row.feature}</span>
                  <div className="flex shrink-0 items-center gap-6 text-[13px] font-semibold tabular-nums">
                    <span className="w-16 text-center text-ink-muted">{row.free}</span>
                    <span className="w-16 text-center text-(--accent)">{row.pro}</span>
                  </div>
                </li>
              ))}
            </ul>
          </div>
        </Reveal>
      )}

      {content.note && (
        <Reveal delay={0.14} y={14}>
          <p className="mx-auto mt-8 max-w-[640px] text-center text-[14px] leading-relaxed text-ink-muted">{content.note}</p>
        </Reveal>
      )}
    </section>
  )
}
