import Link from 'next/link'
import { useId } from 'react'
import Logo from './Logo'
import AppIcon from './AppIcon'
import { APPS, TOOLS } from './data'

const COLUMNS = [
  {
    title: 'Free Tools',
    links: [...TOOLS.map((t) => ({ label: t.title, href: t.href })), { label: 'All tools', href: '/tools' }],
  },
  {
    title: 'Compare',
    links: [
      { label: 'Bobby & Rocket Money alternative', href: '/compare/bobby-rocket-money-alternative' },
      { label: 'PulseLog vs. cloud health apps', href: '/compare/pulselog-vs-cloud-health-apps' },
      { label: 'ClosetCraft vs. subscription closet apps', href: '/compare/closetcraft-vs-subscription-closet-apps' },
      { label: 'All comparisons', href: '/compare' },
    ],
  },
  {
    title: 'Studio',
    links: [
      { label: 'Blog', href: '/blog' },
      { label: 'About', href: '/about' },
      { label: 'Privacy', href: '/privacy' },
      { label: 'Press kit', href: '/press' },
      { label: 'Contact', href: '/contact' },
      { label: 'Components', href: '/components' },
    ],
  },
]

/** `disclaimer` renders a legal / medical notice above the bottom bar. */
export default function Footer({ disclaimer }: { disclaimer?: { title: string; body: string } }) {
  const uid = useId()
  return (
    <footer className="mt-auto border-t border-line bg-white">
      <div className="mx-auto max-w-[1200px] px-5 pt-14 pb-10 @3xl:px-10 @3xl:pt-20">
        <div className="grid gap-12 @5xl:grid-cols-[1.1fr_2fr] @5xl:gap-20">
          <div>
            <Link href="/" aria-label="Kanso Studio home" className="inline-block rounded-md">
              <Logo />
            </Link>
            <p className="mt-4 max-w-[320px] text-[15px] leading-relaxed text-ink-muted">
              Calm, private iOS apps you pay for once. No ads, no accounts, and your data never leaves your device.
            </p>
          </div>

          <div className="grid grid-cols-1 gap-10 @xl:grid-cols-2 @3xl:grid-cols-4 @3xl:gap-8">
            <nav aria-labelledby={`${uid}-apps`}>
              <h2 id={`${uid}-apps`} className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">
                Apps
              </h2>
              <ul className="mt-4 space-y-3">
                {APPS.map((a) => (
                  <li key={a.slug}>
                    <Link href={a.href} className="group flex items-center gap-3">
                      <AppIcon app={a} size={32} />
                      <span className="flex flex-col leading-tight">
                        <span className="text-[15px] font-medium text-ink group-hover:underline">{a.name}</span>
                        <span className="text-[13px] text-ink-muted">{a.short}</span>
                      </span>
                    </Link>
                  </li>
                ))}
              </ul>
            </nav>
            {COLUMNS.map((col) => {
              const id = `${uid}-${col.title.toLowerCase().replace(/\s+/g, '-')}`
              return (
                <nav key={col.title} aria-labelledby={id}>
                  <h2 id={id} className="text-[13px] font-semibold tracking-[0.06em] text-ink uppercase">
                    {col.title}
                  </h2>
                  <ul className="mt-4 space-y-3">
                    {col.links.map((l) => (
                      <li key={l.href}>
                        <Link href={l.href} className="text-[15px] text-ink-muted transition-colors hover:text-ink">
                          {l.label}
                        </Link>
                      </li>
                    ))}
                  </ul>
                </nav>
              )
            })}
          </div>
        </div>

        {disclaimer && (
          <aside aria-label="Disclaimer" className="mt-14 rounded-2xl bg-canvas p-5 ring-1 ring-line @3xl:p-6">
            <p className="text-[13px] leading-relaxed text-ink-muted">
              <strong className="font-semibold text-ink-soft">{disclaimer.title} </strong>
              {disclaimer.body}
            </p>
          </aside>
        )}
        <div className="mt-14 flex flex-col gap-3 border-t border-line pt-6 text-[13px] text-ink-muted @3xl:flex-row @3xl:items-center @3xl:justify-between">
          <p>&copy; 2026 Kanso Studio. Independent and self-funded.</p>
          <p>This site uses no trackers or third-party cookies.</p>
        </div>
      </div>
    </footer>
  )
}
