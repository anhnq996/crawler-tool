'use client'

import { Fragment, type ReactNode } from 'react'
import { CheckIcon } from '../Icons'
import { useI18n } from '@/i18n/I18nProvider'

export function renderTemplate(template: string, slots: Record<string, ReactNode>): ReactNode[] {
  const parts = template.split(/(\{[a-zA-Z0-9_]+\})/g)
  return parts.map((part, i) => {
    const match = /^\{([a-zA-Z0-9_]+)\}$/.exec(part)
    if (match && Object.prototype.hasOwnProperty.call(slots, match[1])) {
      return <Fragment key={i}>{slots[match[1]]}</Fragment>
    }
    return <Fragment key={i}>{part}</Fragment>
  })
}

export const usd = (n: number, digits = 2) =>
  (Number.isFinite(n) ? n : 0).toLocaleString('en-US', { style: 'currency', currency: 'USD', minimumFractionDigits: digits, maximumFractionDigits: digits })

export const num = (v: string) => {
  const n = parseFloat(v.replace(/[^0-9.]/g, ''))
  return Number.isFinite(n) && n > 0 ? n : 0
}

/** Keeps digits and one decimal point. */
export const cleanDecimal = (v: string) => v.replace(/[^0-9.]/g, '').replace(/(\..*)\./g, '$1')

export const inputCls =
  'h-11 w-full min-w-0 rounded-xl bg-canvas px-3.5 text-[15px] text-ink ring-1 ring-line outline-none transition placeholder:text-ink-muted/70 focus:bg-white focus:ring-2 focus:ring-(--accent) focus-visible:outline-none'

/** Card with inputs on the left and results on the right; stacks when narrow. Expects --accent / --accent-soft from a parent. */
export function ToolPanel({ inputs, result }: { inputs: ReactNode; result: ReactNode }) {
  return (
    <div className="@container overflow-hidden rounded-[28px] bg-white shadow-[0_0_0_1px_var(--color-line),0_30px_60px_-40px_rgba(15,23,42,0.25)]">
      <div className="grid @4xl:grid-cols-[minmax(0,1fr)_380px]">
        <div className="p-5 @xl:p-8">{inputs}</div>
        <div role="status" aria-live="polite" className="border-t border-line bg-(--accent-soft)/45 p-5 @xl:p-8 @4xl:border-t-0 @4xl:border-l">
          {result}
        </div>
      </div>
    </div>
  )
}

export function MoneyInput({ value, onChange, label, id, placeholder = '0.00' }: { value: string; onChange: (v: string) => void; label: string; id?: string; placeholder?: string }) {
  return (
    <span className="relative block">
      <span aria-hidden className="pointer-events-none absolute top-1/2 left-3.5 -translate-y-1/2 text-[15px] text-ink-muted">
        $
      </span>
      <input
        id={id}
        aria-label={label}
        inputMode="decimal"
        autoComplete="off"
        value={value}
        placeholder={placeholder}
        onChange={(e) => onChange(cleanDecimal(e.target.value))}
        className={`${inputCls} pl-7 tabular-nums`}
      />
    </span>
  )
}

export function Field({ label, htmlFor, hint, children }: { label: string; htmlFor: string; hint?: string; children: ReactNode }) {
  return (
    <div>
      <label htmlFor={htmlFor} className="mb-2 block text-[14px] font-medium text-ink">
        {label}
      </label>
      {children}
      {hint && <p className="mt-1.5 text-[13px] text-ink-muted">{hint}</p>}
    </div>
  )
}

export function ResultBig({ label, value, unit, sub }: { label: string; value: string; unit?: string; sub?: ReactNode }) {
  return (
    <div>
      <p className="text-[14px] font-medium text-ink-soft">{label}</p>
      <p className="mt-1 flex items-baseline gap-1.5">
        <span className="text-[52px] leading-none font-semibold tracking-[-0.045em] text-ink tabular-nums @xl:text-[64px]">{value}</span>
        {unit && <span className="text-[17px] font-medium text-ink-muted">{unit}</span>}
      </p>
      {sub && <div className="mt-3 text-[15px] text-ink-soft">{sub}</div>}
    </div>
  )
}

/** Plain-language interpretation of the current result. */
export function InsightCard({ headline, items, tone }: { headline: ReactNode; items: ReactNode[]; tone?: 'warning' }) {
  const { ui } = useI18n()
  return (
    <section aria-labelledby="insight-title" className="mt-5 rounded-[24px] bg-white p-6 shadow-[0_0_0_1px_var(--color-line)] @3xl:p-8" aria-live="polite">
      <h2 id="insight-title" className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">
        {ui.common.whatThisMeans}
      </h2>
      <p className={`mt-3 text-[22px] leading-snug font-semibold tracking-[-0.02em] text-balance @3xl:text-[26px] ${tone === 'warning' ? 'text-[#991B1B]' : 'text-ink'}`}>
        {headline}
      </p>
      {items.length > 0 && (
        <ul className="mt-5 grid gap-3 @3xl:grid-cols-2 @3xl:gap-x-8">
          {items.map((it, i) => (
            <li key={i} className="flex gap-3 text-[15px] leading-relaxed text-ink-soft">
              <span className="mt-0.5 grid size-5 shrink-0 place-items-center rounded-full bg-(--accent-soft) text-(--accent)">
                <CheckIcon width={12} height={12} strokeWidth={3} />
              </span>
              <span>{it}</span>
            </li>
          ))}
        </ul>
      )}
    </section>
  )
}

/** Compact sticky result bar for narrow screens, so the total stays visible while editing. */
export function MobileSummary({ children }: { children: ReactNode }) {
  return (
    <div aria-hidden className="pointer-events-none sticky bottom-3 z-20 mt-4 flex justify-center @4xl:hidden">
      <div className="pointer-events-auto rounded-full bg-ink px-5 py-3 text-[14px] font-medium text-white shadow-[0_12px_30px_-10px_rgba(15,23,42,0.5)] tabular-nums">
        {children}
      </div>
    </div>
  )
}
