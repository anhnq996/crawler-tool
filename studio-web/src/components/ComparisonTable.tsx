import { CheckIcon, MinusIcon, XIcon } from './Icons'

export type Cell = { mark: 'yes' | 'no' | 'partial'; text: string } | string
export type Column = { name: string; note?: string; highlight?: boolean }
export type Row = { label: string; cells: Cell[] }

type Props = {
  caption: string
  columns: Column[]
  rows: Row[]
  accent?: string
  accentSoft?: string
  payOnceLabel?: string
}

const markStyles = {
  yes: { Icon: CheckIcon, cls: 'bg-[#e6f4ea] text-[#15803d]' },
  no: { Icon: XIcon, cls: 'bg-[#fdecec] text-[#b42318]' },
  partial: { Icon: MinusIcon, cls: 'bg-[#f1f5f9] text-ink-muted' },
}

/** Semantic <table> with caption and scoped headers. Scrolls horizontally on narrow screens with a sticky first column. */
export default function ComparisonTable({
  caption,
  columns,
  rows,
  accent = '#1D4ED8',
  accentSoft = '#E8EEFC',
  payOnceLabel = 'Pay once',
}: Props) {
  return (
    <div className="overflow-x-auto rounded-[24px] bg-white shadow-[0_0_0_1px_var(--color-line)]">
      <table className="w-full border-collapse text-left" style={{ minWidth: 180 + columns.length * 150 }}>
        <caption className="sr-only">{caption}</caption>
        <thead>
          <tr>
            <td className="sticky left-0 z-10 w-[34%] bg-white p-4 @3xl:p-6" />
            {columns.map((c) => (
              <th
                key={c.name}
                scope="col"
                className="p-4 align-bottom @3xl:p-6"
                style={c.highlight ? { background: accentSoft } : undefined}
              >
                {c.highlight && (
                  <span className="mb-2 inline-block rounded-full px-2 py-0.5 text-[11px] font-semibold tracking-wide text-white uppercase" style={{ background: accent }}>
                    {payOnceLabel}
                  </span>
                )}
                <span className="block text-[15px] font-semibold text-ink @3xl:text-[17px]">{c.name}</span>
                {c.note && <span className="mt-0.5 block text-[13px] font-normal text-ink-muted">{c.note}</span>}
              </th>
            ))}
          </tr>
        </thead>
        <tbody>
          {rows.map((r) => (
            <tr key={r.label} className="border-t border-line">
              <th scope="row" className="sticky left-0 z-10 bg-white p-4 text-[14px] font-medium text-ink @3xl:p-6 @3xl:text-[15px]">
                {r.label}
              </th>
              {r.cells.map((cell, i) => {
                const col = columns[i]
                return (
                  <td key={i} className="p-4 text-[14px] text-ink-soft @3xl:p-6 @3xl:text-[15px]" style={col?.highlight ? { background: accentSoft } : undefined}>
                    {typeof cell === 'string' ? (
                      <span className={col?.highlight ? 'font-semibold text-ink' : ''}>{cell}</span>
                    ) : (
                      <span className="inline-flex items-center gap-2.5">
                        <span className={`grid size-6 shrink-0 place-items-center rounded-full ${markStyles[cell.mark].cls}`}>
                          {(() => {
                            const I = markStyles[cell.mark].Icon
                            return <I width={13} height={13} strokeWidth={2.75} />
                          })()}
                        </span>
                        <span className={col?.highlight ? 'font-medium text-ink' : ''}>{cell.text}</span>
                      </span>
                    )}
                  </td>
                )
              })}
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  )
}
