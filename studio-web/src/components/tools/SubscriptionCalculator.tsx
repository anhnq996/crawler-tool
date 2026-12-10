'use client'

import { useEffect, useMemo, useRef, useState } from 'react'
import { PlusIcon, XIcon } from '../Icons'
import { InsightCard, MobileSummary, MoneyInput, ResultBig, ToolPanel, inputCls, num, renderTemplate, usd } from './ToolUI'
import { useI18n } from '@/i18n/I18nProvider'
import { interpolate } from '@/i18n/config'

type Cycle = 'weekly' | 'monthly' | 'quarterly' | 'yearly'
type Sub = { id: number; name: string; price: string; cycle: Cycle; trial: boolean; trialEnds: string }

const PER_MONTH: Record<Cycle, number> = { weekly: 52 / 12, monthly: 1, quarterly: 1 / 3, yearly: 1 / 12 }
const BAR_COLORS = ['#1D4ED8', '#3B6FE6', '#6E95EE', '#A3BCF5', '#15803D', '#4FA36C', '#CBD5E1']

const inDays = (d: number) => new Date(Date.now() + d * 86400000).toISOString().slice(0, 10)
const daysUntil = (iso: string, todayMs: number | null) =>
  iso && todayMs !== null ? Math.ceil((new Date(iso + 'T23:59:59').getTime() - todayMs) / 86400000) : Infinity

const buildInitialExamples = (names: string[], fillDates = false): Sub[] => [
  { id: 1, name: names[0] ?? 'Video streaming', price: '15.49', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 2, name: names[1] ?? 'Music', price: '10.99', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 3, name: names[2] ?? 'Cloud storage', price: '2.99', cycle: 'monthly', trial: false, trialEnds: '' },
  { id: 4, name: names[3] ?? 'News app', price: '79.99', cycle: 'yearly', trial: false, trialEnds: '' },
  { id: 5, name: names[4] ?? 'Fitness app', price: '12.99', cycle: 'monthly', trial: true, trialEnds: fillDates ? inDays(6) : '' },
  { id: 6, name: names[5] ?? 'Photo editor', price: '4.99', cycle: 'weekly', trial: true, trialEnds: fillDates ? inDays(12) : '' },
]

