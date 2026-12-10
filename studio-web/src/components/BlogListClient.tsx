'use client'

import { useState } from 'react'
import PostCard from './PostCard'
import type { PostInfo } from './data'

const CATEGORIES = ['All', 'Health', 'Money', 'Style'] as const

export default function BlogListClient({ posts }: { posts: PostInfo[] }) {
  const [cat, setCat] = useState<(typeof CATEGORIES)[number]>('All')
  const visible = cat === 'All' ? posts : posts.filter((p) => p.category === cat)

  return (
    <div>
      <div role="tablist" aria-label="Filter posts by category" className="flex flex-wrap gap-2">
        {CATEGORIES.map((c) => {
          const active = cat === c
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
