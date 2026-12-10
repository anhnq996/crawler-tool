import { StarIcon } from './Icons'
import { interpolate } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

type Props = { rating: number; count?: string; displayCount?: string; className?: string; ui?: UiMessages }

/** Fractional star rating. Screen readers get one plain sentence. */
export default function StarRating({ rating, count, displayCount, className = '', ui = enUi }: Props) {
  const stars = [0, 1, 2, 3, 4]
  const label = count
    ? interpolate(ui.common.ratedOutOfFiveCount, { rating, count })
    : interpolate(ui.common.ratedOutOfFive, { rating })

  return (
    <p className={`flex items-center gap-2 ${className}`}>
      <span className="sr-only">{label}</span>
      <span aria-hidden className="relative inline-flex">
        <span className="flex gap-0.5 text-line-strong">
          {stars.map((i) => (
            <StarIcon key={i} width={15} height={15} />
          ))}
        </span>
        <span className="absolute inset-0 flex gap-0.5 overflow-hidden text-[#F5A524]" style={{ width: `${(rating / 5) * 100}%` }}>
          {stars.map((i) => (
            <StarIcon key={i} width={15} height={15} className="shrink-0" />
          ))}
        </span>
      </span>
      <span aria-hidden className="text-[14px] font-semibold text-ink">
        {rating.toFixed(1)}
      </span>
      {(displayCount ?? count) && (
        <span aria-hidden className="text-[13px] text-ink-muted">
          ({displayCount ?? count})
        </span>
      )}
    </p>
  )
}
