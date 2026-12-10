import { StarIcon } from './Icons'

type Props = { rating: number; count?: string; className?: string }

/** Fractional star rating. Screen readers get one plain sentence. */
export default function StarRating({ rating, count, className = '' }: Props) {
  const stars = [0, 1, 2, 3, 4]
  return (
    <p className={`flex items-center gap-2 ${className}`}>
      <span className="sr-only">
        Rated {rating} out of 5{count ? ` from ${count} App Store ratings` : ''}
      </span>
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
      {count && (
        <span aria-hidden className="text-[13px] text-ink-muted">
          ({count})
        </span>
      )}
    </p>
  )
}
