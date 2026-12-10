'use client'

import { useMemo, useState } from 'react'
import PostCard from './PostCard'
import type { PostInfo } from './data'

export default function BlogListClient({ posts }: { posts: PostInfo[] }) {
  const categories = useMemo(
    () => ['All', ...Array.from(new Set(posts.map((p) => p.category)))],
    [posts],
  )
  const [cat, setCat] = useState<string>('All')
  const activeCat = categories.includes(cat) ? cat : 'All'
  const visible = activeCat === 'All' ? posts : posts.filter((p) => p.category === activeCat)

  return (
    <div>
      <div role="tablist" aria-label="Filter posts by category" className="flex flex-wrap gap-2">
        {categories.map((c) => {
          const active = activeCat === c
          return (
            <button
              key={c}
              type="button"
              role="tab"
              aria-selected={active}
              onClick={() => setCat(c)}
              className={`h-10 rounded-full px-4 text-[14px] font-medium transition-colors ${
                active ? 'bg-ink text-white' : 'bg-white text-ink-soft ring-1 ring-line hover:text-ink'
              }`}
            >
              {c}
            </button>
          )
        })}
      </div>

      <ul className="mt-10 grid gap-10 @3xl:grid-cols-3 @3xl:gap-8">
        {visible.map((p) => (
          <li key={p.slug}>
            <PostCard post={p} headingLevel="h3" />
          </li>
        ))}
      </ul>
    </div>
  )
}
