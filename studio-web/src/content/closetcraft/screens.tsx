import type { ReactNode } from 'react'

/**
 * ClosetCraft UI mockups in HTML/CSS using `em` units so they scale with DeviceFrame.
 * Warm editorial paper palette (#FAF8F5 canvas, #9A4D32 terracotta, #2F6F4E clean, #B45309 laundry).
 */
const ACCENT = '#9A4D32'
const SOFT = '#F6EBE5'
const PAPER = '#FAF8F5'
const INK = '#1C1917'
const MUTED = '#78716C'
const GREEN = '#2F6F4E'
const AMBER = '#B45309'

const Card = ({ children, className = '' }: { children: ReactNode; className?: string }) => (
  <div className={`rounded-[1em] bg-white p-[0.75em] shadow-[0_0.1em_0.4em_rgba(28,25,23,0.06)] ring-1 ring-[#1C1917]/6 ${className}`}>
    {children}
  </div>
)

const Title = ({ kicker, title }: { kicker: string; title: string }) => (
  <div className="px-[1.15em] pt-[0.25em] pb-[0.6em]">
    <p className="text-[0.68em] font-medium" style={{ color: MUTED }}>
      {kicker}
    </p>
    <p className="mt-[0.1em] text-[1.75em] leading-none font-bold tracking-[-0.03em]" style={{ color: INK }}>
      {title}
    </p>
  </div>
)

function GarmentGlyph({ kind, color }: { kind: 'shirt' | 'pants' | 'coat' | 'shoe' | 'bag'; color: string }) {
  return (
    <svg viewBox="0 0 48 48" className="size-[3.1em]" fill={color}>
      {kind === 'shirt' && (
        <path d="M16 9l-8 4 2.5 7 4.5-1.4V39h18V18.6l4.5 1.4 2.5-7-8-4c-.9 2.5-3.2 4-8 4s-7.1-1.5-8-4z" />
      )}
      {kind === 'pants' && <path d="M14 8h20l2 32h-8l-4-19-4 19h-8L14 8z" />}
      {kind === 'coat' && (
        <path d="M17 7l-9 5-2 17 6 1.5V40h24V30.5l6-1.5-2-17-9-5-4 6-3-2-3 2-4-6z" />
      )}
      {kind === 'shoe' && <path d="M8 28c4 0 7-4 10-9l6 6c4 2 9 2 15 3 2 .4 3 2 3 4v4H8v-8z" />}
      {kind === 'bag' && (
        <path d="M16 16v-3a8 8 0 0116 0v3h6v24H10V16h6zm4 0h8v-3a4 4 0 00-8 0v3z" />
      )}
    </svg>
  )
}

export function ClosetGridScreen() {
  const pieces: { name: string; brand: string; wears: string; kind: 'shirt' | 'pants' | 'coat' | 'shoe'; color: string; laundry?: boolean }[] = [
    { name: 'Linen shirt', brand: 'Uniqlo', wears: '14×', kind: 'shirt', color: '#334155' },
    { name: 'Wool trousers', brand: 'COS', wears: '19×', kind: 'pants', color: '#44403C' },
    { name: 'Camel coat', brand: 'Everlane', wears: '11×', kind: 'coat', color: '#9A4D32', laundry: true },
    { name: 'Leather sneakers', brand: 'Veja', wears: '32×', kind: 'shoe', color: '#1E293B' },
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <div className="flex items-end justify-between pr-[1.15em]">
        <Title kicker="48 pieces" title="Closet" />
        <span
          className="mb-[0.65em] grid size-[2em] place-items-center rounded-full text-[0.95em] font-semibold text-white"
          style={{ background: ACCENT }}
        >
          +
        </span>
      </div>
      <div className="flex gap-[0.35em] overflow-hidden px-[0.9em] pb-[0.65em]">
        {['All', 'Tops', 'Bottoms', 'Outerwear'].map((c, i) => (
          <span
            key={c}
            className="shrink-0 rounded-full px-[0.7em] py-[0.25em] text-[0.65em] font-semibold"
            style={i === 0 ? { background: ACCENT, color: 'white' } : { background: '#EFE9E1', color: '#57534E' }}
          >
            {c}
          </span>
        ))}
      </div>
      <div className="grid grid-cols-2 gap-[0.6em] px-[0.9em]">
        {pieces.map((p) => (
          <Card key={p.name} className="p-[0.55em]">
            <div className="relative grid aspect-[1/0.92] place-items-center rounded-[0.7em]" style={{ background: '#F4EFE9' }}>
              <GarmentGlyph kind={p.kind} color={p.color} />
              {p.laundry && (
                <span
                  className="absolute top-[0.4em] right-[0.4em] rounded-full px-[0.45em] py-[0.12em] text-[0.52em] font-semibold text-white"
                  style={{ background: AMBER }}
                >
                  Laundry
                </span>
              )}
            </div>
            <p className="mt-[0.45em] truncate text-[0.72em] font-semibold" style={{ color: INK }}>
              {p.name}
            </p>
            <div className="flex items-center justify-between text-[0.58em]" style={{ color: MUTED }}>
              <span>{p.brand}</span>
              <span className="tabular-nums">{p.wears}</span>
            </div>
          </Card>
        ))}
      </div>
    </div>
  )
}

