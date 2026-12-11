import { CheckIcon, MinusIcon } from '../Icons'
import { ContenderName, type Competitor } from './Contender'
import type { AppInfo } from '../data'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type ProsConsEntry = { app?: AppInfo; competitor?: Competitor; bestFor: string; pros: string[]; cons: string[] }

export default function ProsCons({ entries, ui = enUi }: { entries: ProsConsEntry[]; ui?: UiMessages }) {
  return (
    <ul className="space-y-4">
      {entries.map((e) => {
        const name = e.app?.name ?? e.competitor?.name
        return (
          <li key={name} className="rounded-[20px] bg-white p-6 shadow-[0_0_0_1px_var(--color-line)] @3xl:p-7">
            <div className="flex flex-col gap-3 @xl:flex-row @xl:items-center @xl:justify-between">
              <h3 id={`pros-cons-${(name ?? 'item').toLowerCase().replace(/[^a-z0-9]+/g, '-')}`}>
                <ContenderName app={e.app} competitor={e.competitor} />
              </h3>
              <p className="text-[14px] text-ink-muted">
                <span className="font-medium text-ink-soft">{ui.common.bestFor}</span> {e.bestFor}
              </p>
            </div>
            <div className="mt-6 grid gap-6 border-t border-line pt-6 @xl:grid-cols-2">
              <div>
                <h4 className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">{ui.common.pros}</h4>
                <ul className="mt-3 space-y-2.5">
                  {e.pros.map((p) => (
                    <li key={p} className="flex gap-2.5 text-[15px] leading-relaxed text-ink">
                      <CheckIcon width={16} height={16} strokeWidth={2.5} className="mt-[3px] shrink-0 text-savings" />
                      {p}
                    </li>
                  ))}
                </ul>
              </div>
              <div>
                <h4 className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">{ui.common.cons}</h4>
                <ul className="mt-3 space-y-2.5">
                  {e.cons.map((c) => (
                    <li key={c} className="flex gap-2.5 text-[15px] leading-relaxed text-ink-soft">
                      <MinusIcon width={16} height={16} strokeWidth={2.5} className="mt-[3px] shrink-0 text-ink-muted" />
                      {c}
                    </li>
                  ))}
                </ul>
              </div>
            </div>
          </li>
        )
      })}
    </ul>
  )
}
