import type { CSSProperties } from 'react'
import { CheckIcon, XIcon } from '../Icons'
import SectionHeader from '../SectionHeader'
import { StaggerGroup, StaggerItem } from '../MotionPrimitives'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type PainContent = {
  eyebrow?: string
  title: string
  intro?: string
  items: { pain: string; fix: string }[]
  fixLabel?: string
}

export default function PainSolution({
  content,
  accent,
  accentSoft,
  ui = enUi,
}: {
  content: PainContent
  accent: string
  accentSoft: string
  ui?: UiMessages
}) {
  const vars = { '--accent': accent, '--accent-soft': accentSoft } as CSSProperties
  return (
    <section aria-labelledby="pain-title" style={vars} className="mx-auto max-w-[1200px] px-5 py-20 @3xl:px-10 @3xl:py-28">
      <SectionHeader id="pain-title" align="center" eyebrow={content.eyebrow} title={content.title} intro={content.intro} />
      <StaggerGroup className="grid gap-5 @3xl:grid-cols-3">
        {content.items.map((item) => (
          <StaggerItem key={item.pain} className="h-full">
            <div className="hb-card-lift flex h-full flex-col overflow-hidden rounded-[24px] bg-white shadow-[0_0_0_1px_var(--color-line)] hover:shadow-[0_0_0_1px_var(--color-line-strong),0_22px_44px_-26px_rgba(15,23,42,0.2)]">
              <div className="flex-1 p-6 @3xl:p-7">
                <p className="flex items-center gap-2 text-[12px] font-semibold tracking-[0.08em] text-ink-muted uppercase">
                  <span className="grid size-5 place-items-center rounded-full bg-[#f1f5f9]">
                    <XIcon width={11} height={11} strokeWidth={3} />
                  </span>
                  {ui.common.theProblem}
                </p>
                <p className="mt-3 text-[17px] leading-relaxed text-ink-soft">{item.pain}</p>
              </div>
              <div className="flex-1 bg-(--accent-soft)/60 p-6 @3xl:p-7">
                <p className="flex items-center gap-2 text-[12px] font-semibold tracking-[0.08em] text-(--accent) uppercase">
                  <span className="grid size-5 place-items-center rounded-full bg-(--accent) text-white">
                    <CheckIcon width={11} height={11} strokeWidth={3} />
                  </span>
                  {content.fixLabel ?? ui.common.theFix}
                </p>
                <p className="mt-3 text-[17px] leading-relaxed font-medium text-ink">{item.fix}</p>
              </div>
            </div>
          </StaggerItem>
        ))}
      </StaggerGroup>
    </section>
  )
}
