import { CheckIcon, MinusIcon } from '../Icons'

export type SwitchContent = {
  switchTitle: string
  switchItems: string[]
  stayTitle: string
  stayItems: { text: string; who?: string }[]
}

export default function WhoShouldSwitch({ content }: { content: SwitchContent }) {
  return (
    <div className="grid gap-4 @xl:grid-cols-2">
      <div className="rounded-[20px] bg-white p-6 shadow-[0_0_0_1px_var(--color-line)] @3xl:p-7">
        <h3 id="who-should-switch-yes" className="text-[17px] font-semibold text-ink">{content.switchTitle}</h3>
        <ul className="mt-5 space-y-3.5">
          {content.switchItems.map((t) => (
            <li key={t} className="flex gap-3 text-[15px] leading-relaxed text-ink">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-savings-soft text-savings">
                <CheckIcon width={12} height={12} strokeWidth={3} />
              </span>
              {t}
            </li>
          ))}
        </ul>
      </div>
      <div className="rounded-[20px] bg-canvas p-6 ring-1 ring-line @3xl:p-7">
        <h3 id="who-should-switch-stay" className="text-[17px] font-semibold text-ink">{content.stayTitle}</h3>
        <ul className="mt-5 space-y-3.5">
          {content.stayItems.map((t) => (
            <li key={t.text} className="flex gap-3 text-[15px] leading-relaxed text-ink-soft">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-white text-ink-muted ring-1 ring-line">
                <MinusIcon width={12} height={12} strokeWidth={3} />
              </span>
              <span>
                {t.text}
                {t.who && <span className="ml-1.5 text-[13px] font-medium whitespace-nowrap text-ink-muted">({t.who})</span>}
              </span>
            </li>
          ))}
        </ul>
      </div>
    </div>
  )
}
