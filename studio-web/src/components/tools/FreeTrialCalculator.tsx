'use client'

import { useEffect, useMemo, useState } from 'react'
import { CalendarIcon } from '../Icons'
import { Field, InsightCard, MoneyInput, ResultBig, ToolPanel, cleanDecimal, inputCls, num, usd } from './ToolUI'

type Preset = '3d' | '7d' | '14d' | '30d' | '1m' | 'custom'
type Channel = 'apple' | 'google' | 'web'

const PRESETS: { id: Preset; label: string; days?: number; months?: number }[] = [
  { id: '3d', label: '3 days', days: 3 },
  { id: '7d', label: '7 days', days: 7 },
  { id: '14d', label: '14 days', days: 14 },
  { id: '30d', label: '30 days', days: 30 },
  { id: '1m', label: '1 month', months: 1 },
  { id: 'custom', label: 'Custom days' },
]

const CHANNELS: { id: Channel; label: string; bufferDays: number; note: string }[] = [
  {
    id: 'apple',
    label: 'Apple App Store',
    bufferDays: 1,
    note: 'Apple requires canceling at least 24 hours before the renewal time.',
  },
  {
    id: 'google',
    label: 'Google Play',
    bufferDays: 1,
    note: 'Cancel at least 24 hours before the trial ends to avoid an automated charge.',
  },
  {
    id: 'web',
    label: 'Direct website',
    bufferDays: 1,
    note: 'Canceling a day early protects against UTC timezone rollovers.',
  },
]

const addDays = (date: Date, days: number) => {
  const d = new Date(date.getFullYear(), date.getMonth(), date.getDate() + days)
  return d
}

const addMonths = (date: Date, months: number) => {
  const targetMonth = date.getMonth() + months
  const d = new Date(date.getFullYear(), targetMonth, date.getDate())
  // Handle month-end overflow (e.g. Jan 31 + 1 month -> Feb 28)
  if (d.getMonth() !== ((targetMonth % 12) + 12) % 12) {
    return new Date(date.getFullYear(), targetMonth + 1, 0)
  }
  return d
}

const toIsoDate = (d: Date) => {
  const y = d.getFullYear()
  const m = String(d.getMonth() + 1).padStart(2, '0')
  const day = String(d.getDate()).padStart(2, '0')
  return `${y}-${m}-${day}`
}

