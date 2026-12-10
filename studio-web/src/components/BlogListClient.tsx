'use client'

import { useMemo, useState } from 'react'
import PostCard from './PostCard'
import type { PostInfo } from './data'
import { useI18n } from '@/i18n/I18nProvider'
import type { UiMessages } from '@/i18n/I18nProvider'

const ALL_KEY = '__ALL__'

export default function BlogListClient({ posts }: { posts: PostInfo[] }) {
  const { locale, ui } = useI18n()
  const categories = useMemo(
    () => [ALL_KEY, ...Array.from(new Set(posts.map((p) => p.category)))],
    [posts],
  )
  const [cat, setCat] = useState<string>(ALL_KEY)
  const activeCat = categories.includes(cat) ? cat : ALL_KEY
  const visible = activeCat === ALL_KEY ? posts : posts.filter((p) => p.category === activeCat)

  const catLabel = (c: string) =>
    c === ALL_KEY
      ? ui.common.allCategories
      : ui.common.categoryLabels[c as keyof UiMessages['common']['categoryLabels']] ?? c

  return (
    <div>
      <div role="tablist" aria-label={ui.common.filterPostsAria} className="flex flex-wrap gap-2">
        {categories.map((c) => {
          const active = activeCat === c
          return (
            <button
              key={c}
              type="button"
              role="tab"
              aria-selected={active}
              onClick={() => setCat(c)}
              className={`h-10 cursor-pointer rounded-full px-4 text-[14px] font-medium transition-colors ${
                active ? 'bg-ink text-white' : 'bg-white text-ink-soft ring-1 ring-line hover:text-ink'
              }`}
            >
              {catLabel(c)}
            </button>
          )
        })}
      </div>

      <ul className="mt-10 grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
        {visible.map((p) => (
          <li key={p.slug}>
            <PostCard post={p} headingLevel="h3" locale={locale} ui={ui} />
          </li>
        ))}
      </ul>
    </div>
  )
}
