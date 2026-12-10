'use client'

import { useMemo, useState } from 'react'
import { Field, InsightCard, ResultBig, ToolPanel, cleanDecimal, num, renderTemplate, inputCls } from './ToolUI'
import { useI18n, type UiMessages } from '@/i18n/I18nProvider'
import { interpolate } from '@/i18n/config'

const CAT_META = [
  { key: 'normal', color: '#15803D', soft: '#E6F4EA' },
  { key: 'elevated', color: '#A16207', soft: '#FEF6DC' },
  { key: 'stage1', color: '#C2410C', soft: '#FDEDE4' },
  { key: 'stage2', color: '#B91C1C', soft: '#FCE8E8' },
  { key: 'crisis', color: '#7F1D1D', soft: '#F7DADA' },
] as const

type Key = (typeof CAT_META)[number]['key']
const ORDER: Key[] = ['normal', 'elevated', 'stage1', 'stage2', 'crisis']

const sysCat = (s: number): Key => (s > 180 ? 'crisis' : s >= 140 ? 'stage2' : s >= 130 ? 'stage1' : s >= 120 ? 'elevated' : 'normal')
const diaCat = (d: number): Key => (d > 120 ? 'crisis' : d >= 90 ? 'stage2' : d >= 80 ? 'stage1' : 'normal')
const worse = (a: Key, b: Key) => (ORDER.indexOf(a) >= ORDER.indexOf(b) ? a : b)

type BpCopy = UiMessages['toolWidgets']['bloodPressure']

/** Systolic (y) vs diastolic (x) zone chart. */
function ZoneChart({ s, d, valid, tw }: { s: number; d: number; valid: boolean; tw: BpCopy }) {
  const X0 = 40, X1 = 130, Y0 = 70, Y1 = 200
  const W = 300, H = 260
  const x = (v: number) => ((Math.min(Math.max(v, X0), X1) - X0) / (X1 - X0)) * W
  const y = (v: number) => H - ((Math.min(Math.max(v, Y0), Y1) - Y0) / (Y1 - Y0)) * H
  const rect = (dMax: number, sMax: number, fill: string) => <rect x={0} y={y(sMax)} width={x(dMax)} height={H - y(sMax)} fill={fill} />
  const c = Object.fromEntries(CAT_META.map((k) => [k.key, k.soft])) as Record<Key, string>
  return (
    <figure className="mt-6">
      <svg
        viewBox={`-30 -6 ${W + 40} ${H + 34}`}
        className="w-full"
        role="img"
        aria-label={valid ? interpolate(tw.chartAria, { sys: s, dia: d }) : tw.chartAriaDefault}
      >
        <rect x={0} y={0} width={W} height={H} fill={c.crisis} />
        {rect(120, 180, c.stage2)}
        {rect(90, 140, c.stage1)}
        {rect(80, 130, c.elevated)}
        {rect(80, 120, c.normal)}
        {[80, 90, 120].map((v) => (
          <g key={v}>
            <line x1={x(v)} x2={x(v)} y1={0} y2={H} stroke="white" strokeWidth={1.5} />
            <text x={x(v)} y={H + 16} fontSize={10} textAnchor="middle" fill="#64748B">{v}</text>
          </g>
        ))}
        {[120, 130, 140, 180].map((v) => (
          <g key={v}>
            <line x1={0} x2={W} y1={y(v)} y2={y(v)} stroke="white" strokeWidth={1.5} />
            <text x={-6} y={y(v) + 3.5} fontSize={10} textAnchor="end" fill="#64748B">{v}</text>
          </g>
        ))}
        <text x={W / 2} y={H + 30} fontSize={10} textAnchor="middle" fill="#64748B">{tw.diastolicAxis}</text>
        {valid && (
          <g>
            <circle cx={x(d)} cy={y(s)} r={11} fill="#0F172A" opacity={0.12} />
            <circle cx={x(d)} cy={y(s)} r={6} fill="#0F172A" stroke="white" strokeWidth={2.5} />
          </g>
        )}
      </svg>
      <figcaption className="mt-1 text-center text-[12px] text-ink-muted">{tw.systolicCaption}</figcaption>
    </figure>
  )
}

