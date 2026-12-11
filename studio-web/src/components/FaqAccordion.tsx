'use client'

import { useId, useState } from 'react'
import { AnimatePresence, motion } from 'motion/react'
import { PlusIcon } from './Icons'
import { EASE_CALM, Reveal } from './MotionPrimitives'
import { useI18n } from '@/i18n/I18nProvider'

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

/** Accessible animated accordion with smooth height transitions + FAQPage JSON-LD. */
export default function FaqAccordion({ items, title, intro, withSchema = true, flush = false, id }: Props) {
  const { ui } = useI18n()
  const resolvedTitle = title ?? ui.common.faqTitle
  const titleId = useId()
  const baseId = useId()
  const [openIndex, setOpenIndex] = useState<number | null>(0)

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
        <Reveal y={18}>
          <h2 id={titleId} className={`leading-[1.15] font-semibold tracking-[-0.025em] text-ink ${flush ? 'text-[26px] @3xl:text-[32px]' : 'text-[28px] @3xl:text-[40px]'}`}>
            {resolvedTitle}
          </h2>
          {intro && <p className="mt-4 text-[17px] leading-relaxed text-ink-soft">{intro}</p>}
        </Reveal>

        <Reveal delay={0.08} y={18} className="border-t border-line">
          {items.map((item, idx) => {
            const isOpen = openIndex === idx
            const panelId = `${baseId}-panel-${idx}`
            return (
              <div key={item.q} className="border-b border-line transition-colors duration-200">
                <h3 id={`${baseId}-q-${idx}`} className="m-0">
                  <button
                    type="button"
                    aria-expanded={isOpen}
                    aria-controls={panelId}
                    onClick={() => setOpenIndex(isOpen ? null : idx)}
                    className="group flex w-full cursor-pointer items-center justify-between gap-6 py-5 text-left @3xl:py-6"
                  >
                    <span className="text-[17px] font-medium tracking-[-0.01em] text-ink transition-colors duration-200 group-hover:text-kanso @3xl:text-[18px]">
                      {item.q}
                    </span>
                    <motion.span
                      animate={{ rotate: isOpen ? 45 : 0 }}
                      transition={{ duration: 0.28, ease: EASE_CALM }}
                      className={`grid size-8 shrink-0 place-items-center rounded-full shadow-[0_0_0_1px_var(--color-line)] transition-colors duration-200 ${
                        isOpen ? 'bg-ink text-white shadow-none' : 'bg-white text-ink group-hover:shadow-[0_0_0_1px_var(--color-line-strong)]'
                      }`}
                    >
                      <PlusIcon width={16} height={16} />
                    </motion.span>
                  </button>
                </h3>
                <AnimatePresence initial={false}>
                  {isOpen && (
                    <motion.div
                      id={panelId}
                      initial={{ height: 0, opacity: 0 }}
                      animate={{ height: 'auto', opacity: 1 }}
                      exit={{ height: 0, opacity: 0 }}
                      transition={{ duration: 0.34, ease: EASE_CALM }}
                      className="overflow-hidden"
                    >
                      <p className="max-w-[640px] pr-12 pb-6 text-[16px] leading-relaxed text-ink-soft">{item.a}</p>
                    </motion.div>
                  )}
                </AnimatePresence>
              </div>
            )
          })}
        </Reveal>
      </div>
      {withSchema && <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />}
    </section>
  )
}
