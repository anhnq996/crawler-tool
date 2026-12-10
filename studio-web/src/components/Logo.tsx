type Props = { className?: string; tone?: 'ink' | 'light' }

export default function Logo({ className = '', tone = 'ink' }: Props) {
  const color = tone === 'ink' ? 'text-ink' : 'text-white'
  return (
    <span className={`inline-flex items-center gap-2.5 ${color} ${className}`}>
      <svg width="26" height="26" viewBox="0 0 32 32" fill="none" aria-hidden>
        <path d="M25.5 9.2A12 12 0 1028 18" stroke="currentColor" strokeWidth="2.6" strokeLinecap="round" />
        <circle cx="26.2" cy="12.6" r="2.4" fill="#1D4ED8" />
      </svg>
      <span className="text-[17px] font-semibold tracking-[-0.02em]">
        Kanso <span className="font-normal opacity-60">Studio</span>
      </span>
    </span>
  )
}