export default function SubscriptionCalculator() {
  const { ui } = useI18n()
  const tw = ui.toolWidgets.subscriptionCalc
  const [subs, setSubs] = useState<Sub[]>(() => buildInitialExamples(tw.examples, false))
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
    setSubs(buildInitialExamples(tw.examples, true))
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
        <span>{tw.colService}</span>
        <span>{tw.colPrice}</span>
        <span>{tw.colBilled}</span>
        <span>{tw.colFreeTrial}</span>
        <span />
      </div>
      <ul className="space-y-3">
        {subs.map((s, i) => {
          const fallbackName = interpolate(tw.serviceFallback, { index: i + 1 })
          const displayName = s.name || fallbackName
          const dLeft = daysUntil(s.trialEnds, todayMs)
          return (
            <li key={s.id} className="rounded-2xl ring-1 ring-line @xl:rounded-none @xl:ring-0">
              <div className="grid grid-cols-2 gap-2.5 p-3 @xl:grid-cols-[minmax(0,1fr)_120px_150px_88px_36px] @xl:gap-3 @xl:p-0">
                <input
                  id={`name-${s.id}`}
                  aria-label={interpolate(tw.serviceNameAria, { index: i + 1 })}
                  value={s.name}
                  placeholder={tw.servicePlaceholder}
                  onChange={(e) => update(s.id, { name: e.target.value })}
                  className={`${inputCls} col-span-2 @xl:col-span-1`}
                />
                <MoneyInput
                  id={`price-${s.id}`}
                  label={interpolate(tw.priceAria, { name: displayName })}
                  value={s.price}
                  onChange={(v) => update(s.id, { price: v })}
                />
                <select
                  aria-label={interpolate(tw.cycleAria, { name: displayName })}
                  value={s.cycle}
                  onChange={(e) => update(s.id, { cycle: e.target.value as Cycle })}
                  className={`${inputCls} appearance-none bg-[url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' fill='none' stroke='%2364748B' stroke-width='1.8'%3E%3Cpath d='M3 4.5l3 3 3-3'/%3E%3C/svg%3E")] bg-[right_12px_center] bg-no-repeat pr-8`}
                >
                  {(Object.keys(tw.cycles) as Cycle[]).map((c) => (
                    <option key={c} value={c}>
                      {tw.cycles[c]}
                    </option>
                  ))}
                </select>
                <button
                  type="button"
                  aria-pressed={s.trial}
                  onClick={() => update(s.id, { trial: !s.trial, trialEnds: s.trialEnds || inDays(7) })}
                  className={`h-11 rounded-xl text-[14px] font-medium ring-1 transition ${s.trial ? 'bg-savings-soft text-savings ring-savings/30' : 'bg-white text-ink-muted ring-line hover:text-ink'}`}
                >
                  {s.trial ? tw.trialOn : tw.trialOff}
                </button>
                <button
                  type="button"
                  onClick={() => remove(s.id)}
                  aria-label={interpolate(tw.removeAria, { name: displayName })}
                  className="grid h-11 place-items-center justify-self-end rounded-xl text-ink-muted transition hover:bg-canvas hover:text-ink @xl:w-9"
                >
                  <XIcon width={18} height={18} />
                </button>
              </div>
              {s.trial && (
                <div className="flex flex-wrap items-center gap-x-3 gap-y-2 border-t border-line px-3 py-2.5 @xl:mt-2 @xl:ml-1 @xl:rounded-xl @xl:border-0 @xl:bg-savings-soft/50 @xl:px-3">
                  <label htmlFor={`trial-${s.id}`} className="text-[13px] font-medium text-savings">
                    {tw.trialEndsLabel}
                  </label>
                  <input
                    id={`trial-${s.id}`}
                    type="date"
                    value={s.trialEnds}
                    onChange={(e) => update(s.id, { trialEnds: e.target.value })}
                    className="h-9 rounded-lg bg-white px-2.5 text-[14px] text-ink ring-1 ring-line outline-none focus:ring-2 focus:ring-savings focus-visible:outline-none"
                  />
                  {Number.isFinite(dLeft) && dLeft >= 0 && (
                    <span className="text-[13px] text-ink-muted">
                      {interpolate(dLeft === 1 ? tw.convertsSingle : tw.convertsPlural, { days: dLeft })}
                    </span>
                  )}
                </div>
              )}
            </li>
          )
        })}
      </ul>

      <div className="mt-4 flex flex-wrap items-center gap-3">
        <button
          type="button"
          onClick={() => add()}
          className="inline-flex h-11 items-center gap-2 rounded-xl bg-ink px-4 text-[14px] font-medium text-white transition hover:bg-[#1e293b]"
        >
          <PlusIcon width={16} height={16} /> {tw.addButton}
        </button>
        <button type="button" onClick={() => setSubs([])} className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink">
          {tw.clearAll}
        </button>
        <button type="button" onClick={resetExamples} className="h-11 rounded-xl px-3 text-[14px] font-medium text-ink-muted hover:text-ink">
          {tw.resetExample}
        </button>
      </div>

      <div className="mt-6 border-t border-line pt-5">
        <p className="text-[13px] font-medium text-ink-muted">{tw.quickAddLabel}</p>
        <div className="mt-2.5 flex flex-wrap gap-2">
          {tw.quickAdd.map((q) => (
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
        <ResultBig label={tw.youSpendAbout} value="$0" unit={tw.perYearUnit} />
        <p className="mt-4 text-[15px] text-ink-muted">{tw.emptyHint}</p>
      </div>
    ) : (
      <div>
        <ResultBig
          label={tw.youSpendAbout}
          value={usd(r.yearly, 0)}
          unit={tw.perYearUnit}
          sub={
            <p>
              {renderTemplate(tw.monthlyDailyLine, {
                monthly: <span className="font-semibold text-ink tabular-nums">{usd(r.monthly)}</span>,
                daily: <span className="tabular-nums">{usd(r.daily)}</span>,
              })}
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
                  {s.name || tw.unnamed}
                  {s.trial && <span className="ml-1.5 text-[12px] font-medium text-savings">{tw.trialTag}</span>}
                </span>
                <span className="font-medium text-ink tabular-nums">{interpolate(tw.perYrShort, { amount: usd(s.monthly * 12, 0) })}</span>
              </li>
            ))}
            {r.sorted.length > 5 && <li className="pl-5 text-[13px] text-ink-muted">{interpolate(tw.moreItems, { count: r.sorted.length - 5 })}</li>}
          </ul>
        </div>
        {r.trials.length > 0 && (
          <p className="mt-6 rounded-2xl bg-white p-4 text-[14px] leading-relaxed text-ink-soft ring-1 ring-savings/25">
            {renderTemplate(r.trials.length === 1 ? tw.saveTrialsSingle : tw.saveTrialsPlural, {
              count: r.trials.length,
              amount: <span className="font-semibold text-savings tabular-nums">{usd(r.trialsYearly, 0)}</span>,
            })}
          </p>
        )}
      </div>
    )

  const insights: string[] = []
  if (r.trialsSoon.length) {
    const trialsAdd = usd(r.trialsSoon.reduce((a, s) => a + s.monthly * 12, 0), 0)
    insights.push(
      interpolate(r.trialsSoon.length === 1 ? tw.insightTrialsSingle : tw.insightTrialsPlural, {
        count: r.trialsSoon.length,
        amount: trialsAdd,
      }),
    )
  }
  if (r.sorted[0]) {
    insights.push(
      interpolate(tw.insightBiggest, {
        name: r.sorted[0].name || tw.insightUnnamedService,
        amount: usd(r.sorted[0].monthly * 12, 0),
      }),
    )
  }
  if (r.weekly) {
    insights.push(
      interpolate(tw.insightWeekly, {
        weekPrice: usd(num(r.weekly.price)),
        monthPrice: usd(r.weekly.monthly),
      }),
    )
  }
  if (r.hasYearly) insights.push(tw.insightYearly)
  insights.push(tw.insightCheckStatements)

  const headline =
    r.monthly > 0
      ? r.trialsSoon.length > 0
        ? interpolate(r.trialsSoon.length === 1 ? tw.headlineFullWithTrialsSingle : tw.headlineFullWithTrialsPlural, {
            yearly: usd(r.yearly, 0),
            count: r.trialsSoon.length,
          })
        : interpolate(tw.headlineFull, { yearly: usd(r.yearly, 0) })
      : tw.headlineEmpty

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {r.monthly > 0 && (
        <MobileSummary>
          {interpolate(tw.mobileSummary, { monthly: usd(r.monthly), yearly: usd(r.yearly, 0) })}
        </MobileSummary>
      )}
      <InsightCard headline={headline} items={r.monthly > 0 ? insights : []} />
    </>
  )
}
