import type { CSSProperties, ReactNode, SVGProps } from 'react'
import { CheckIcon, VALUE_ICONS } from './Icons'
import { BRAND_VALUES } from './data'
import { Reveal, StaggerGroup, StaggerItem } from './MotionPrimitives'
import { getLocalizedBrandValues } from '@/i18n/shared'
import type { UiMessages } from '@/i18n/I18nProvider'

type RowProps = {
  eyebrow?: string
  /** Small pill beside the eyebrow, e.g. "Pro". */
  tag?: string
  title: string
  body: string
  points?: string[]
  visual?: ReactNode
  reverse?: boolean
  accent?: string
  accentSoft?: string
  headingLevel?: 'h2' | 'h3'
  headingId?: string
}

/** Split text + visual row. Alternate `reverse` down a page. */
export default function FeatureRow({
  eyebrow,
  tag,
  title,
  body,
  points,
  visual,
  reverse,
  accent = '#1D4ED8',
  accentSoft = '#E8EEFC',
  headingLevel = 'h2',
  headingId,
}: RowProps) {
  const H = headingLevel
  const vars = { '--accent': accent, '--accent-soft': accentSoft } as CSSProperties
  const resolvedId =
    headingId ??
    `feature-${title
      .toLowerCase()
      .replace(/[^a-z0-9]+/g, '-')
      .replace(/^-+|-+$/g, '')}`
  return (
    <section style={vars} className="mx-auto max-w-[1200px] px-5 py-14 @3xl:px-10 @3xl:py-24">
      <div className="grid items-center gap-10 @3xl:grid-cols-2 @3xl:gap-20">
        <Reveal y={20} className={reverse ? '@3xl:order-2' : ''}>
          {(eyebrow || tag) && (
            <p className="flex items-center gap-2.5 text-[13px] font-semibold tracking-[0.08em] text-(--accent) uppercase">
              {eyebrow}
              {tag && <span className="rounded-full bg-(--accent-soft) px-2 py-0.5 text-[11px] tracking-[0.04em]">{tag}</span>}
            </p>
          )}
          <H id={resolvedId} className="mt-3 text-[28px] leading-[1.15] font-semibold tracking-[-0.025em] text-balance text-ink @3xl:text-[40px]">
            {title}
          </H>
          <p className="mt-4 max-w-[520px] text-[17px] leading-relaxed text-ink-soft @3xl:text-[18px]">{body}</p>
          {points && (
            <ul className="mt-7 space-y-3">
              {points.map((p) => (
                <li key={p} className="flex items-start gap-3 text-[16px] text-ink">
                  <span className="mt-0.5 grid size-6 shrink-0 place-items-center rounded-full bg-(--accent-soft) text-(--accent)">
                    <CheckIcon width={14} height={14} strokeWidth={2.5} />
                  </span>
                  {p}
                </li>
              ))}
            </ul>
          )}
        </Reveal>
        <Reveal delay={0.1} y={24} scale={0.985} className={reverse ? '@3xl:order-1' : ''}>
          {visual ?? <PhoneMock accent={accent} accentSoft={accentSoft} />}
        </Reveal>
      </div>
    </section>
  )
}

type ScreenKind = 'chart' | 'grid' | 'savings' | 'list'

