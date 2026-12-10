import { useId } from 'react'
import { PlusIcon } from './Icons'

export type FaqItem = { q: string; a: string }

type Props = {
  items: FaqItem[]
  title?: string
  intro?: string
  /** Emit FAQPage JSON-LD. Use once per page. */
  withSchema?: boolean
  /** Drop outer padding and the side-by-side layout, for use inside an article column. */
  flush?: boolean
  /** Section id, for in-page links. */
  id?: string
}

/** Native <details> accordion: answers stay in the DOM for crawlers, works without JS. */
export default function FaqAccordion({ items, title = 'Frequently asked questions', intro, withSchema = true, flush = false, id }: Props) {
  const titleId = useId()
  const schema = {
    '@context': 'https://schema.org',
    '@type': 'FAQPage',
    mainEntity: items.map((i) => ({ '@type': 'Question', name: i.q, acceptedAnswer: { '@type': 'Answer', text: i.a } })),
  }
  return (
    <section
      id={id}
      aria-labelledby={titleId}
      className={flush ? 'scroll-mt-24' : 'mx-auto max-w-[1200px] px-5 py-14 @3xl:px-10 @3xl:py-24'}
    >
      <div className={flush ? 'grid gap-6' : 'grid gap-10 @5xl:grid-cols-[360px_1fr] @5xl:gap-20'}>
        <div>
          <h2 id={titleId} className={`leading-[1.15] font-semibold tracking-[-0.025em] text-ink ${flush ? 'text-[26px] @3xl:text-[32px]' : 'text-[28px] @3xl:text-[40px]'}`}>
            {title}
          </h2>
          {intro && <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">{intro}</p>}
        </div>
        <div className="border-t border-line">
          {items.map((item) => (
            <details key={item.q} className="group border-b border-line">
              <summary className="flex cursor-pointer items-center justify-between gap-6 py-5 @3xl:py-6">
                <h3 className="text-[17px] font-medium tracking-[-0.01em] text-ink @3xl:text-[18px]">{item.q}</h3>
                <span className="grid size-8 shrink-0 place-items-center rounded-full bg-white text-ink shadow-[0_0_0_1px_var(--color-line)] transition-transform duration-200 group-open:rotate-45">
                  <PlusIcon width={16} height={16} />
                </span>
              </summary>
              <p className="max-w-[640px] pr-12 pb-6 text-[16px] leading-relaxed text-ink-soft">{item.a}</p>
            </details>
          ))}
        </div>
      </div>
      {withSchema && <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />}
    </section>
  )
}
