'use client'

import { useEffect, useMemo, useRef, useState } from 'react'
import { PlusIcon, XIcon } from '../Icons'
import { InsightCard, MobileSummary, MoneyInput, ResultBig, ToolPanel, inputCls, num, usd } from './ToolUI'

type Cycle = 'weekly' | 'monthly' | 'quarterly' | 'yearly'
type Sub = { id: number; name: string; price: string; cycle: Cycle; trial: boolean; trialEnds: string }

const PER_MONTH: Record<Cycle, number> = { weekly: 52 / 12, monthly: 1, quarterly: 1 / 3, yearly: 1 / 12 }
const CYCLE_LABEL: Record<Cycle, string> = { weekly: 'Weekly', monthly: 'Monthly', quarterly: 'Every 3 months', yearly: 'Yearly' }
const QUICK_ADD = ['Video streaming', 'Music', 'Cloud storage', 'News', 'Fitness', 'VPN', 'Gaming', 'Meal kit']
const BAR_COLORS = ['#1D4ED8', '#3B6FE6', '#6E95EE', '#A3BCF5', '#15803D', '#4FA36C', '#CBD5E1']

const inDays = (d: number) => new Date(Date.now() + d * 86400000).toISOString().slice(0, 10)
const daysUntil = (iso: string, todayMs: number | null) =>
  iso && todayMs !== null ? Math.ceil((new Date(iso + 'T23:59:59').getTime() - todayMs) / 86400000) : Infinity

const INITIAL_EXAMPLES = (): Sub[] => [
  { id: 1, name: 'Video streaming', price: '15.49', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 2, name: 'Music', price: '10.99', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 3, name: 'Cloud storage', price: '2.99', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 4, name: 'News app', price: '79.99', cycle: 'yearly', trial: false, trialEnds: '' },
  { id: 5, name: 'Fitness app', price: '12.99', cycle: 'monthly', trial: true, trialEnds: '' },
  { id: 6, name: 'Photo editor', price: '4.99', cycle: 'weekly', trial: true, trialEnds: '' },
]

