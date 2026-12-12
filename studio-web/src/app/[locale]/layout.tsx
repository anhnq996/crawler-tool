import type { Metadata } from 'next'
import { Inter } from 'next/font/google'
import { notFound } from 'next/navigation'
import type { ReactNode } from 'react'
import { MotionProvider } from '@/components/MotionPrimitives'
import { DEFAULT_LOCALE, SITE_URL, getLanguageOption, isValidLocale } from '@/i18n/config'
import { I18nProvider } from '@/i18n/I18nProvider'
import { getUi } from '@/i18n/loader'
import '../globals.css'

const inter = Inter({
  subsets: ['latin', 'latin-ext', 'vietnamese'],
  weight: ['400', '500', '600', '700'],
  variable: '--font-inter',
  display: 'swap',
})

export const dynamicParams = true

export function generateStaticParams() {
  return [{ locale: DEFAULT_LOCALE }]
}

export async function generateMetadata({
  params,
}: {
  params: Promise<{ locale: string }>
}): Promise<Metadata> {
  const { locale: rawLocale } = await params
  if (!isValidLocale(rawLocale)) return {}
  const ui = await getUi(rawLocale)
  const lang = getLanguageOption(rawLocale)

  return {
    metadataBase: new URL(SITE_URL),
    title: {
      default: ui.meta.defaultTitle,
      template: ui.meta.titleTemplate,
    },
    description: ui.meta.description,
    icons: {
      icon: [
        { url: '/favicon.ico' },
        { url: '/favicon-96x96.png', sizes: '96x96', type: 'image/png' },
        { url: '/favicon.svg', type: 'image/svg+xml' },
      ],
      shortcut: '/favicon.ico',
      apple: '/apple-touch-icon.png',
    },
    manifest: '/site.webmanifest',
    appleWebApp: {
      title: 'HelpfulBench',
    },
    openGraph: {
      type: 'website',
      siteName: 'HelpfulBench',
      locale: lang.ogLocale,
      images: [{ url: '/opengraph-image', width: 1200, height: 630, alt: 'HelpfulBench' }],
    },
    twitter: {
      card: 'summary_large_image',
      images: ['/opengraph-image'],
    },
  }
}

export default async function LocaleLayout({
  children,
  params,
}: {
  children: ReactNode
  params: Promise<{ locale: string }>
}) {
  const { locale: rawLocale } = await params
  if (!isValidLocale(rawLocale)) {
    notFound()
  }
  const ui = await getUi(rawLocale)

  return (
    <html lang={rawLocale} className={inter.variable}>
      <head>
        <link rel="help" type="text/plain" title="LLMs Knowledge Index" href="https://helpfulbench.com/llms.txt" />
        <link rel="alternate" type="text/plain" title="LLMs Full Knowledge Base" href="https://helpfulbench.com/llms-full.txt" />
        <link rel="alternate" type="application/json" title="HelpfulBench AI Summary" href="https://helpfulbench.com/ai/summary.json" />
        <link rel="alternate" type="application/rss+xml" title="HelpfulBench RSS Feed" href="https://helpfulbench.com/feed.xml" />
      </head>
      <body>
        <I18nProvider locale={rawLocale} ui={ui}>
          <MotionProvider>{children}</MotionProvider>
        </I18nProvider>
      </body>
    </html>
  )
}
