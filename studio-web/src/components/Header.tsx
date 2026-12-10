'use client'

import Link from 'next/link'
import { useId, useState } from 'react'
import Logo from './Logo'
import { MenuIcon, XIcon } from './Icons'
import { NAV_LINKS } from './data'

type Props = {
  /** Label of the active nav item, sets aria-current. */
  current?: (typeof NAV_LINKS)[number]['label']
  sticky?: boolean
}

export default function Header({ current, sticky = true }: Props) {
  const [open, setOpen] = useState(false)
  const menuId = useId()
  return (
    <header
      className={`${sticky ? 'sticky top-0' : 'relative'} z-40 border-b border-line/80 bg-canvas/85 backdrop-blur-md`}
    >
      <div className="mx-auto flex h-16 max-w-[1200px] items-center justify-between px-5 @3xl:h-[72px] @3xl:px-10">
        <Link href="/" aria-label="Kanso Studio home" className="rounded-md">
          <Logo />
        </Link>

        <nav aria-label="Primary" className="hidden @3xl:block">
          <ul className="flex items-center gap-1">
            {NAV_LINKS.map((l) => {
              const active = current === l.label
              return (
                <li key={l.href}>
                  <Link
                    href={l.href}
                    aria-current={active ? 'page' : undefined}
                    className={`rounded-full px-4 py-2 text-[15px] font-medium transition-colors ${
                      active ? 'bg-white text-ink shadow-[0_0_0_1px_var(--color-line)]' : 'text-ink-soft hover:text-ink'
                    }`}
                  >
                    {l.label}
                  </Link>
                </li>
              )
            })}
          </ul>
        </nav>

        <Link
          href="/apps"
          className="hidden h-10 items-center rounded-full bg-ink px-5 text-[14px] font-medium text-white transition-colors hover:bg-[#1e293b] @3xl:inline-flex"
        >
          Get the apps
        </Link>

        <button
          type="button"
          aria-expanded={open}
          aria-controls={menuId}
          aria-label={open ? 'Close menu' : 'Open menu'}
          onClick={() => setOpen((o) => !o)}
          className="-mr-2 grid size-10 place-items-center rounded-full text-ink hover:bg-white @3xl:hidden"
        >
          {open ? <XIcon width={22} height={22} /> : <MenuIcon width={22} height={22} />}
        </button>
      </div>

      <nav
        id={menuId}
        aria-label="Primary mobile"
        hidden={!open}
        className="border-t border-line bg-canvas px-5 pt-2 pb-6 @3xl:hidden"
      >
        <ul className="flex flex-col">
          {NAV_LINKS.map((l) => (
            <li key={l.href} className="border-b border-line last:border-0">
              <Link
                href={l.href}
                onClick={() => setOpen(false)}
                aria-current={current === l.label ? 'page' : undefined}
                className="flex items-center justify-between py-4 text-[17px] font-medium text-ink aria-[current=page]:text-kanso"
              >
                {l.label}
              </Link>
            </li>
          ))}
        </ul>
        <Link
          href="/apps"
          onClick={() => setOpen(false)}
          className="mt-4 flex h-12 items-center justify-center rounded-full bg-ink text-[15px] font-medium text-white"
        >
          Get the apps
        </Link>
      </nav>
    </header>
  )
}
