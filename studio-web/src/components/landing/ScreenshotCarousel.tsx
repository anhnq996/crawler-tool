'use client'

import { useRef, type ReactNode } from 'react'
import DeviceFrame from './DeviceFrame'
import SectionHeader from '../SectionHeader'
import { ArrowRightIcon, ChevronLeftIcon } from '../Icons'

export type ScreenshotContent = {
  eyebrow?: string
  title: string
  intro?: string
  items: { title: string; caption: string; screen: ReactNode; dark?: boolean }[]
}

/** Scroll-snap carousel: swipe on touch, arrow buttons on desktop. Captions are real text. */
export default function ScreenshotCarousel({ content, accentSoft }: { content: ScreenshotContent; accentSoft: string }) {
  const track = useRef<HTMLUListElement>(null)
  const scroll = (dir: 1 | -1) => {
    const el = track.current
    if (!el) return
    const item = el.querySelector('li')
    el.scrollBy({ left: dir * ((item?.clientWidth ?? 260) + 24), behavior: 'smooth' })
  }
  return (
    <section aria-labelledby="shots-title" aria-roledescription="carousel" className="overflow-hidden border-y border-line bg-white py-20 @3xl:py-28">
      <div className="mx-auto max-w-[1200px] px-5 @3xl:px-10">
        <div className="flex items-end justify-between gap-6">
          <SectionHeader id="shots-title" eyebrow={content.eyebrow} title={content.title} intro={content.intro} />
          <div className="mb-10 hidden shrink-0 gap-2 @3xl:mb-14 @3xl:flex">
            <button type="button" onClick={() => scroll(-1)} aria-label="Previous screenshots" className="grid size-11 place-items-center rounded-full text-ink ring-1 ring-line-strong transition-colors hover:bg-canvas">
              <ChevronLeftIcon />
            </button>
            <button type="button" onClick={() => scroll(1)} aria-label="Next screenshots" className="grid size-11 place-items-center rounded-full text-ink ring-1 ring-line-strong transition-colors hover:bg-canvas">
              <ArrowRightIcon />
            </button>
          </div>
        </div>
      </div>
      <ul
        ref={track}
        className="flex snap-x snap-mandatory scroll-px-5 gap-6 overflow-x-auto px-5 pb-4 [scrollbar-width:none] @3xl:scroll-px-10 @3xl:px-10 @[1280px]:px-[calc((100cqw-1200px)/2+40px)] @[1280px]:scroll-px-[calc((100cqw-1200px)/2+40px)]"
      >
        {content.items.map((s) => (
          <li key={s.title} className="w-[220px] shrink-0 snap-start @3xl:w-[260px]">
            <figure>
              <div className="flex justify-center rounded-[28px] px-6 pt-8 pb-0" style={{ background: accentSoft }}>
                <div className="h-[290px] w-full overflow-hidden @3xl:h-[350px]">
                  <DeviceFrame className="w-full" dark={s.dark}>
                    {s.screen}
                  </DeviceFrame>
                </div>
              </div>
              <figcaption className="mt-4 px-1">
                <span className="block text-[16px] font-semibold text-ink">{s.title}</span>
                <span className="mt-1 block text-[14px] leading-relaxed text-ink-muted">{s.caption}</span>
              </figcaption>
            </figure>
          </li>
        ))}
      </ul>
    </section>
  )
}
