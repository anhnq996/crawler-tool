import Link from 'next/link'
import AppIcon from './AppIcon'
import { ArrowRightIcon, CalculatorIcon, CalendarIcon, ChartIcon, SoundWaveIcon } from './Icons'
import { appBySlug, type ToolInfo } from './data'
import { DEFAULT_LOCALE, interpolate, localePath, type Locale } from '@/i18n/config'
import type { UiMessages } from '@/i18n/I18nProvider'
import enUi from '@/i18n/locales/en/ui.json'

const ICONS = { chart: ChartIcon, calculator: CalculatorIcon, calendar: CalendarIcon, wave: SoundWaveIcon }

/** Link card for a free in-browser tool, tinted with its related app's accent. */
export default function ToolCard({
  tool,
  headingLevel = 'h3',
  locale = DEFAULT_LOCALE,
  ui = enUi,
}: {
  tool: ToolInfo
  headingLevel?: 'h2' | 'h3' | 'h4'
  locale?: Locale
  ui?: UiMessages
}) {
  const app = appBySlug(tool.app)
  const Icon = ICONS[tool.icon]
  const H = headingLevel
  const href = localePath(tool.href, locale)
  return (
    <article className="hb-card-lift group relative flex h-full flex-col rounded-[20px] bg-canvas p-6 shadow-[0_0_0_1px_var(--color-line)] hover:bg-white hover:shadow-[0_0_0_1px_var(--color-line-strong),0_18px_36px_-22px_rgba(15,23,42,0.18)]">
      <span
        className="grid size-11 place-items-center rounded-xl transition-transform duration-400 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:scale-110 group-hover:-rotate-3"
        style={{ background: app.accentSoft, color: app.accent }}
      >
        <Icon width={22} height={22} />
      </span>
      <H id={`tool-${tool.slug}`} className="mt-6 text-[17px] leading-snug font-semibold tracking-[-0.01em] text-ink">
        <Link href={href} className="after:absolute after:inset-0 after:rounded-[20px]">
          {tool.title}
        </Link>
      </H>
      <p className="mt-2 text-[15px] leading-relaxed text-ink-muted">{tool.body}</p>
      <div className="mt-auto flex items-center justify-between pt-6">
        <span className="flex items-center gap-2 text-[13px] text-ink-muted">
          <AppIcon app={app} size={20} />
          {interpolate(ui.common.fromApp, { name: app.name })}
        </span>
        <ArrowRightIcon
          width={18}
          height={18}
          className="text-ink transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1"
        />
      </div>
    </article>
  )
}