const fmtDate = (d: Date) =>
  d.toLocaleDateString('en-US', { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' })

const fmtIcsDate = (d: Date) => toIsoDate(d).replace(/-/g, '')

export default function FreeTrialCalculator() {
  const [service, setService] = useState('Claude Pro')
  const [startDate, setStartDate] = useState('2026-12-10')
  const [preset, setPreset] = useState<Preset>('7d')
  const [customDays, setCustomDays] = useState('10')
  const [channel, setChannel] = useState<Channel>('apple')
  const [price, setPrice] = useState('20.00')
  const [todayIso, setTodayIso] = useState('2026-12-10')

  useEffect(() => {
    const today = toIsoDate(new Date())
    setStartDate(today)
    setTodayIso(today)
  }, [])

  const r = useMemo(() => {
    if (!startDate) return null
    const [y, m, day] = startDate.split('-').map(Number)
    if (!y || !m || !day) return null
    const start = new Date(y, m - 1, day)
    const p = PRESETS.find((x) => x.id === preset)!
    const endDate =
      p.id === 'custom'
        ? addDays(start, Math.max(1, Math.round(num(customDays) || 1)))
        : p.months
          ? addMonths(start, p.months)
          : addDays(start, p.days ?? 7)

    const ch = CHANNELS.find((c) => c.id === channel)!
    const cancelBy = addDays(endDate, -ch.bufferDays)
    const [ty, tm, td] = todayIso.split('-').map(Number)
    const today = new Date(ty, tm - 1, td)
    const daysLeft = Math.round((endDate.getTime() - today.getTime()) / 86400000)
    const cancelDaysLeft = Math.round((cancelBy.getTime() - today.getTime()) / 86400000)
    const monthlyCost = num(price)

    return { start, endDate, cancelBy, ch, daysLeft, cancelDaysLeft, monthlyCost }
  }, [startDate, preset, customDays, channel, price, todayIso])

  const downloadIcs = () => {
    if (!r) return
    const name = service.trim() || 'Free trial'
    const dtStart = fmtIcsDate(r.cancelBy)
    const dtEnd = fmtIcsDate(addDays(r.cancelBy, 1))
    const ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//HelpfulBench//Free Trial Calculator//EN',
      'BEGIN:VEVENT',
      `UID:kanso-trial-${dtStart}@helpfulbench.com`,
      `DTSTART;VALUE=DATE:${dtStart}`,
      `DTEND;VALUE=DATE:${dtEnd}`,
      `SUMMARY:Cancel ${name} free trial before it renews`,
      `DESCRIPTION:Trial ends ${fmtDate(r.endDate)}. ${r.ch.note}`,
      'END:VEVENT',
      'END:VCALENDAR',
    ].join('\r\n')
    const blob = new Blob([ics], { type: 'text/calendar;charset=utf-8' })
    const url = URL.createObjectURL(blob)
    const a = document.createElement('a')
    a.href = url
    a.download = `${name.toLowerCase().replace(/[^a-z0-9]+/g, '-') || 'trial'}-cancel-reminder.ics`
    a.click()
    URL.revokeObjectURL(url)
  }

  const inputs = (
    <div className="space-y-6">
      <div className="grid gap-4 @xl:grid-cols-2">
        <Field label="Service name (optional)" htmlFor="ft-service">
          <input
            id="ft-service"
            value={service}
            placeholder="e.g. Streaming or AI app"
            onChange={(e) => setService(e.target.value)}
            className={inputCls}
          />
        </Field>
        <Field label="Trial start date" htmlFor="ft-start">
          <input
            id="ft-start"
            type="date"
            value={startDate}
            onChange={(e) => setStartDate(e.target.value)}
            className={inputCls}
          />
        </Field>
      </div>

      <div>
        <p className="mb-2 text-[14px] font-medium text-ink">Trial length</p>
        <div className="flex flex-wrap gap-2">
          {PRESETS.map((p) => {
            const on = preset === p.id
            return (
              <button
                key={p.id}
                type="button"
                aria-pressed={on}
                onClick={() => setPreset(p.id)}
                className={`h-10 rounded-xl px-3.5 text-[14px] font-medium ring-1 transition ${
                  on ? 'bg-(--accent) text-white ring-(--accent)' : 'bg-canvas text-ink-soft ring-line hover:bg-white hover:text-ink'
                }`}
              >
                {p.label}
              </button>
            )
          })}
        </div>
        {preset === 'custom' && (
          <div className="mt-3 max-w-[200px]">
            <Field label="Number of days" htmlFor="ft-custom-days">
              <input
                id="ft-custom-days"
                inputMode="numeric"
                value={customDays}
                onChange={(e) => setCustomDays(cleanDecimal(e.target.value).replace(/\./g, '').slice(0, 3))}
                className={`${inputCls} tabular-nums`}
              />
            </Field>
          </div>
        )}
      </div>

      <div className="grid gap-4 @xl:grid-cols-2">
        <Field label="Where you signed up" htmlFor="ft-channel">
          <select
            id="ft-channel"
            value={channel}
            onChange={(e) => setChannel(e.target.value as Channel)}
            className={`${inputCls} appearance-none bg-[url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' fill='none' stroke='%2364748B' stroke-width='1.8'%3E%3Cpath d='M3 4.5l3 3 3-3'/%3E%3C/svg%3E")] bg-[right_12px_center] bg-no-repeat pr-8`}
          >
            {CHANNELS.map((c) => (
              <option key={c.id} value={c.id}>
                {c.label}
              </option>
            ))}
          </select>
        </Field>
        <Field label="Price after trial (optional)" htmlFor="ft-price" hint="Used to estimate renewal cost">
          <MoneyInput id="ft-price" label="Price after trial" value={price} onChange={setPrice} />
        </Field>
      </div>
    </div>
  )

  const result = r ? (
    <div>
      <p className="text-[14px] font-medium text-ink-soft">Safe date to cancel by</p>
      <p className="mt-2 text-[32px] leading-[1.08] font-semibold tracking-[-0.03em] text-ink @xl:text-[36px]">
        {fmtDate(r.cancelBy)}
      </p>
      <p className="mt-2 text-[14px] text-ink-muted">
        {r.cancelDaysLeft > 0
          ? `${r.cancelDaysLeft} day${r.cancelDaysLeft === 1 ? '' : 's'} from today`
          : r.cancelDaysLeft === 0
            ? 'Cancel today to avoid renewal'
            : `Passed ${Math.abs(r.cancelDaysLeft)} day${Math.abs(r.cancelDaysLeft) === 1 ? '' : 's'} ago`}
      </p>

      <div className="mt-6 rounded-2xl bg-white p-4 ring-1 ring-line">
        <div className="flex items-center justify-between text-[14px]">
          <span className="text-ink-muted">Trial converts on</span>
          <span className="font-semibold text-ink">{fmtDate(r.endDate)}</span>
        </div>
        {r.monthlyCost > 0 && (
          <div className="mt-2.5 flex items-center justify-between border-t border-line pt-2.5 text-[14px]">
            <span className="text-ink-muted">Charge if forgotten</span>
            <span className="font-semibold text-ink tabular-nums">{usd(r.monthlyCost)}</span>
          </div>
        )}
      </div>

      <button
        type="button"
        onClick={downloadIcs}
        className="mt-5 inline-flex h-11 w-full items-center justify-center gap-2 rounded-xl bg-ink px-4 text-[14px] font-medium text-white transition hover:bg-[#1e293b]"
      >
        <CalendarIcon width={16} height={16} />
        Download calendar reminder (.ics)
      </button>
    </div>
  ) : (
    <ResultBig label="Safe cancel date" value="—" sub={<p className="text-ink-muted">Choose a trial start date.</p>} />
  )

  const insights = r
    ? [
        r.ch.note,
        `Your trial starts ${fmtDate(r.start)} and automatically converts on ${fmtDate(r.endDate)}.`,
        'On iPhone, canceling a free trial immediately usually keeps access running until the trial end date — check the confirmation screen.',
        r.monthlyCost > 0
          ? `Canceling before ${fmtDate(r.cancelBy)} avoids an automatic ${usd(r.monthlyCost)} charge.`
          : 'Enter the post-trial price above to see what forgetting would cost.',
      ]
    : []

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {r && (
        <InsightCard
          tone={r.cancelDaysLeft <= 0 ? 'warning' : undefined}
          headline={
            r.cancelDaysLeft <= 0 ? (
              <>
                Cancel {service.trim() || 'this trial'} right away — the renewal window is already here.
              </>
            ) : (
              <>
                Cancel {service.trim() || 'this trial'} on or before{' '}
                <span style={{ color: 'var(--accent)' }}>{fmtDate(r.cancelBy)}</span>.
              </>
            )
          }
          items={insights}
        />
      )}
    </>
  )
}
