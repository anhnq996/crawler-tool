type Props = { className?: string; tone?: 'ink' | 'light' }

export default function Logo({ className = '', tone = 'ink' }: Props) {
  const color = tone === 'ink' ? 'text-ink' : 'text-white'
  return (
    <span className={`inline-flex items-center gap-2.5 ${color} ${className}`}>
      <svg width="26" height="26" viewBox="0 0 32 32" fill="none" aria-hidden>
        <rect x="4" y="9" width="24" height="5" rx="2.5" stroke="currentColor" strokeWidth="2.4" />
        <path d="M9 14v10M23 14v10M6 24h6M20 24h6" stroke="currentColor" strokeWidth="2.4" strokeLinecap="round" />
        <circle cx="25.5" cy="6.5" r="2.5" fill="#1D4ED8" />
      </svg>
      <span className="text-[17px] font-semibold tracking-[-0.02em]">
        Helpful<span className="font-normal opacity-65">Bench</span>
      </span>
    </span>
  )
}