export default function SubscriptionCalculator() {
  const [subs, setSubs] = useState<Sub[]>(INITIAL_EXAMPLES)
  const [todayMs, setTodayMs] = useState<number | null>(null)
  const nextIdRef = useRef(100)

  useEffect(() => {
    setTodayMs(Date.now())
    setSubs((prev) =>
      prev.map((s) => {
        if (s.id === 5 && !s.trialEnds) return { ...s, trialEnds: inDays(6) }
        if (s.id === 6 && !s.trialEnds) return { ...s, trialEnds: inDays(12) }
        return s
      }),
    )
  }, [])

  const resetExamples = () => {
    setSubs([
      { id: 1, name: 'Video streaming', price: '15.49', cycle: 'monthly', trial: false, trialEnds: '' },
      { id: 2, name: 'Music', price: '10.99', cycle: 'monthly', trial: false, trialEnds: '' },
      { id: 3, name: 'Cloud storage', price: '2.99', cycle: 'monthly', trial: false, trialEnds: '' },
      { id: 4, name: 'News app', price: '79.99', cycle: 'yearly', trial: false, trialEnds: '' },
      { id: 5, name: 'Fitness app', price: '12.99', cycle: 'monthly', trial: true, trialEnds: inDays(6) },
      { id: 6, name: 'Photo editor', price: '4.99', cycle: 'weekly', trial: true, trialEnds: inDays(12) },
    ])
  }

  const update = (id: number, patch: Partial<Sub>) => setSubs((s) => s.map((x) => (x.id === id ? { ...x, ...patch } : x)))
  const remove = (id: number) => setSubs((s) => s.filter((x) => x.id !== id))
  const add = (name = '') => {
    const id = nextIdRef.current++
    const row: Sub = { id, name, price: '', cycle: 'monthly', trial: false, trialEnds: '' }
    setSubs((s) => [...s, row])
    setTimeout(() => document.getElementById(name ? `price-${row.id}` : `name-${row.id}`)?.focus(), 0)
  }

  const r = useMemo(() => {
    const rows = subs.map((s) => ({ ...s, monthly: num(s.price) * PER_MONTH[s.cycle] })).filter((s) => s.monthly > 0)
    const monthly = rows.reduce((a, s) => a + s.monthly, 0)
    const trials = rows.filter((s) => s.trial)
    const trialsSoon = trials.filter((s) => {
      const d = daysUntil(s.trialEnds, todayMs)
      return d >= 0 && d <= 30
    })
    const sorted = [...rows].sort((a, b) => b.monthly - a.monthly)
    return {
      rows,
      sorted,
      monthly,
      yearly: monthly * 12,
      daily: (monthly * 12) / 365,
      trials,
      trialsSoon,
      trialsYearly: trials.reduce((a, s) => a + s.monthly * 12, 0),
      weekly: rows.find((s) => s.cycle === 'weekly'),
      hasYearly: rows.some((s) => s.cycle === 'yearly'),
    }
  }, [subs, todayMs])

  const inputs = (
    <div>
      <div className="mb-3 hidden grid-cols-[minmax(0,1fr)_120px_150px_88px_36px] gap-3 px-1 text-[13px] font-medium text-ink-muted @xl:grid">
        <span>Service</span>
        <span>Price</span>
        <span>Billed</span>
        <span>Free trial</span>
        <span />
      </div>
      <ul className="space-y-3">
        {subs.map((s, i) => (
          <li key={s.id} className="rounded-2xl ring-1 ring-line @xl:rounded-none @xl:ring-0">
            <div className="grid grid-cols-2 gap-2.5 p-3 @xl:grid-cols-[minmax(0,1fr)_120px_150px_88px_36px] @xl:gap-3 @xl:p-0">
              <input
                id={`name-${s.id}`}
                aria-label={`Service ${i + 1} name`}
                value={s.name}
                placeholder="e.g. Video streaming"
                onChange={(e) => update(s.id, { name: e.target.value })}
                className={`${inputCls} col-span-2 @xl:col-span-1`}
              />
              <MoneyInput id={`price-${s.id}`} label={`${s.name || `Service ${i + 1}`} price`} value={s.price} onChange={(v) => update(s.id, { price: v })} />
              <select
                aria-label={`${s.name || `Service ${i + 1}`} billing cycle`}
                value={s.cycle}
                onChange={(e) => update(s.id, { cycle: e.target.value as Cycle })}
                className={`${inputCls} appearance-none bg-[url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' fill='none' stroke='%2364748B' stroke-width='1.8'%3E%3Cpath d='M3 4.5l3 3 3-3'/%3E%3C/svg%3E")] bg-[right_12px_center] bg-no-repeat pr-8`}
              >
                {(Object.keys(CYCLE_LABEL) as Cycle[]).map((c) => (
                  <option key={c} value={c}>
                    {CYCLE_LABEL[c]}
                  </option>
                ))}
              </select>
              <button
                type="button"
                aria-pressed={s.trial}
                onClick={() => update(s.id, { trial: !s.trial, trialEnds: s.trialEnds || inDays(7) })}
                className={`h-11 rounded-xl text-[14px] font-medium ring-1 transition ${s.trial ? 'bg-savings-soft text-savings ring-savings/30' : 'bg-white text-ink-muted ring-line hover:text-ink'}`}
              >
                {s.trial ? 'Trial' : 'No trial'}
              </button>
              <button
                type="button"
                onClick={() => remove(s.id)}
                aria-label={`Remove ${s.name || `service ${i + 1}`}`}
                className="grid h-11 place-items-center justify-self-end rounded-xl text-ink-muted transition hover:bg-canvas hover:text-ink @xl:w-9"
              >
                <XIcon width={18} height={18} />
              </button>
            </div>
            {s.trial && (
              <div className="flex flex-wrap items-center gap-x-3 gap-y-2 border-t border-line px-3 py-2.5 @xl:mt-2 @xl:ml-1 @xl:rounded-xl @xl:border-0 @xl:bg-savings-soft/50 @xl:px-3">
                <label htmlFor={`trial-${s.id}`} className="text-[13px] font-medium text-savings">
                  Trial ends
                </label>
                <input
                  id={`trial-${s.id}`}
                  type="date"
                  value={s.trialEnds}
                  onChange={(e) => update(s.id, { trialEnds: e.target.value })}
                  className="h-9 rounded-lg bg-white px-2.5 text-[14px] text-ink ring-1 ring-line outline-none focus:ring-2 focus:ring-savings focus-visible:outline-none"
                />
                {Number.isFinite(daysUntil(s.trialEnds, todayMs)) && daysUntil(s.trialEnds, todayMs) >= 0 && (
                  <span className="text-[13px] text-ink-muted">
                    Converts to paid in {daysUntil(s.trialEnds, todayMs)} day{daysUntil(s.trialEnds, todayMs) === 1 ? '' : 's'}
                  </span>
                )}
              </div>
            )}
          </li>
        ))}
      </ul>

      <div className="mt-4 flex flex-wrap items-center gap-3">
        <button
          type="button"
          onClick={() => add()}
          className="inline-flex h-11 items-center gap-2 rounded-xl bg-ink px-4 text-[14px] font-medium text-white transition hover:bg-[#1e293b]"
        >
          <PlusIcon width={16} height={16} /> Add a subscription
        </button>
        <button type="button" onClick={() => setSubs([])} className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink">
          Clear all
        </button>
        <button type="button" onClick={resetExamples} className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink">
          Reset example
        </button>
      </div>

      <div className="mt-6 border-t border-line pt-5">
        <p className="text-[13px] font-medium text-ink-muted">Quick add</p>
        <div className="mt-2.5 flex flex-wrap gap-2">
          {QUICK_ADD.map((q) => (
            <button
              key={q}
              type="button"
              onClick={() => add(q)}
              className="rounded-full bg-canvas px-3 py-1.5 text-[13px] font-medium text-ink-soft ring-1 ring-line transition hover:bg-white hover:text-ink"
            >
              + {q}
            </button>
          ))}
        </div>
      </div>
    </div>
  )

  const result =
    r.monthly === 0 ? (
      <div className="flex h-full min-h-[200px] flex-col justify-center">
        <ResultBig label="You spend about" value="$0" unit="/ year" />
        <p className="mt-4 text-[15px] text-ink-muted">Add a service and its price to see your total.</p>
      </div>
    ) : (
      <div>
        <ResultBig
          label="You spend about"
          value={usd(r.yearly, 0)}
          unit="/ year"
          sub={
            <p>
              <span className="font-semibold text-ink tabular-nums">{usd(r.monthly)}</span> per month
              <span aria-hidden className="mx-2 text-line-strong">·</span>
              <span className="tabular-nums">{usd(r.daily)}</span> a day
            </p>
          }
        />
        <div className="mt-7">
          <div className="flex h-3 overflow-hidden rounded-full bg-white" aria-hidden>
            {r.sorted.map((s, i) => (
              <span key={s.id} style={{ width: `${(s.monthly / r.monthly) * 100}%`, background: BAR_COLORS[Math.min(i, BAR_COLORS.length - 1)] }} />
            ))}
          </div>
          <ul className="mt-4 space-y-2">
            {r.sorted.slice(0, 5).map((s, i) => (
              <li key={s.id} className="flex items-center gap-2.5 text-[14px]">
                <span aria-hidden className="size-2.5 shrink-0 rounded-full" style={{ background: BAR_COLORS[Math.min(i, BAR_COLORS.length - 1)] }} />
                <span className="min-w-0 flex-1 truncate text-ink-soft">
                  {s.name || 'Unnamed'}
                  {s.trial && <span className="ml-1.5 text-[12px] font-medium text-savings">trial</span>}
                </span>
                <span className="font-medium text-ink tabular-nums">{usd(s.monthly * 12, 0)}/yr</span>
              </li>
            ))}
            {r.sorted.length > 5 && <li className="pl-5 text-[13px] text-ink-muted">+ {r.sorted.length - 5} more</li>}
          </ul>
        </div>
        {r.trials.length > 0 && (
          <p className="mt-6 rounded-2xl bg-white p-4 text-[14px] leading-relaxed text-ink-soft ring-1 ring-savings/25">
            Cancel your {r.trials.length} trial{r.trials.length > 1 ? 's' : ''} before they convert and save{' '}
            <span className="font-semibold text-savings tabular-nums">{usd(r.trialsYearly, 0)} a year</span>.
          </p>
        )}
      </div>
    )

  const insights: string[] = []
  if (r.trialsSoon.length)
    insights.push(
      `${r.trialsSoon.length} free trial${r.trialsSoon.length > 1 ? 's end' : ' ends'} in the next 30 days. If ${r.trialsSoon.length > 1 ? 'they convert' : 'it converts'}, that adds ${usd(r.trialsSoon.reduce((a, s) => a + s.monthly * 12, 0), 0)} a year.`,
    )
  if (r.sorted[0]) insights.push(`Your biggest cost is ${r.sorted[0].name || 'one unnamed service'} at ${usd(r.sorted[0].monthly * 12, 0)} a year.`)
  if (r.weekly) insights.push(`Weekly billing adds up: ${usd(num(r.weekly.price))} a week is ${usd(r.weekly.monthly)} a month.`)
  if (r.hasYearly) insights.push('Yearly plans renew in one larger charge. Note the dates so they do not catch you by surprise.')
  insights.push('Prices here are what you entered. Check your App Store and bank statements for anything missing.')

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {r.monthly > 0 && (
        <MobileSummary>
          {usd(r.monthly)}/mo · {usd(r.yearly, 0)}/yr
        </MobileSummary>
      )}
      <InsightCard
        headline={
          r.monthly > 0 ? (
            <>
              That&rsquo;s {usd(r.yearly, 0)} a year
              {r.trialsSoon.length > 0 && (
                <span className="text-ink-muted">
                  {' '}
                  &mdash; and {r.trialsSoon.length} trial{r.trialsSoon.length > 1 ? 's end' : ' ends'} in the next 30 days.
                </span>
              )}
            </>
          ) : (
            'Add your subscriptions above to see where your money goes.'
          )
        }
        items={r.monthly > 0 ? insights : []}
      />
    </>
  )
}
