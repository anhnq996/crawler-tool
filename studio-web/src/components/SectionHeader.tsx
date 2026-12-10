import Link from 'next/link'
import { ArrowRightIcon } from './Icons'
import { Reveal } from './MotionPrimitives'

type Props = {
  id: string
  eyebrow?: string
  title: string
  intro?: string
  action?: { label: string; href: string }
  align?: 'left' | 'center'
}

/** Section eyebrow + h2 + intro, with an optional "view all" link. `id` is used for aria-labelledby. */
export default function SectionHeader({ id, eyebrow, title, intro, action, align = 'left' }: Props) {
  const center = align === 'center'
  return (
    <Reveal y={18} className={`mb-10 flex flex-col gap-5 @3xl:mb-14 ${center ? 'items-center text-center' : '@3xl:flex-row @3xl:items-end @3xl:justify-between'}`}>
      <div className={center ? 'max-w-[640px]' : 'max-w-[620px]'}>
        {eyebrow && <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">{eyebrow}</p>}
        <h2 id={id} className="mt-3 text-[30px] leading-[1.12] font-semibold tracking-[-0.03em] text-balance text-ink @3xl:text-[42px]">
          {title}
        </h2>
        {intro && <p className="mt-4 text-[17px] leading-relaxed text-ink-soft @3xl:text-[18px]">{intro}</p>}
      </div>
      {action && (
        <Link href={action.href} className="group inline-flex shrink-0 items-center gap-1.5 text-[15px] font-medium text-ink">
          {action.label}
          <ArrowRightIcon width={16} height={16} className="transition-transform duration-300 ease-[cubic-bezier(0.22,1,0.36,1)] group-hover:translate-x-1" />
        </Link>
      )}
    </Reveal>
  )
}