export function CutoutScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <div className="flex items-center justify-between px-[1.1em] pt-[0.25em] pb-[0.6em]">
        <span className="text-[0.75em]" style={{ color: MUTED }}>
          Cancel
        </span>
        <span className="text-[0.85em] font-semibold" style={{ color: INK }}>
          New garment
        </span>
        <span className="w-[2.5em]" />
      </div>
      <div
        className="relative mx-[0.9em] flex h-[11em] flex-col items-center justify-center rounded-[1.1em] bg-white ring-1 ring-[#1C1917]/8"
        style={{
          backgroundImage: 'radial-gradient(#e7e0d8 0.06em, transparent 0.06em)',
          backgroundSize: '0.65em 0.65em',
        }}
      >
        <GarmentGlyph kind="coat" color="#9A4D32" />
        <span
          className="mt-[0.5em] inline-flex items-center gap-[0.3em] rounded-full px-[0.65em] py-[0.2em] text-[0.62em] font-semibold"
          style={{ background: '#ECFDF5', color: GREEN }}
        >
          ✓ Cutout ready on device
        </span>
      </div>
      <div className="mt-[0.7em] flex flex-col gap-[0.5em] px-[0.9em]">
        <Card className="p-[0.75em]">
          <div className="flex items-center justify-between text-[0.72em]">
            <span style={{ color: MUTED }}>Name</span>
            <span className="font-semibold" style={{ color: INK }}>
              Camel wool coat
            </span>
          </div>
          <div className="mt-[0.45em] flex items-center justify-between border-t border-[#f1ece6] pt-[0.45em] text-[0.72em]">
            <span style={{ color: MUTED }}>Category</span>
            <span className="font-semibold" style={{ color: ACCENT }}>
              Outerwear
            </span>
          </div>
          <div className="mt-[0.45em] flex items-center justify-between border-t border-[#f1ece6] pt-[0.45em] text-[0.72em]">
            <span style={{ color: MUTED }}>Season</span>
            <span className="font-semibold" style={{ color: INK }}>
              Fall · Winter
            </span>
          </div>
        </Card>
      </div>
      <div className="mt-auto px-[0.9em] pb-[0.6em]">
        <span
          className="flex h-[2.8em] items-center justify-center rounded-[0.9em] text-[0.82em] font-semibold text-white"
          style={{ background: ACCENT }}
        >
          Save to closet
        </span>
      </div>
    </div>
  )
}

