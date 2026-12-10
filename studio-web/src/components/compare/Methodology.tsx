import Link from 'next/link'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

export type MethodologyContent = {
  reviewed: string
  method: string
  disclosure: string
  sources: { label: string; href: string }[]
  corrections: { label: string; href: string }
}

/** "How we compared" box: review date, method, disclosure, sources, corrections. */
export default function Methodology({ content, id, ui = enUi }: { content: MethodologyContent; id: string; ui?: UiMessages }) {
  return (
    <section id={id} aria-labelledby={`${id}-h`} className="scroll-mt-24 rounded-[20px] bg-canvas p-6 ring-1 ring-line @3xl:p-8">
      <h2 id={`${id}-h`} className="text-[20px] font-semibold tracking-[-0.015em] text-ink">
        {ui.common.howWeCompared}
      </h2>
      <dl className="mt-5 grid gap-5 text-[15px] leading-relaxed @xl:grid-cols-[140px_1fr] @xl:gap-x-6">
        <dt className="font-medium text-ink">{ui.common.lastReviewed}</dt>
        <dd className="-mt-4 text-ink-soft @xl:mt-0">{content.reviewed}</dd>
        <dt className="font-medium text-ink">{ui.common.method}</dt>
        <dd className="-mt-4 text-ink-soft @xl:mt-0">{content.method}</dd>
        <dt className="font-medium text-ink">{ui.common.disclosure}</dt>
        <dd className="-mt-4 text-ink-soft @xl:mt-0">{content.disclosure}</dd>
        <dt className="font-medium text-ink">{ui.common.sources}</dt>
        <dd className="-mt-4 @xl:mt-0">
          <ul className="space-y-1">
            {content.sources.map((s) => (
              <li key={s.label}>
                <a href={s.href} rel="nofollow noopener" className="text-ink-soft underline decoration-line-strong underline-offset-4 hover:text-ink">
                  {s.label}
                </a>
              </li>
            ))}
          </ul>
        </dd>
      </dl>
      <p className="mt-6 border-t border-line pt-5 text-[14px] text-ink-muted">
        {ui.common.spottedOutOfDate}{' '}
        <Link href={content.corrections.href} className="font-medium text-ink underline decoration-line-strong underline-offset-4">
          {content.corrections.label}
        </Link>
      </p>
    </section>
  )
}
