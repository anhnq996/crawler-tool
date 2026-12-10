import Link from 'next/link'
import AppIcon from './AppIcon'
import { ArrowRightIcon, CalculatorIcon, CalendarIcon, ChartIcon, ShirtIcon } from './Icons'
import { appBySlug, type ToolInfo } from './data'

const ICONS = { chart: ChartIcon, calculator: CalculatorIcon, calendar: CalendarIcon, shirt: ShirtIcon }

/** Link card for a free in-browser tool, tinted with its related app's accent. */
export default function ToolCard({ tool, headingLevel = 'h3' }: { tool: ToolInfo; headingLevel?: 'h2' | 'h3' | 'h4' }) {
  const app = appBySlug(tool.app)
  const Icon = ICONS[tool.icon]
  const H = headingLevel
  return (
    <article className="group relative flex h-full flex-col rounded-[20px] bg-canvas p-6 ring-1 ring-line transition-colors hover:bg-white hover:ring-line-strong">
      <span className="grid size-11 place-items-center rounded-xl" style={{ background: app.accentSoft, color: app.accent }}>
        <Icon width={22} height={22} />
      </span>
      <H className="mt-6 text-[17px] leading-snug font-semibold tracking-[-0.01em] text-ink">
        <Link href={tool.href} className="after:absolute after:inset-0 after:rounded-[20px]">
          {tool.title}
        </Link>
      </H>
      <p className="mt-2 text-[15px] leading-relaxed text-ink-muted">{tool.body}</p>
      <div className="mt-auto flex items-center justify-between pt-6">
        <span className="flex items-center gap-2 text-[13px] text-ink-muted">
          <AppIcon app={app} size={20} />
          From {app.name}
        </span>
        <ArrowRightIcon width={18} height={18} className="text-ink transition-transform group-hover:translate-x-0.5" />
      </div>
    </article>
  )
}