export function SuggestScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <Title kicker="Smart generator" title="Outfit idea" />
      <div className="flex gap-[0.4em] px-[0.9em]">
        <span className="rounded-full px-[0.7em] py-[0.25em] text-[0.65em] font-semibold" style={{ background: SOFT, color: ACCENT }}>
          Fall
        </span>
        <span className="rounded-full px-[0.7em] py-[0.25em] text-[0.65em] font-semibold" style={{ background: SOFT, color: ACCENT }}>
          Work
        </span>
        <span className="ml-auto rounded-full bg-white px-[0.65em] py-[0.25em] text-[0.62em] font-medium ring-1 ring-[#1C1917]/10" style={{ color: INK }}>
          + Accessories
        </span>
      </div>
      <Card className="mx-[0.9em] mt-[0.7em] grid grid-cols-2 gap-[0.55em] p-[0.7em]">
        {[
          { label: 'Pinned', kind: 'coat' as const, color: '#9A4D32', pinned: true },
          { label: 'Linen shirt', kind: 'shirt' as const, color: '#334155' },
          { label: 'Trousers', kind: 'pants' as const, color: '#44403C' },
          { label: 'Leather bag', kind: 'bag' as const, color: '#78350F' },
        ].map((item) => (
          <div key={item.label} className="relative flex flex-col items-center rounded-[0.7em] py-[0.75em]" style={{ background: '#F7F3EE' }}>
            <GarmentGlyph kind={item.kind} color={item.color} />
            <span className="mt-[0.25em] text-[0.62em] font-medium" style={{ color: INK }}>
              {item.label}
            </span>
            {item.pinned && (
              <span className="absolute top-[0.35em] right-[0.35em] rounded-full px-[0.4em] py-[0.08em] text-[0.5em] font-semibold text-white" style={{ background: ACCENT }}>
                Pinned
              </span>
            )}
          </div>
        ))}
      </Card>
      <div className="mt-auto flex gap-[0.55em] px-[0.9em] pb-[0.6em]">
        <span
          className="flex h-[2.8em] flex-1 items-center justify-center rounded-[0.9em] bg-white text-[0.8em] font-semibold ring-1 ring-[#1C1917]/12"
          style={{ color: INK }}
        >
          Shuffle
        </span>
        <span
          className="flex h-[2.8em] flex-1 items-center justify-center rounded-[0.9em] text-[0.8em] font-semibold text-white"
          style={{ background: ACCENT }}
        >
          Save look
        </span>
      </div>
    </div>
  )
}

export function CanvasScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <div className="flex items-center justify-between px-[1.1em] pt-[0.25em] pb-[0.5em]">
        <span className="text-[0.75em]" style={{ color: MUTED }}>
          Cancel
        </span>
        <span className="text-[0.85em] font-semibold" style={{ color: INK }}>
          Studio Coffee
        </span>
        <span className="text-[0.75em] font-semibold" style={{ color: ACCENT }}>
          Done
        </span>
      </div>
      <div className="relative mx-[0.9em] flex-1 rounded-[1.1em] bg-white ring-1 ring-[#1C1917]/8">
        <div className="absolute top-[1.2em] left-[1.1em] rounded-[0.7em] border-[0.1em] border-dashed p-[0.6em]" style={{ borderColor: ACCENT }}>
          <GarmentGlyph kind="coat" color="#9A4D32" />
          <span className="absolute -top-[0.3em] -right-[0.3em] size-[0.6em] rounded-full" style={{ background: ACCENT }} />
        </div>
        <div className="absolute top-[2.4em] right-[1.4em] rotate-[5deg]">
          <GarmentGlyph kind="shirt" color="#334155" />
        </div>
        <div className="absolute bottom-[2.2em] left-[2.2em]">
          <GarmentGlyph kind="pants" color="#44403C" />
        </div>
        <div className="absolute right-[1.6em] bottom-[1.6em] -rotate-[6deg]">
          <GarmentGlyph kind="shoe" color="#1E293B" />
        </div>
      </div>
      <div className="mt-[0.6em] flex justify-around px-[0.9em] pb-[0.6em] text-[0.64em] font-semibold" style={{ color: MUTED }}>
        <span style={{ color: ACCENT }}>+ Piece</span>
        <span>Bring front</span>
        <span>Send back</span>
        <span>Remove</span>
      </div>
    </div>
  )
}

