import Link from 'next/link'
import ComparisonTable, { type Column, type Row } from '../ComparisonTable'
import { ArrowRightIcon } from '../Icons'

export type CompareContent = {
  eyebrow?: string
  title: string
  intro?: string
  caption: string
  columns: Column[]
  rows: Row[]
  link?: { label: string; href: string }
}

export default function CompareStrip({ content, accent, accentSoft }: { content: CompareContent; accent: string; accentSoft: string }) {
  return (
    <section aria-labelledby="compare-title" className="border-y border-line bg-white">
      <div className="mx-auto grid max-w-[1200px] gap-10 px-5 py-20 @3xl:px-10 @3xl:py-28 @5xl:grid-cols-[minmax(0,380px)_1fr] @5xl:items-center @5xl:gap-16">
        <div>
          {content.eyebrow && <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{content.eyebrow}</p>}
          <h2 id="compare-title" className="mt-3 text-[30px] leading-[1.12] font-semibold tracking-[-0.03em] text-balance text-ink @3xl:text-[40px]">
            {content.title}
          </h2>
          {content.intro && <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">{content.intro}</p>}
          {content.link && (
            <Link href={content.link.href} className="group mt-6 inline-flex items-center gap-1.5 text-[15px] font-medium text-ink">
              {content.link.label}
              <ArrowRightIcon width={16} height={16} className="transition-transform group-hover:translate-x-0.5" />
            </Link>
          )}
        </div>
        <ComparisonTable caption={content.caption} columns={content.columns} rows={content.rows} accent={accent} accentSoft={accentSoft} />
      </div>
    </section>
  )
}
