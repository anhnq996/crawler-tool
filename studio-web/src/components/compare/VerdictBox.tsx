import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type VerdictContent = {
  summary: string
  picks: { label: string; body: string; primary?: boolean }[]
}

/** TL;DR card. `picks` reads "Choose X if…" for each product. */
export default function VerdictBox({ content, id, ui = enUi }: { content: VerdictContent; id: string; ui?: UiMessages }) {
  return (
    <section id={id} aria-labelledby={`${id}-h`} className="scroll-mt-24">
      <div className="overflow-hidden rounded-[24px] bg-white shadow-[0_0_0_1px_var(--color-line)]">
        <div className="border-l-4 border-kanso p-6 @3xl:p-8">
          <p className="text-[12px] font-semibold tracking-[0.1em] text-kanso uppercase">{ui.common.tldr}</p>
          <h2 id={`${id}-h`} className="mt-2 text-[22px] font-semibold tracking-[-0.02em] text-ink @3xl:text-[26px]">
            {ui.common.shortVerdict}
          </h2>
          <p className="mt-3 text-[17px] leading-relaxed text-ink-soft @3xl:text-[18px]">{content.summary}</p>
        </div>
        <ul className="grid gap-px border-t border-line bg-line @3xl:grid-cols-3">
          {content.picks.map((p) => (
            <li key={p.label} className="bg-white p-5 @3xl:p-6">
              <p className={`text-[14px] font-semibold ${p.primary ? 'text-kanso' : 'text-ink'}`}>{p.label}</p>
              <p className="mt-1.5 text-[15px] leading-relaxed text-ink-muted">{p.body}</p>
            </li>
          ))}
        </ul>
      </div>
    </section>
  )
}
