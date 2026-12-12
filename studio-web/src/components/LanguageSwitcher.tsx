'use client'

import { useEffect, useId, useMemo, useRef, useState } from 'react'
import { usePathname, useRouter } from 'next/navigation'
import { AnimatePresence, motion } from 'motion/react'
import { CheckIcon, ChevronDownIcon, GlobeIcon, XIcon } from './Icons'
import { EASE_CALM } from './MotionPrimitives'
import { LANGUAGES, getLanguageOption, interpolate, localePath, stripLocale, type Locale } from '@/i18n/config'
import { useI18n } from '@/i18n/I18nProvider'

const STORAGE_KEY = 'helpfulbench.locale'

export default function LanguageSwitcher() {
  const { locale, ui } = useI18n()
  const pathname = usePathname() || '/'
  const router = useRouter()
  const [open, setOpen] = useState(false)
  const [query, setQuery] = useState('')
  const rootRef = useRef<HTMLDivElement>(null)
  const searchRef = useRef<HTMLInputElement>(null)
  const listboxId = useId()

  const activeLang = getLanguageOption(locale)

  const filtered = useMemo(() => {
    const q = query.trim().toLowerCase()
    if (!q) return LANGUAGES
    return LANGUAGES.filter(
      (l) =>
        l.nativeName.toLowerCase().includes(q) ||
        l.englishName.toLowerCase().includes(q) ||
        l.code.toLowerCase().includes(q) ||
        l.shortCode.toLowerCase().includes(q),
    )
  }, [query])

  useEffect(() => {
    if (!open) return
    const onPointerDown = (e: MouseEvent) => {
      if (rootRef.current && !rootRef.current.contains(e.target as Node)) {
        setOpen(false)
      }
    }
    const onKeyDown = (e: KeyboardEvent) => {
      if (e.key === 'Escape') {
        setOpen(false)
      }
    }
    document.addEventListener('mousedown', onPointerDown)
    document.addEventListener('keydown', onKeyDown)
    const raf = requestAnimationFrame(() => searchRef.current?.focus())
    return () => {
      document.removeEventListener('mousedown', onPointerDown)
      document.removeEventListener('keydown', onKeyDown)
      cancelAnimationFrame(raf)
    }
  }, [open])

  const selectLocale = (nextCode: Locale) => {
    try {
      window.localStorage.setItem(STORAGE_KEY, nextCode)
    } catch {
      // Ignore storage errors in private browsing modes
    }
    setOpen(false)
    setQuery('')
    if (nextCode === locale) return

    const { barePath } = stripLocale(pathname)
    const targetPath = localePath(barePath, nextCode)
    const search = typeof window !== 'undefined' ? window.location.search : ''
    const hash = typeof window !== 'undefined' ? window.location.hash : ''
    router.push(`${targetPath}${search}${hash}`)
  }

  return (
    <div ref={rootRef} className="relative">
      <button
        type="button"
        aria-haspopup="listbox"
        aria-expanded={open}
        aria-controls={listboxId}
        aria-label={`${activeLang.shortCode} — ${ui.lang.switchLabel}: ${activeLang.nativeName}`}
        onClick={() => setOpen((v) => !v)}
        className={`inline-flex h-9 cursor-pointer items-center gap-1.5 rounded-full bg-white px-2.5 text-[13px] font-medium text-ink shadow-[0_0_0_1px_var(--color-line)] transition-all duration-200 hover:shadow-[0_0_0_1px_var(--color-line-strong)] active:scale-[0.98] @3xl:h-10 @3xl:px-3.5 @3xl:text-[14px] ${
          open ? 'ring-2 ring-kanso/25 shadow-[0_0_0_1px_var(--color-kanso)]' : ''
        }`}
      >
        <GlobeIcon width={15} height={15} className="hidden shrink-0 text-ink-muted @sm:block" />
        <span aria-hidden className="text-[14px] leading-none">
          {activeLang.flag}
        </span>
        <span className="font-semibold tracking-[0.01em] text-ink">{activeLang.shortCode}</span>
        <ChevronDownIcon
          width={14}
          height={14}
          className={`shrink-0 text-ink-muted transition-transform duration-200 ${open ? 'rotate-180 text-ink' : ''}`}
        />
      </button>

      <AnimatePresence>
        {open && (
          <motion.div
            initial={{ opacity: 0, y: 6, scale: 0.98 }}
            animate={{ opacity: 1, y: 0, scale: 1 }}
            exit={{ opacity: 0, y: 4, scale: 0.98 }}
            transition={{ duration: 0.18, ease: EASE_CALM }}
            className="absolute right-0 z-50 mt-2 w-[min(310px,calc(100vw-2rem))] overflow-hidden rounded-[20px] bg-white shadow-[0_24px_60px_-18px_rgba(15,23,42,0.28)] ring-1 ring-line"
          >
            <div className="border-b border-line p-3">
              <div className="mb-2 flex items-center justify-between px-1">
                <span className="text-[12px] font-semibold tracking-[0.06em] text-ink-muted uppercase">
                  {ui.lang.switchLabel}
                </span>
                <span className="text-[12px] text-ink-muted tabular-nums">
                  {interpolate(ui.lang.countLabel, { count: LANGUAGES.length })}
                </span>
              </div>
              <div className="relative">
                <input
                  ref={searchRef}
                  type="text"
                  value={query}
                  onChange={(e) => setQuery(e.target.value)}
                  placeholder={ui.lang.searchPlaceholder}
                  aria-label={ui.lang.searchPlaceholder}
                  className="h-9 w-full rounded-xl bg-canvas pr-8 pl-3 text-[13px] text-ink ring-1 ring-line outline-none transition placeholder:text-ink-muted focus:bg-white focus:ring-2 focus:ring-kanso"
                />
                {query && (
                  <button
                    type="button"
                    onClick={() => {
                      setQuery('')
                      searchRef.current?.focus()
                    }}
                    aria-label={ui.nav.closeMenu}
                    className="absolute top-1/2 right-1.5 grid size-6 -translate-y-1/2 place-items-center rounded-md text-ink-muted hover:text-ink"
                  >
                    <XIcon width={13} height={13} />
                  </button>
                )}
              </div>
            </div>

            <ul
              id={listboxId}
              role="listbox"
              aria-label={ui.lang.switchLabel}
              className="max-h-[340px] divide-y divide-line/60 overflow-y-auto p-1.5"
            >
              {filtered.length === 0 ? (
                <li className="px-3 py-6 text-center text-[13px] text-ink-muted">{ui.lang.noResults}</li>
              ) : (
                filtered.map((lang) => {
                  const selected = lang.code === locale
                  return (
                    <li key={lang.code} role="option" aria-selected={selected} className="border-none">
                      <button
                        type="button"
                        onClick={() => selectLocale(lang.code)}
                        className={`flex w-full cursor-pointer items-center gap-3 rounded-xl px-3 py-2 text-left transition-colors ${
                          selected ? 'bg-kanso-soft/75 text-ink' : 'text-ink-soft hover:bg-canvas hover:text-ink'
                        }`}
                      >
                        <span aria-hidden className="text-[18px] leading-none">
                          {lang.flag}
                        </span>
                        <span className="min-w-0 flex-1">
                          <span className={`block truncate text-[14px] leading-tight ${selected ? 'font-semibold text-ink' : 'font-medium text-ink'}`}>
                            {lang.nativeName}
                          </span>
                          <span className="mt-0.5 block truncate text-[12px] text-ink-muted">
                            {lang.englishName}
                          </span>
                        </span>
                        {selected && (
                          <CheckIcon width={15} height={15} strokeWidth={2.5} className="shrink-0 text-kanso" />
                        )}
                      </button>
                    </li>
                  )
                })
              )}
            </ul>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  )
}
