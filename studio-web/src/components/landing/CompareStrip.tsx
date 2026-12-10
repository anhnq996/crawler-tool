import Link from 'next/link'
import ComparisonTable, { type Column, type Row } from '../ComparisonTable'
import { ArrowRightIcon } from '../Icons'
import { Reveal } from '../MotionPrimitives'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type CompareContent = {
  eyebrow?: string
  title: string
  intro?: string
  caption: string
  columns: Column[]
  rows: Row[]
  link?: { label: string; href: string }
}

export default function CompareStrip({
  content,
  accent,
  accentSoft,
  ui = enUi,
}: {
  content: CompareContent
  accent: string
  accentSoft: string
  ui?: UiMessages
}) {
  return (
    <section aria-labelledby="compare-title" className="border-y border-line bg-white">
      <div className="mx-auto grid max-w-[1200px] gap-10 px-5 py-20 @3xl:px-10 @3xl:py-28 @5xl:grid-cols-[minmax(0,380px)_1fr] @5xl:items-center @5xl:gap-16">
        <Reveal y={20}>
          {content.eyebrow && <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{content.eyebrow}</p>}
          <h2 id="compare-title" className="mt-3 text-[30px] leading-[1.12] font-semibold tracking-[-0.03em] text-balance text-ink @3xl:text-[40px]">
            {content.title}
          </h2>
          {content.intro && <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">{content.intro}</p>}
          {content.link && (
            <Link href={content.link.href} className="group mt-6 inline-flex items-center gap-1.5 text-[15px] font-medium text-ink">
              {content.link.label}
              <ArrowRightIcon width={16} height={16} className="transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1" />
            </Link>
          )}
        </Reveal>
        <Reveal delay={0.1} y={22}>
          <ComparisonTable caption={content.caption} columns={content.columns} rows={content.rows} accent={accent} accentSoft={accentSoft} payOnceLabel={ui.common.payOnce} />
        </Reveal>
      </div>
    </section>
  )
}
