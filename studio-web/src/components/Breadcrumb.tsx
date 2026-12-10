import Link from 'next/link'
import { ChevronRightIcon } from './Icons'
import { SITE_URL } from '@/i18n/config'

export type Crumb = { label: string; href: string }

type Props = { items: Crumb[]; siteUrl?: string; className?: string; ariaLabel?: string }

/** Visible breadcrumb + BreadcrumbList JSON-LD. Last item is the current page. */
export default function Breadcrumb({ items, siteUrl = SITE_URL, className = '', ariaLabel = 'Breadcrumb' }: Props) {
  const schema = {
    '@context': 'https://schema.org',
    '@type': 'BreadcrumbList',
    itemListElement: items.map((c, i) => ({
      '@type': 'ListItem',
      position: i + 1,
      name: c.label,
      item: siteUrl + c.href,
    })),
  }
  return (
    <nav aria-label={ariaLabel} className={className}>
      <ol className="flex flex-wrap items-center gap-x-1.5 gap-y-1 text-[13px] text-ink-muted @3xl:text-[14px]">
        {items.map((c, i) => {
          const last = i === items.length - 1
          return (
            <li key={c.href} className="flex items-center gap-1.5">
              {last ? (
                <span aria-current="page" className="font-medium text-ink">
                  {c.label}
                </span>
              ) : (
                <>
                  <Link href={c.href} className="transition-colors hover:text-ink">
                    {c.label}
                  </Link>
                  <ChevronRightIcon width={14} height={14} className="text-line-strong" />
                </>
              )}
            </li>
          )
        })}
      </ol>
      <script type="application/ld+json" dangerouslySetInnerHTML={{ __html: JSON.stringify(schema) }} />
    </nav>
  )
}