export function PlanPackingScreen() {
  const items = [
    { name: 'White linen shirt', meta: 'Used in 3 outfits', done: true },
    { name: 'Wool trousers', meta: 'Used in 2 outfits', done: true },
    { name: 'Everyday sneakers', meta: 'Used in 4 outfits', done: false },
    { name: 'Passport & charger', meta: 'Travel essential', done: false },
  ]
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <Title kicker="Da Nang · Dec 20–24" title="Trip packing" />
      <Card className="mx-[0.9em] p-[0.75em]">
        <div className="flex items-center justify-between text-[0.72em] font-semibold" style={{ color: INK }}>
          <span>5 planned outfits</span>
          <span style={{ color: GREEN }}>18 / 24 packed</span>
        </div>
        <div className="mt-[0.5em] h-[0.45em] overflow-hidden rounded-full bg-[#EFE9E1]">
          <div className="h-full w-[75%] rounded-full" style={{ background: GREEN }} />
        </div>
      </Card>
      <div className="mt-[0.65em] flex flex-col gap-[0.45em] px-[0.9em]">
        {items.map((it) => (
          <Card key={it.name} className="flex items-center gap-[0.65em] p-[0.65em]">
            <span
              className="grid size-[1.3em] shrink-0 place-items-center rounded-full text-[0.65em] font-bold"
              style={it.done ? { background: GREEN, color: 'white' } : { border: '0.1em solid #cbd5e1', color: 'transparent' }}
            >
              ✓
            </span>
            <span className="min-w-0 flex-1">
              <span className={`block truncate text-[0.76em] font-semibold ${it.done ? 'line-through opacity-55' : ''}`} style={{ color: INK }}>
                {it.name}
              </span>
              <span className="block text-[0.58em]" style={{ color: MUTED }}>
                {it.meta}
              </span>
            </span>
          </Card>
        ))}
      </div>
    </div>
  )
}

export function InsightsScreen() {
  return (
    <div className="flex h-full flex-col" style={{ background: PAPER }}>
      <Title kicker="Your wardrobe" title="Insights" />
      <div className="mx-[0.9em] grid grid-cols-2 gap-[0.55em]">
        <Card className="p-[0.7em]">
          <p className="text-[0.62em]" style={{ color: MUTED }}>
            Closet value
          </p>
          <p className="mt-[0.15em] text-[1.35em] font-bold tabular-nums" style={{ color: INK }}>
            $3,240
          </p>
        </Card>
        <Card className="p-[0.7em]">
          <p className="text-[0.62em]" style={{ color: MUTED }}>
            Unworn 90d
          </p>
          <p className="mt-[0.15em] text-[1.35em] font-bold tabular-nums" style={{ color: '#9F1239' }}>
            6 pieces
          </p>
        </Card>
      </div>
      <Card className="mx-[0.9em] mt-[0.65em] p-[0.75em]">
        <p className="text-[0.75em] font-semibold" style={{ color: INK }}>
          Best cost per wear
        </p>
        <div className="mt-[0.55em] space-y-[0.5em]">
          {[
            ['Everyday sneakers', '$0.85 / wear', '94%'],
            ['Linen shirt', '$2.10 / wear', '68%'],
            ['Wool trousers', '$3.40 / wear', '48%'],
          ].map(([name, val, w]) => (
            <div key={name}>
              <div className="flex justify-between text-[0.66em]">
                <span style={{ color: INK }}>{name}</span>
                <span className="font-semibold tabular-nums" style={{ color: GREEN }}>
                  {val}
                </span>
              </div>
              <div className="mt-[0.22em] h-[0.35em] rounded-full bg-[#F1ECE6]">
                <div className="h-full rounded-full" style={{ width: w, background: ACCENT }} />
              </div>
            </div>
          ))}
        </div>
      </Card>
    </div>
  )
}
