import type { Metadata } from 'next'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import Breadcrumb from '@/components/Breadcrumb'
import ToolCard from '@/components/ToolCard'
import CtaBand from '@/components/CtaBand'
import { CheckIcon } from '@/components/Icons'
import { Reveal, StaggerGroup, StaggerItem } from '@/components/MotionPrimitives'
import { TOOLS } from '@/components/data'

export const metadata: Metadata = {
  title: 'Free Browser Tools — Health, Subscriptions & Wardrobe Calculators',
  description:
    'Free interactive calculators that run entirely in your browser: blood pressure category checker, subscription cost calculator, free-trial end-date calculator, and cost-per-wear calculator.',
  alternates: { canonical: '/tools' },
}

export default function ToolsIndexPage() {
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header current="Free Tools" />

      <main>
        <section className="mx-auto max-w-[1200px] px-5 pt-6 pb-20 @3xl:px-10 @3xl:pt-8 @3xl:pb-28">
          <Breadcrumb
            items={[
              { label: 'Home', href: '/' },
              { label: 'Free Tools', href: '/tools' },
            ]}
          />

          <Reveal immediate y={18} className="mt-10 max-w-[760px] @3xl:mt-14">
            <p className="text-[13px] font-semibold tracking-[0.08em] text-ink-muted uppercase">Free Tools</p>
            <h1 className="mt-3 text-[40px] leading-[1.05] font-semibold tracking-[-0.04em] text-balance text-ink @3xl:text-[60px]">
              Handy calculators that run right in your browser
            </h1>
            <p className="mt-5 text-[18px] leading-relaxed text-ink-soft @3xl:text-[20px]">
              No sign-up, no email gate, and nothing you enter is saved or sent to any server.
            </p>
            <ul className="mt-6 flex flex-wrap gap-x-5 gap-y-2">
              {['100% free', 'No sign-up', 'Runs offline in your browser'].map((b) => (
                <li key={b} className="flex items-center gap-1.5 text-[14px] font-medium text-ink-soft">
                  <CheckIcon width={15} height={15} strokeWidth={2.5} className="text-savings" />
                  {b}
                </li>
              ))}
            </ul>
          </Reveal>

          <StaggerGroup className="mt-12 grid gap-5 @xl:grid-cols-2">
            {TOOLS.map((t) => (
              <StaggerItem key={t.slug} className="h-full">
                <ToolCard tool={t} headingLevel="h2" />
              </StaggerItem>
            ))}
          </StaggerGroup>
        </section>

        <div className="pb-20 @3xl:pb-28">
          <CtaBand
            title="Want these tools in your pocket?"
            body="Our iPhone apps bring reminders, offline logs, and clean exports with zero ads and zero accounts."
            secondary={{ label: 'See all apps', href: '/apps' }}
          />
        </div>
      </main>

      <Footer />
    </div>
  )
}