export default function BloodPressureChecker() {
  const { ui } = useI18n()
  const tw = ui.toolWidgets.bloodPressure
  const [sys, setSys] = useState('128')
  const [dia, setDia] = useState('82')
  const [age, setAge] = useState('')

  const cats = useMemo(
    () => CAT_META.map((m) => ({ ...m, ...tw.cats[m.key] })),
    [tw],
  )

  const r = useMemo(() => {
    const s = num(sys), d = num(dia), a = num(age)
    const valid = s >= 60 && s <= 260 && d >= 30 && d <= 160 && s > d
    const sk = sysCat(s), dk = diaCat(d)
    const key = worse(sk, dk)
    return {
      s,
      d,
      a,
      valid,
      key,
      cat: cats.find((c) => c.key === key)!,
      split: sk !== dk,
      sCat: cats.find((c) => c.key === sk)!,
      dCat: cats.find((c) => c.key === dk)!,
    }
  }, [sys, dia, age, cats])

  const numberInput = (id: string, value: string, set: (v: string) => void, placeholder: string) => (
    <input
      id={id}
      inputMode="numeric"
      autoComplete="off"
      value={value}
      placeholder={placeholder}
      onChange={(e) => set(cleanDecimal(e.target.value).slice(0, 3))}
      className={`${inputCls} h-14 text-[22px] font-semibold tabular-nums`}
    />
  )

  const inputs = (
    <div>
      <div className="grid grid-cols-2 gap-4 @xl:grid-cols-3">
        <Field label={tw.sysLabel} htmlFor="bp-sys" hint={tw.mmHg}>{numberInput('bp-sys', sys, setSys, '120')}</Field>
        <Field label={tw.diaLabel} htmlFor="bp-dia" hint={tw.mmHg}>{numberInput('bp-dia', dia, setDia, '80')}</Field>
        <div className="col-span-2 @xl:col-span-1">
          <Field label={tw.ageLabel} htmlFor="bp-age" hint={tw.yearsUnit}>{numberInput('bp-age', age, setAge, '45')}</Field>
        </div>
      </div>

      <div className="mt-8 overflow-x-auto">
        <table className="w-full min-w-[440px] border-collapse text-left text-[14px]">
          <caption className="mb-3 text-left text-[15px] font-semibold text-ink">{tw.tableCaption}</caption>
          <thead>
            <tr className="text-[12px] text-ink-muted">
              <th scope="col" className="pb-2 font-medium">{tw.colCategory}</th>
              <th scope="col" className="pb-2 font-medium">{tw.colSystolic}</th>
              <th scope="col" className="pb-2 font-medium"><span className="sr-only">{tw.colCombinedWith}</span></th>
              <th scope="col" className="pb-2 font-medium">{tw.colDiastolic}</th>
            </tr>
          </thead>
          <tbody>
            {cats.map((c) => {
              const on = r.valid && c.key === r.key
              return (
                <tr key={c.key} aria-current={on ? 'true' : undefined} className="border-t border-line" style={on ? { background: c.soft } : undefined}>
                  <th scope="row" className="py-2.5 pr-3 pl-2 font-medium text-ink">
                    <span className="flex items-center gap-2">
                      <span aria-hidden className="size-2.5 shrink-0 rounded-full" style={{ background: c.color }} />
                      {c.label}
                    </span>
                  </th>
                  <td className="py-2.5 pr-3 text-ink-soft tabular-nums">{c.sys}</td>
                  <td className="py-2.5 pr-3 text-[12px] text-ink-muted">{c.join}</td>
                  <td className="py-2.5 pr-2 text-ink-soft tabular-nums">{c.dia}</td>
                </tr>
              )
            })}
          </tbody>
        </table>
        <p className="mt-3 text-[12px] leading-relaxed text-ink-muted">{tw.sourceNote}</p>
      </div>
    </div>
  )

  const result = r.valid ? (
    <div>
      <p className="inline-flex items-center gap-2 rounded-full px-3 py-1 text-[13px] font-semibold" style={{ background: r.cat.soft, color: r.cat.color }}>
        <span aria-hidden className="size-2 rounded-full" style={{ background: r.cat.color }} />
        {r.cat.label}
      </p>
      <div className="mt-4">
        <ResultBig label={tw.yourReading} value={`${r.s}/${r.d}`} unit={tw.mmHg} />
      </div>
      <ZoneChart s={r.s} d={r.d} valid tw={tw} />
    </div>
  ) : (
    <div>
      <ResultBig label={tw.yourReading} value="–/–" unit={tw.mmHg} sub={<p className="text-ink-muted">{tw.invalidHint}</p>} />
      <ZoneChart s={0} d={0} valid={false} tw={tw} />
    </div>
  )

  const items: string[] = []
  if (r.valid) {
    if (r.key === 'crisis') items.push(tw.insightCrisis)
    if (r.split) items.push(interpolate(tw.insightSplit, { sCat: r.sCat.label, dCat: r.dCat.label }))
    items.push(tw.insightNotDiagnosis)
    items.push(tw.insightPosture)
    if (r.a > 0 && r.a < 18) items.push(tw.insightChild)
    else if (r.a >= 18) items.push(interpolate(tw.insightAdultAge, { age: Math.round(r.a) }))
    if (r.key === 'stage1' || r.key === 'stage2') items.push(tw.insightTalkDoctor)
  }

  const crisis = r.valid && r.key === 'crisis'
  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      <InsightCard
        tone={crisis ? 'warning' : undefined}
        headline={
          !r.valid
            ? tw.headlineEmpty
            : crisis
              ? interpolate(tw.headlineCrisis, { sys: r.s, dia: r.d })
              : renderTemplate(tw.headlineNormal, {
                  sys: r.s,
                  dia: r.d,
                  category: <span style={{ color: r.cat.color }}>{r.cat.label}</span>,
                })
        }
        items={items}
      />
    </>
  )
}
