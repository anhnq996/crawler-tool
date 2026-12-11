'use client'

import { useEffect, useMemo, useState } from 'react'
import { CalendarIcon } from '../Icons'
import { Field, InsightCard, MoneyInput, ResultBig, ToolPanel, cleanDecimal, inputCls, num, renderTemplate, usd } from './ToolUI'
import { useI18n } from '@/i18n/I18nProvider'
import { getLanguageOption, interpolate } from '@/i18n/config'

type Preset = '3d' | '7d' | '14d' | '30d' | '1m' | 'custom'
type Channel = 'apple' | 'google' | 'web'

const PRESETS: { id: Preset; days?: number; months?: number }[] = [
  { id: '3d', days: 3 },
  { id: '7d', days: 7 },
  { id: '14d', days: 14 },
  { id: '30d', days: 30 },
  { id: '1m', months: 1 },
  { id: 'custom' },
]

const CHANNEL_IDS: Channel[] = ['apple', 'google', 'web']

const addDays = (date: Date, days: number) => {
  return new Date(date.getFullYear(), date.getMonth(), date.getDate() + days)
}

const addMonths = (date: Date, months: number) => {
  const targetMonth = date.getMonth() + months
  const d = new Date(date.getFullYear(), targetMonth, date.getDate())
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

const fmtDate = (d: Date, bcpTag: string) =>
  d.toLocaleDateString(bcpTag, { weekday: 'short', month: 'short', day: 'numeric', year: 'numeric' })

const fmtIcsDate = (d: Date) => toIsoDate(d).replace(/-/g, '')

export default function FreeTrialCalculator() {
  const { locale, ui } = useI18n()
  const tw = ui.toolWidgets.freeTrial
  const bcpTag = getLanguageOption(locale).hreflang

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

    const chCopy = tw.channels[channel]
    const cancelBy = addDays(endDate, -1)
    const [ty, tm, td] = todayIso.split('-').map(Number)
    const today = new Date(ty, tm - 1, td)
    const daysLeft = Math.round((endDate.getTime() - today.getTime()) / 86400000)
    const cancelDaysLeft = Math.round((cancelBy.getTime() - today.getTime()) / 86400000)
    const monthlyCost = num(price)

    return { start, endDate, cancelBy, chNote: chCopy.note, daysLeft, cancelDaysLeft, monthlyCost }
  }, [startDate, preset, customDays, channel, price, todayIso, tw])

  const downloadIcs = () => {
    if (!r) return
    const name = service.trim() || tw.icsFallbackName
    const dtStart = fmtIcsDate(r.cancelBy)
    const dtEnd = fmtIcsDate(addDays(r.cancelBy, 1))
    const ics = [
      'BEGIN:VCALENDAR',
      'VERSION:2.0',
      'PRODID:-//HelpfulBench//Free Trial Calculator//EN',
      'BEGIN:VEVENT',
      `UID:subward-trial-${dtStart}@helpfulbench.com`,
      `DTSTART;VALUE=DATE:${dtStart}`,
      `DTEND;VALUE=DATE:${dtEnd}`,
      `SUMMARY:${interpolate(tw.icsSummary, { name })}`,
      `DESCRIPTION:${interpolate(tw.icsDescription, { date: fmtDate(r.endDate, bcpTag), note: r.chNote })}`,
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
        <Field label={tw.serviceLabel} htmlFor="ft-service">
          <input
            id="ft-service"
            value={service}
            placeholder={tw.servicePlaceholder}
            onChange={(e) => setService(e.target.value)}
            className={inputCls}
          />
        </Field>
        <Field label={tw.startDateLabel} htmlFor="ft-start">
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
        <p className="mb-2 text-[14px] font-medium text-ink">{tw.trialLengthLabel}</p>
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
                {tw.presets[p.id]}
              </button>
            )
          })}
        </div>
        {preset === 'custom' && (
          <div className="mt-3 max-w-[200px]">
            <Field label={tw.customDaysLabel} htmlFor="ft-custom-days">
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
        <Field label={tw.channelLabel} htmlFor="ft-channel">
          <select
            id="ft-channel"
            value={channel}
            onChange={(e) => setChannel(e.target.value as Channel)}
            className={`${inputCls} appearance-none bg-[url("data:image/svg+xml,%3Csvg xmlns='http://www.w3.org/2000/svg' width='12' height='12' fill='none' stroke='%2364748B' stroke-width='1.8'%3E%3Cpath d='M3 4.5l3 3 3-3'/%3E%3C/svg%3E")] bg-[right_12px_center] bg-no-repeat pr-8`}
          >
            {CHANNEL_IDS.map((cid) => (
              <option key={cid} value={cid}>
                {tw.channels[cid].label}
              </option>
            ))}
          </select>
        </Field>
        <Field label={tw.priceLabel} htmlFor="ft-price" hint={tw.priceHint}>
          <MoneyInput id="ft-price" label={tw.priceAria} value={price} onChange={setPrice} />
        </Field>
      </div>
    </div>
  )

  const result = r ? (
    <div>
      <p className="text-[14px] font-medium text-ink-soft">{tw.safeCancelDate}</p>
      <p className="mt-2 text-[32px] leading-[1.08] font-semibold tracking-[-0.03em] text-ink @xl:text-[36px]">
        {fmtDate(r.cancelBy, bcpTag)}
      </p>
      <p className="mt-2 text-[14px] text-ink-muted">
        {r.cancelDaysLeft > 0
          ? interpolate(r.cancelDaysLeft === 1 ? tw.daysFromTodaySingle : tw.daysFromTodayPlural, { days: r.cancelDaysLeft })
          : r.cancelDaysLeft === 0
            ? tw.cancelToday
            : interpolate(Math.abs(r.cancelDaysLeft) === 1 ? tw.passedDaysAgoSingle : tw.passedDaysAgoPlural, {
                days: Math.abs(r.cancelDaysLeft),
              })}
      </p>

      <div className="mt-6 rounded-2xl bg-white p-4 ring-1 ring-line">
        <div className="flex items-center justify-between text-[14px]">
          <span className="text-ink-muted">{tw.convertsOn}</span>
          <span className="font-semibold text-ink">{fmtDate(r.endDate, bcpTag)}</span>
        </div>
        {r.monthlyCost > 0 && (
          <div className="mt-2.5 flex items-center justify-between border-t border-line pt-2.5 text-[14px]">
            <span className="text-ink-muted">{tw.chargeIfForgotten}</span>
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
        {tw.downloadIcsBtn}
      </button>
    </div>
  ) : (
    <ResultBig label={tw.safeCancelFallbackLabel} value="—" sub={<p className="text-ink-muted">{tw.safeCancelFallbackHint}</p>} />
  )

  const insights = r
    ? [
        r.chNote,
        interpolate(tw.insightTimeline, { startDate: fmtDate(r.start, bcpTag), endDate: fmtDate(r.endDate, bcpTag) }),
        tw.insightIphoneKeep,
        r.monthlyCost > 0
          ? interpolate(tw.insightAvoidCharge, { cancelBy: fmtDate(r.cancelBy, bcpTag), amount: usd(r.monthlyCost) })
          : tw.insightEnterPrice,
      ]
    : []

  const svcName = service.trim() || tw.fallbackService

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      {r && (
        <InsightCard
          tone={r.cancelDaysLeft <= 0 ? 'warning' : undefined}
          headline={
            r.cancelDaysLeft <= 0
              ? interpolate(tw.headlineUrgent, { name: svcName })
              : renderTemplate(tw.headlineSafe, {
                  name: svcName,
                  date: <span style={{ color: 'var(--accent)' }}>{fmtDate(r.cancelBy, bcpTag)}</span>,
                })
          }
          items={insights}
        />
      )}
    </>
  )
}