/** Decorative, text-free phone built from divs. Size it with className (width); height follows a 9:19 ratio. */
export function PhoneScreen({
  accent,
  accentSoft,
  kind = 'chart',
  secondary = '#15803D',
  className = 'w-[220px]',
}: {
  accent: string
  accentSoft: string
  kind?: ScreenKind
  secondary?: string
  className?: string
}) {
  return (
    <div aria-hidden className={`aspect-[9/19] rounded-[34px] bg-ink p-[6px] shadow-[0_40px_70px_-35px_rgba(15,23,42,0.55)] ${className}`}>
      <div className="flex h-full flex-col gap-3 overflow-hidden rounded-[28px] bg-white p-4 pt-3">
        <div className="mx-auto h-[18px] w-[34%] rounded-full bg-ink" />
        <div className="mt-1 h-2.5 w-1/2 rounded-full bg-ink/85" />
        <div className="h-2 w-3/4 rounded-full bg-[#e2e8f0]" />
        {kind === 'chart' && (
          <>
            <div className="mt-2 rounded-2xl p-3" style={{ background: accentSoft }}>
              <div className="h-2 w-1/3 rounded-full" style={{ background: accent, opacity: 0.5 }} />
              <div className="mt-2 h-5 w-2/3 rounded-md" style={{ background: accent }} />
            </div>
            <div className="flex flex-1 items-end gap-1.5 pt-2">
              {[52, 64, 48, 72, 58, 80, 62].map((h, i) => (
                <div key={i} className="flex flex-1 flex-col justify-end gap-1" style={{ height: '100%' }}>
                  <div className="rounded-md" style={{ height: `${h}%`, background: i === 5 ? accent : accentSoft }} />
                </div>
              ))}
            </div>
          </>
        )}
        {kind === 'grid' && (
          <div className="mt-2 grid flex-1 grid-cols-2 gap-2">
            {[0, 1, 2, 3, 4, 5].map((i) => (
              <div key={i} className="rounded-xl" style={{ background: i === 0 || i === 3 ? accent : accentSoft, opacity: i === 3 ? 0.55 : 1 }} />
            ))}
          </div>
        )}
        {kind === 'savings' && (
          <div className="mt-2 flex flex-1 flex-col items-center justify-center gap-4">
            <div className="relative size-24 rounded-full" style={{ background: `conic-gradient(${secondary} 0 68%, ${accentSoft} 68% 100%)` }}>
              <div className="absolute inset-2.5 rounded-full bg-white" />
            </div>
          </div>
        )}
        {kind === 'list' && (
          <>
            <div className="mt-2 rounded-2xl p-3" style={{ background: '#E6F4EA' }}>
              <div className="h-2 w-1/3 rounded-full" style={{ background: secondary, opacity: 0.5 }} />
              <div className="mt-2 h-5 w-1/2 rounded-md" style={{ background: secondary }} />
            </div>
            <div className="flex flex-1 flex-col gap-2.5 pt-1">
              {[accent, '#F59E0B', accent, '#94A3B8', accent].map((c, i) => (
                <div key={i} className="flex items-center gap-2.5">
                  <span className="size-6 shrink-0 rounded-lg" style={{ background: c, opacity: i === 3 ? 0.4 : 0.9 }} />
                  <span className="flex flex-1 flex-col gap-1">
                    <span className="h-1.5 w-3/4 rounded-full bg-ink/70" style={{ opacity: i === 3 ? 0.3 : 1 }} />
                    <span className="h-1.5 w-1/2 rounded-full bg-[#e2e8f0]" />
                  </span>
                  <span className="h-1.5 w-6 rounded-full" style={{ background: i === 1 ? '#F59E0B' : '#cbd5e1' }} />
                </div>
              ))}
            </div>
          </>
        )}
        <div className="h-9 shrink-0 rounded-xl" style={{ background: accent }} />
      </div>
    </div>
  )
}

/** Phone on a soft accent panel, for feature rows. Replace with an optimized AVIF screenshot per app. */
export function PhoneMock({ accent, accentSoft, kind = 'chart', secondary }: { accent: string; accentSoft: string; kind?: ScreenKind; secondary?: string }) {
  return (
    <div aria-hidden className="group relative mx-auto flex aspect-[5/4] w-full max-w-[520px] items-end justify-center overflow-hidden rounded-[28px] pt-10" style={{ background: accentSoft }}>
      <PhoneScreen
        accent={accent}
        accentSoft={accentSoft}
        kind={kind}
        secondary={secondary}
        className="w-[44%] min-w-[150px] translate-y-[18%] transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-y-[12%]"
      />
    </div>
  )
}

export type GridItem = { key: string; title: string; body: string; icon: (p: SVGProps<SVGSVGElement>) => ReactNode }

/** Bordered set of feature items. Defaults to the four brand values. */
export function FeatureGrid({ headingLevel = 'h3', items, ui }: { headingLevel?: 'h2' | 'h3'; items?: GridItem[]; ui?: UiMessages }) {
  const H = headingLevel
  const values = ui ? getLocalizedBrandValues(ui) : BRAND_VALUES
  const list: GridItem[] = items ?? values.map((v) => ({ ...v, icon: VALUE_ICONS[v.key] }))
  const cols = list.length === 3 ? '@3xl:grid-cols-3' : '@xl:grid-cols-2 @5xl:grid-cols-4'
  return (
    <StaggerGroup className={`mx-auto grid max-w-[1200px] gap-px overflow-hidden rounded-[24px] bg-line shadow-[0_0_0_1px_var(--color-line)] ${cols}`}>
      {list.map((v) => {
        const Icon = v.icon
        return (
          <StaggerItem key={v.key} y={16} className="group bg-white p-6 transition-colors duration-200 hover:bg-[#fafcff] @3xl:p-8">
            <span className="grid size-11 place-items-center rounded-xl bg-canvas text-ink transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-110 group-hover:-rotate-3">
              <Icon width={22} height={22} />
            </span>
            <H id={`value-${v.key}`} className="mt-5 text-[17px] font-semibold tracking-[-0.01em] text-ink">{v.title}</H>
            <p className="mt-1.5 text-[15px] leading-relaxed text-ink-muted">{v.body}</p>
          </StaggerItem>
        )
      })}
    </StaggerGroup>
  )
}
