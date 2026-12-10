'use client'

import Link from 'next/link'
import Header from '@/components/Header'
import Footer from '@/components/Footer'
import { useI18n } from '@/i18n/I18nProvider'

export default function NotFound() {
  const { locale, ui, lpath } = useI18n()
  return (
    <div className="@container flex min-h-screen flex-col bg-canvas">
      <Header />
      <main className="mx-auto flex w-full max-w-[1200px] flex-1 flex-col items-start justify-center px-5 py-24 @3xl:px-10">
        <p className="font-mono text-[13px] font-semibold tracking-wider text-ink-muted uppercase">404</p>
        <h1 className="mt-3 text-[38px] leading-[1.08] font-semibold tracking-[-0.035em] text-ink @3xl:text-[52px]">
          {ui.notFound.title}
        </h1>
        <p className="mt-4 max-w-[520px] text-[17px] leading-relaxed text-ink-soft">
          {ui.notFound.body}
        </p>
        <div className="mt-8 flex flex-wrap gap-3">
          <Link href={lpath('/')} className="inline-flex h-12 items-center rounded-full bg-ink px-6 text-[15px] font-medium text-white hover:bg-[#1e293b]">
            {ui.notFound.backHome}
          </Link>
          <Link href={lpath('/apps')} className="inline-flex h-12 items-center rounded-full bg-white px-6 text-[15px] font-medium text-ink ring-1 ring-line hover:ring-line-strong">
            {ui.notFound.browseApps}
          </Link>
          <Link href={lpath('/tools')} className="inline-flex h-12 items-center rounded-full bg-white px-6 text-[15px] font-medium text-ink ring-1 ring-line hover:ring-line-strong">
            {ui.notFound.freeTools}
          </Link>
        </div>
      </main>
      <Footer locale={locale} ui={ui} />
    </div>
  )
}
