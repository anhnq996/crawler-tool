'use client'

import { useMemo, useRef, useState } from 'react'
import { PlusIcon, XIcon } from '../Icons'
import { InsightCard, MobileSummary, MoneyInput, ResultBig, ToolPanel, cleanDecimal, inputCls, num, renderTemplate, usd } from './ToolUI'
import { useI18n } from '@/i18n/I18nProvider'
import { interpolate } from '@/i18n/config'

type Item = { id: number; name: string; price: string; perMonth: string; years: string }

const buildExamples = (names: string[]): Item[] => [
  { id: 1, name: names[0] ?? 'Wool coat', price: '180', perMonth: '8', years: '4' },
  { id: 2, name: names[1] ?? 'Party top', price: '40', perMonth: '1', years: '1' },
  { id: 3, name: names[2] ?? 'Everyday sneakers', price: '95', perMonth: '12', years: '2' },
]

const calc = (i: Item) => {
  const wears = num(i.perMonth) * 12 * num(i.years)
  return { wears, cpw: wears > 0 ? num(i.price) / wears : 0 }
}

export default function CostPerWearCalculator() {
  const { ui } = useI18n()
  const tw = ui.toolWidgets.costPerWear
  const [items, setItems] = useState<Item[]>(() => buildExamples(tw.examples))
  const [activeId, setActiveId] = useState(1)
  const nextIdRef = useRef(100)

  const update = (id: number, patch: Partial<Item>) => setItems((s) => s.map((x) => (x.id === id ? { ...x, ...patch } : x)))
  const remove = (id: number) => setItems((s) => s.filter((x) => x.id !== id))
  const add = () => {
    const id = nextIdRef.current++
    const row: Item = { id, name: '', price: '', perMonth: '4', years: '2' }
    setItems((s) => [...s, row])
    setActiveId(row.id)
    setTimeout(() => document.getElementById(`cpw-name-${row.id}`)?.focus(), 0)
  }

  const r = useMemo(() => {
    const rows = items.map((i) => ({ ...i, ...calc(i) }))
    const active = rows.find((i) => i.id === activeId) ?? rows[0]
    const ranked = rows.filter((i) => i.cpw > 0).sort((a, b) => a.cpw - b.cpw)
    return { rows, active, ranked, max: Math.max(...ranked.map((i) => i.cpw), 0) }
  }, [items, activeId])

  const a = r.active
  const label = (i: Item, n: number) => i.name || interpolate(tw.itemFallback, { index: n + 1 })

  const inputs = (
    <div>
      <div className="mb-3 hidden grid-cols-[minmax(0,1fr)_110px_110px_100px_36px] gap-3 px-1 text-[13px] font-medium text-ink-muted @xl:grid">
        <span>{tw.colItem}</span>
        <span>{tw.colPricePaid}</span>
        <span>{tw.colWearsMonth}</span>
        <span>{tw.colYearsKept}</span>
        <span />
      </div>
      <ul className="space-y-3">
        {items.map((it, n) => {
          const on = a?.id === it.id
          const itemLabel = label(it, n)
          return (
            <li
              key={it.id}
              onFocusCapture={() => setActiveId(it.id)}
              onClick={() => setActiveId(it.id)}
              className={`rounded-2xl ring-1 transition @xl:-mx-2 @xl:p-2 ${on ? 'bg-(--accent-soft)/50 ring-(--accent)/30' : 'ring-line @xl:ring-transparent'}`}
            >
              <div className="grid grid-cols-3 gap-2.5 p-3 @xl:grid-cols-[minmax(0,1fr)_110px_110px_100px_36px] @xl:gap-3 @xl:p-0">
                <input
                  id={`cpw-name-${it.id}`}
                  aria-label={interpolate(tw.itemNameAria, { index: n + 1 })}
                  value={it.name}
                  placeholder={tw.itemPlaceholder}
                  onChange={(e) => update(it.id, { name: e.target.value })}
                  className={`${inputCls} col-span-2 @xl:col-span-1`}
                />
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation()
                    remove(it.id)
                  }}
                  aria-label={interpolate(tw.removeAria, { name: itemLabel })}
                  className="order-none grid h-11 place-items-center justify-self-end rounded-xl px-2 text-ink-muted transition hover:bg-white hover:text-ink @xl:order-last @xl:w-9"
                >
                  <XIcon width={18} height={18} />
                </button>
                <MoneyInput label={interpolate(tw.priceAria, { name: itemLabel })} value={it.price} onChange={(v) => update(it.id, { price: v })} />
                <input
                  aria-label={interpolate(tw.wearsAria, { name: itemLabel })}
                  inputMode="decimal"
                  value={it.perMonth}
                  onChange={(e) => update(it.id, { perMonth: cleanDecimal(e.target.value) })}
                  className={`${inputCls} tabular-nums`}
                />
                <input
                  aria-label={interpolate(tw.yearsAria, { name: itemLabel })}
                  inputMode="decimal"
                  value={it.years}
                  onChange={(e) => update(it.id, { years: cleanDecimal(e.target.value) })}
                  className={`${inputCls} tabular-nums`}
                />
              </div>
              <p className="px-3 pb-2.5 text-[12px] text-ink-muted @xl:hidden">{tw.mobileHint}</p>
            </li>
          )
        })}
      </ul>
      <div className="mt-4 flex flex-wrap items-center gap-3">
        <button type="button" onClick={add} className="inline-flex h-11 items-center gap-2 rounded-xl bg-ink px-4 text-[14px] font-medium text-white transition hover:bg-[#1e293b]">
          <PlusIcon width={16} height={16} /> {tw.addButton}
        </button>
        <button
          type="button"
          onClick={() => {
            const ex = buildExamples(tw.examples)
            setItems(ex)
            setActiveId(ex[0].id)
          }}
          className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink"
        >
          {tw.resetExample}
        </button>
      </div>
      <p className="mt-5 text-[13px] leading-relaxed text-ink-muted">{tw.tip}</p>
    </div>
  )

  const yrs = a ? num(a.years) : 0
  const result =
    a && a.cpw > 0 ? (
      <div>
        <ResultBig
          label={interpolate(tw.itemCosts, { name: a.name || tw.thisItem })}
          value={usd(a.cpw)}
          unit={tw.perWearUnit}
          sub={
            <p>
              {renderTemplate(yrs === 1 ? tw.wearsSummarySingle : tw.wearsSummaryPlural, {
                wears: <span className="font-semibold text-ink tabular-nums">{Math.round(a.wears)}</span>,
                years: yrs,
                price: <span className="tabular-nums">{usd(num(a.price), 0)}</span>,
              })}
            </p>
          }
        />
        {r.ranked.length > 1 && (
          <div className="mt-8">
            <p className="text-[13px] font-medium text-ink-muted">{tw.comparedLabel}</p>
            <ul className="mt-3 space-y-3">
              {r.ranked.map((i) => (
                <li key={i.id}>
                  <div className="flex justify-between text-[14px]">
                    <span className={`truncate ${i.id === a.id ? 'font-semibold text-ink' : 'text-ink-soft'}`}>{i.name || tw.unnamed}</span>
                    <span className="font-medium text-ink tabular-nums">{usd(i.cpw)}</span>
                  </div>
                  <div className="mt-1.5 h-2 overflow-hidden rounded-full bg-white" aria-hidden>
                    <div className="h-full rounded-full" style={{ width: `${Math.max(4, (i.cpw / r.max) * 100)}%`, background: i.id === a.id ? 'var(--accent)' : '#D8B5A6' }} />
                  </div>
                </li>
              ))}
            </ul>
          </div>
        )}
      </div>
    ) : (
      <ResultBig label={tw.emptyLabel} value="$0.00" sub={<p className="text-ink-muted">{tw.emptyHint}</p>} />
    )

  const insightsList: string[] = []
  let headline = tw.headlineEmpty
  if (a && a.cpw > 0) {
    headline = interpolate(tw.headlineResult, { name: a.name || tw.headlineItemFallback, cpw: usd(a.cpw) })
    const toOne = Math.ceil(num(a.price) - a.wears)
    if (a.cpw > 1) {
      insightsList.push(
        interpolate(toOne === 1 ? tw.insightDropBelow1Single : tw.insightDropBelow1Plural, { count: toOne }),
      )
    }
    const best = r.ranked[0]
    if (best && best.id !== a.id) {
      const need = Math.ceil(num(a.price) / best.cpw)
      insightsList.push(
        interpolate(tw.insightMatchBest, {
          bestName: best.name || tw.insightBestFallback,
          bestCpw: usd(best.cpw),
          need,
        }),
      )
    }
    const yearsDouble = num(a.years) * 2
    insightsList.push(
      interpolate(tw.insightDoubleYears, {
        yearsDouble,
        years: num(a.years),
        halfCpw: usd(a.cpw / 2),
      }),
    )
    insightsList.push(tw.insightIgnoreCare)
  }

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {a && a.cpw > 0 && (
        <MobileSummary>
          {interpolate(tw.mobileSummary, { name: a.name || tw.mobileItemFallback, cpw: usd(a.cpw) })}
        </MobileSummary>
      )}
      <InsightCard headline={headline} items={insightsList} />
    </>
  )
}
