'use client'

import { useMemo, useRef, useState } from 'react'
import { PlusIcon, XIcon } from '../Icons'
import { InsightCard, MobileSummary, MoneyInput, ResultBig, ToolPanel, cleanDecimal, inputCls, num, usd } from './ToolUI'

type Item = { id: number; name: string; price: string; perMonth: string; years: string }

const EXAMPLES = (): Item[] => [
  { id: 1, name: 'Wool coat', price: '180', perMonth: '8', years: '4' },
  { id: 2, name: 'Party top', price: '40', perMonth: '1', years: '1' },
  { id: 3, name: 'Everyday sneakers', price: '95', perMonth: '12', years: '2' },
]

const calc = (i: Item) => {
  const wears = num(i.perMonth) * 12 * num(i.years)
  return { wears, cpw: wears > 0 ? num(i.price) / wears : 0 }
}

export default function CostPerWearCalculator() {
  const [items, setItems] = useState<Item[]>(EXAMPLES)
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
  const label = (i: Item, n: number) => i.name || `Item ${n + 1}`

  const inputs = (
    <div>
      <div className="mb-3 hidden grid-cols-[minmax(0,1fr)_110px_110px_100px_36px] gap-3 px-1 text-[13px] font-medium text-ink-muted @xl:grid">
        <span>Item</span>
        <span>Price paid</span>
        <span>Wears / month</span>
        <span>Years kept</span>
        <span />
      </div>
      <ul className="space-y-3">
        {items.map((it, n) => {
          const on = a?.id === it.id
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
                  aria-label={`Item ${n + 1} name`}
                  value={it.name}
                  placeholder="e.g. Denim jacket"
                  onChange={(e) => update(it.id, { name: e.target.value })}
                  className={`${inputCls} col-span-2 @xl:col-span-1`}
                />
                <button
                  type="button"
                  onClick={(e) => {
                    e.stopPropagation()
                    remove(it.id)
                  }}
                  aria-label={`Remove ${label(it, n)}`}
                  className="order-none grid h-11 place-items-center justify-self-end rounded-xl px-2 text-ink-muted transition hover:bg-white hover:text-ink @xl:order-last @xl:w-9"
                >
                  <XIcon width={18} height={18} />
                </button>
                <MoneyInput label={`${label(it, n)} price paid`} value={it.price} onChange={(v) => update(it.id, { price: v })} />
                <input
                  aria-label={`${label(it, n)} wears per month`}
                  inputMode="decimal"
                  value={it.perMonth}
                  onChange={(e) => update(it.id, { perMonth: cleanDecimal(e.target.value) })}
                  className={`${inputCls} tabular-nums`}
                />
                <input
                  aria-label={`${label(it, n)} years kept`}
                  inputMode="decimal"
                  value={it.years}
                  onChange={(e) => update(it.id, { years: cleanDecimal(e.target.value) })}
                  className={`${inputCls} tabular-nums`}
                />
              </div>
              <p className="px-3 pb-2.5 text-[12px] text-ink-muted @xl:hidden">Price · wears per month · years kept</p>
            </li>
          )
        })}
      </ul>
      <div className="mt-4 flex flex-wrap items-center gap-3">
        <button type="button" onClick={add} className="inline-flex h-11 items-center gap-2 rounded-xl bg-ink px-4 text-[14px] font-medium text-white transition hover:bg-[#1e293b]">
          <PlusIcon width={16} height={16} /> Add an item
        </button>
        <button type="button" onClick={() => { const ex = EXAMPLES(); setItems(ex); setActiveId(ex[0].id) }} className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink">
          Reset example
        </button>
      </div>
      <p className="mt-5 text-[13px] leading-relaxed text-ink-muted">Tip: add several pieces to compare them. Select a row to see its result.</p>
    </div>
  )

  const result =
    a && a.cpw > 0 ? (
      <div>
        <ResultBig
          label={`${a.name || 'This item'} costs`}
          value={usd(a.cpw)}
          unit="per wear"
          sub={
            <p>
              <span className="font-semibold text-ink tabular-nums">{Math.round(a.wears)}</span> wears over {num(a.years)} year{num(a.years) === 1 ? '' : 's'} for{' '}
              <span className="tabular-nums">{usd(num(a.price), 0)}</span>
            </p>
          }
        />
        {r.ranked.length > 1 && (
          <div className="mt-8">
            <p className="text-[13px] font-medium text-ink-muted">Compared, lowest cost per wear first</p>
            <ul className="mt-3 space-y-3">
              {r.ranked.map((i) => (
                <li key={i.id}>
                  <div className="flex justify-between text-[14px]">
                    <span className={`truncate ${i.id === a.id ? 'font-semibold text-ink' : 'text-ink-soft'}`}>{i.name || 'Unnamed'}</span>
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
      <ResultBig label="Cost per wear" value="$0.00" sub={<p className="text-ink-muted">Enter a price and how often you wear it.</p>} />
    )

  const items_: string[] = []
  let headline = 'Add a piece of clothing above to see its cost per wear.'
  if (a && a.cpw > 0) {
    headline = `Your ${a.name || 'item'} works out to ${usd(a.cpw)} each time you wear it.`
    const toOne = Math.ceil(num(a.price) - a.wears)
    if (a.cpw > 1) items_.push(`Wear it ${toOne} more time${toOne === 1 ? '' : 's'} and it drops below $1 per wear.`)
    const best = r.ranked[0]
    if (best && best.id !== a.id) {
      const need = Math.ceil(num(a.price) / best.cpw)
      items_.push(`To match ${best.name || 'your best-value item'} at ${usd(best.cpw)} per wear, you would need to wear this ${need} times in total.`)
    }
    const yearsDouble = num(a.years) * 2
    items_.push(`Keeping it for ${yearsDouble} years instead of ${num(a.years)} would halve the cost to ${usd(a.cpw / 2)} per wear.`)
    items_.push('Cost per wear ignores care and repairs. Add those to the price for a fuller picture.')
  }

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {a && a.cpw > 0 && <MobileSummary>{a.name || 'Item'}: {usd(a.cpw)} per wear</MobileSummary>}
      <InsightCard headline={headline} items={items_} />
    </>
  )
}
