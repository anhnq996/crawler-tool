'use client'

import Link from 'next/link'
import { useEffect, useId, useState } from 'react'
import { AnimatePresence, motion } from 'motion/react'
import Logo from './Logo'
import LanguageSwitcher from './LanguageSwitcher'
import { MenuIcon, XIcon } from './Icons'
import { NAV_LINKS } from './data'
import { EASE_CALM, SPRING_SNAPPY } from './MotionPrimitives'
import { useI18n } from '@/i18n/I18nProvider'

type NavKey = (typeof NAV_LINKS)[number]['label']

type Props = {
  /** Label of the active nav item, sets aria-current. */
  current?: NavKey
  sticky?: boolean
}

export default function Header({ current, sticky = true }: Props) {
  const { ui, lpath } = useI18n()
  const [open, setOpen] = useState(false)
  const [scrolled, setScrolled] = useState(false)
  const [hoveredHref, setHoveredHref] = useState<string | null>(null)
  const menuId = useId()

  const navLabel = (key: NavKey): string => {
    switch (key) {
      case 'Apps':
        return ui.nav.apps
      case 'Free Tools':
        return ui.nav.freeTools
      case 'Blog':
        return ui.nav.blog
      case 'Compare':
        return ui.nav.compare
    }
  }

  useEffect(() => {
    const onScroll = () => setScrolled(window.scrollY > 12)
    onScroll()
    window.addEventListener('scroll', onScroll, { passive: true })
    return () => window.removeEventListener('scroll', onScroll)
  }, [])

  return (
    <header
      className={`${sticky ? 'sticky top-0' : 'relative'} z-40 border-b transition-[background-color,border-color,box-shadow] duration-300 backdrop-blur-md ${
        scrolled
          ? 'border-line bg-canvas/92 shadow-[0_8px_30px_-18px_rgba(15,23,42,0.16)]'
          : 'border-line/70 bg-canvas/80'
      }`}
    >
      <div className="mx-auto flex h-16 max-w-[1200px] items-center justify-between gap-3 px-5 @3xl:h-[72px] @3xl:px-10">
        <Link
          href={lpath('/')}
          aria-label={ui.nav.homeAria}
          className="shrink-0 rounded-md transition-transform duration-200 hover:scale-[1.015] active:scale-[0.985]"
        >
          <Logo />
        </Link>

        <nav aria-label={ui.nav.primaryAria} className="hidden @3xl:block" onMouseLeave={() => setHoveredHref(null)}>
          <ul className="flex items-center gap-1">
            {NAV_LINKS.map((l) => {
              const active = current === l.label
              const hovered = hoveredHref === l.href
              return (
                <li key={l.href} className="relative">
                  <Link
                    href={lpath(l.href)}
                    aria-current={active ? 'page' : undefined}
                    onMouseEnter={() => setHoveredHref(l.href)}
                    className={`relative z-10 inline-block whitespace-nowrap rounded-full px-4 py-2 text-[15px] font-medium transition-colors duration-200 ${
                      active ? 'text-ink' : 'text-ink-soft hover:text-ink'
                    }`}
                  >
                    {active && (
                      <motion.span
                        layoutId="hb-nav-active-pill"
                        transition={SPRING_SNAPPY}
                        className="absolute inset-0 -z-10 rounded-full bg-white shadow-[0_0_0_1px_var(--color-line),0_4px_12px_-6px_rgba(15,23,42,0.12)]"
                      />
                    )}
                    {!active && hovered && (
                      <motion.span
                        layoutId="hb-nav-hover-pill"
                        transition={SPRING_SNAPPY}
                        className="absolute inset-0 -z-10 rounded-full bg-white/70"
                      />
                    )}
                    {navLabel(l.label)}
                  </Link>
                </li>
              )
            })}
          </ul>
        </nav>

        <div className="flex items-center gap-2 @3xl:gap-2.5">
          <LanguageSwitcher />

          <Link
            href={lpath('/apps')}
            className="hb-btn-sheen hidden h-10 shrink-0 items-center whitespace-nowrap rounded-full bg-ink px-5 text-[14px] font-medium text-white hover:bg-[#1e293b] @3xl:inline-flex"
          >
            {ui.nav.getTheApps}
          </Link>

          <button
            type="button"
            aria-expanded={open}
            aria-controls={menuId}
            aria-label={open ? ui.nav.closeMenu : ui.nav.openMenu}
            onClick={() => setOpen((o) => !o)}
            className="-mr-2 grid size-10 place-items-center rounded-full text-ink transition-colors duration-200 hover:bg-white active:scale-95 @3xl:hidden"
          >
            <AnimatePresence mode="wait" initial={false}>
              {open ? (
                <motion.span
                  key="close"
                  initial={{ opacity: 0, rotate: -90, scale: 0.8 }}
                  animate={{ opacity: 1, rotate: 0, scale: 1 }}
                  exit={{ opacity: 0, rotate: 90, scale: 0.8 }}
                  transition={{ duration: 0.18, ease: EASE_CALM }}
                >
                  <XIcon width={22} height={22} />
                </motion.span>
              ) : (
                <motion.span
                  key="menu"
                  initial={{ opacity: 0, rotate: 90, scale: 0.8 }}
                  animate={{ opacity: 1, rotate: 0, scale: 1 }}
                  exit={{ opacity: 0, rotate: -90, scale: 0.8 }}
                  transition={{ duration: 0.18, ease: EASE_CALM }}
                >
                  <MenuIcon width={22} height={22} />
                </motion.span>
              )}
            </AnimatePresence>
          </button>
        </div>
      </div>

      <AnimatePresence initial={false}>
        {open && (
          <motion.nav
            id={menuId}
            aria-label={ui.nav.primaryMobileAria}
            initial={{ height: 0, opacity: 0 }}
            animate={{ height: 'auto', opacity: 1 }}
            exit={{ height: 0, opacity: 0 }}
            transition={{ duration: 0.32, ease: EASE_CALM }}
            className="overflow-hidden border-t border-line bg-canvas/95 backdrop-blur-md @3xl:hidden"
          >
            <div className="px-5 pt-2 pb-6">
              <ul className="flex flex-col">
                {NAV_LINKS.map((l, i) => (
                  <motion.li
                    key={l.href}
                    initial={{ opacity: 0, x: -10 }}
                    animate={{ opacity: 1, x: 0 }}
                    transition={{ duration: 0.28, delay: 0.04 * i, ease: EASE_CALM }}
                    className="border-b border-line last:border-0"
                  >
                    <Link
                      href={lpath(l.href)}
                      onClick={() => setOpen(false)}
                      aria-current={current === l.label ? 'page' : undefined}
                      className="flex items-center justify-between py-4 text-[17px] font-medium text-ink transition-colors hover:text-kanso aria-[current=page]:text-kanso"
                    >
                      {navLabel(l.label)}
                    </Link>
                  </motion.li>
                ))}
              </ul>
              <motion.div
                initial={{ opacity: 0, y: 8 }}
                animate={{ opacity: 1, y: 0 }}
                transition={{ duration: 0.3, delay: 0.18, ease: EASE_CALM }}
              >
                <Link
                  href={lpath('/apps')}
                  onClick={() => setOpen(false)}
                  className="hb-btn-sheen mt-4 flex h-12 items-center justify-center rounded-full bg-ink text-[15px] font-medium text-white"
                >
                  {ui.nav.getTheApps}
                </Link>
              </motion.div>
            </div>
          </motion.nav>
        )}
      </AnimatePresence>
    </header>
  )
}
