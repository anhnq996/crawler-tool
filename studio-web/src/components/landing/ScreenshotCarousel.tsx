'use client'

import { useEffect, useRef, useState, type ReactNode } from 'react'
import { motion } from 'motion/react'
import DeviceFrame from './DeviceFrame'
import SectionHeader from '../SectionHeader'
import { ArrowRightIcon, ChevronLeftIcon } from '../Icons'
import { EASE_CALM } from '../MotionPrimitives'
import { interpolate } from '@/i18n/config'
import { useI18n } from '@/i18n/I18nProvider'

export type ScreenshotContent = {
  eyebrow?: string
  title: string
  intro?: string
  items: { title: string; caption: string; screen: ReactNode; dark?: boolean }[]
}

/** Scroll-snap carousel: swipe on touch, arrow buttons & active progress dots on desktop. */
export default function ScreenshotCarousel({ content, accentSoft }: { content: ScreenshotContent; accentSoft: string }) {
  const { ui } = useI18n()
  const track = useRef<HTMLUListElement>(null)
  const [activeIndex, setActiveIndex] = useState(0)
  const [canPrev, setCanPrev] = useState(false)
  const [canNext, setCanNext] = useState(content.items.length > 1)

  useEffect(() => {
    const el = track.current
    if (!el) return
    const sync = () => {
      const item = el.querySelector('li')
      const step = (item?.clientWidth ?? 260) + 24
      const idx = Math.round(el.scrollLeft / step)
      setActiveIndex(Math.min(content.items.length - 1, Math.max(0, idx)))
      setCanPrev(el.scrollLeft > 12)
      setCanNext(el.scrollLeft < el.scrollWidth - el.clientWidth - 12)
    }
    sync()
    el.addEventListener('scroll', sync, { passive: true })
    window.addEventListener('resize', sync)
    return () => {
      el.removeEventListener('scroll', sync)
      window.removeEventListener('resize', sync)
    }
  }, [content.items.length])

  const scroll = (dir: 1 | -1) => {
    const el = track.current
    if (!el) return
    const item = el.querySelector('li')
    el.scrollBy({ left: dir * ((item?.clientWidth ?? 260) + 24), behavior: 'smooth' })
  }

  const scrollToIndex = (index: number) => {
    const el = track.current
    if (!el) return
    const item = el.querySelector('li')
    const step = (item?.clientWidth ?? 260) + 24
    el.scrollTo({ left: index * step, behavior: 'smooth' })
  }

  return (
    <section aria-labelledby="shots-title" aria-roledescription="carousel" className="overflow-hidden border-y border-line bg-white py-20 @3xl:py-28">
      <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
        <div className="flex items-end justify-between gap-6">
          <SectionHeader id="shots-title" eyebrow={content.eyebrow} title={content.title} intro={content.intro} />
          <div className="mb-10 hidden shrink-0 gap-2 @3xl:mb-14 @3xl:flex">
            <button
              type="button"
              onClick={() => scroll(-1)}
              disabled={!canPrev}
              aria-label={ui.common.prevScreenshots}
              className="grid size-11 cursor-pointer place-items-center rounded-full text-ink ring-1 ring-line-strong transition-all duration-200 hover:bg-canvas active:scale-95 disabled:cursor-default disabled:opacity-35"
            >
              <ChevronLeftIcon />
            </button>
            <button
              type="button"
              onClick={() => scroll(1)}
              disabled={!canNext}
              aria-label={ui.common.nextScreenshots}
              className="grid size-11 cursor-pointer place-items-center rounded-full text-ink ring-1 ring-line-strong transition-all duration-200 hover:bg-canvas active:scale-95 disabled:cursor-default disabled:opacity-35"
            >
              <ArrowRightIcon />
            </button>
          </div>
        </div>
      </div>

      <ul
        ref={track}
        className="flex snap-x snap-mandatory scroll-px-5 gap-6 overflow-x-auto px-5 pb-4 [scrollbar-width:none] @3xl:scroll-px-10 @3xl:px-10 @[1280px]:px-[calc((100cqw-1200px)/2+40px)] @[1280px]:scroll-px-[calc((100cqw-1200px)/2+40px)]"
      >
        {content.items.map((s, i) => (
          <motion.li
            key={s.title}
            initial={{ opacity: 0, y: 20 }}
            whileInView={{ opacity: 1, y: 0 }}
            viewport={{ once: true, amount: 0.15 }}
            transition={{ duration: 0.56, delay: Math.min(i * 0.07, 0.3), ease: EASE_CALM }}
            className="group w-[220px] shrink-0 snap-start @3xl:w-[260px]"
          >
            <figure>
              <div
                className="flex justify-center overflow-hidden rounded-[28px] px-6 pt-8 pb-0 transition-shadow duration-300 group-hover:shadow-[0_20px_40px_-24px_rgba(15,23,42,0.22)]"
                style={{ background: accentSoft }}
              >
                <div className="h-[290px] w-full overflow-hidden @3xl:h-[350px]">
                  <div className="transition-transform duration-500 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:-translate-y-2">
                    <DeviceFrame className="w-full" dark={s.dark}>
                      {s.screen}
                    </DeviceFrame>
                  </div>
                </div>
              </div>
              <figcaption className="mt-4 px-1">
                <span className="block text-[16px] font-semibold text-ink">{s.title}</span>
                <span className="mt-1 block text-[14px] leading-relaxed text-ink-muted">{s.caption}</span>
              </figcaption>
            </figure>
          </motion.li>
        ))}
      </ul>

      {content.items.length > 1 && (
        <div className="mt-6 flex items-center justify-center gap-1" aria-label={ui.common.screenshotPosition}>
          {content.items.map((item, i) => {
            const active = i === activeIndex
            return (
              <button
                key={item.title}
                type="button"
                onClick={() => scrollToIndex(i)}
                aria-label={interpolate(ui.common.goToScreenshot, { index: i + 1, title: item.title })}
                className="flex h-7 min-w-7 cursor-pointer items-center justify-center rounded-full"
              >
                <span
                  aria-hidden
                  className={`block h-2 rounded-full transition-all duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] ${
                    active ? 'w-7 bg-ink' : 'w-2 bg-line-strong hover:bg-ink-muted'
                  }`}
                />
              </button>
            )
          })}
        </div>
      )}
    </section>
  )
}
