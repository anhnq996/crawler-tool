import type { Metadata } from 'next'
import { Inter } from 'next/font/google'
import type { ReactNode } from 'react'
import { MotionProvider } from '@/components/MotionPrimitives'
import './globals.css'

const inter = Inter({
  subsets: ['latin', 'vietnamese'],
  weight: ['400', '500', '600', '700'],
  variable: '--font-inter',
  display: 'swap',
})

export const metadata: Metadata = {
  metadataBase: new URL('https://helpfulbench.com'),
  title: {
    default: 'HelpfulBench — Calm, Private iOS Apps You Pay For Once',
    template: '%s | HelpfulBench',
  },
  description:
    'HelpfulBench makes calm, private iPhone apps: PulseLog, ClosetCraft, and Kanso. No ads, no accounts, data stays on your device, and you pay once.',
  alternates: {
    types: {
      'application/rss+xml': '/feed.xml',
    },
  },
  icons: {
    icon: '/favicon.png',
    apple: '/favicon.png',
  },
  openGraph: {
    type: 'website',
    siteName: 'HelpfulBench',
    locale: 'en_US',
  },
  twitter: {
    card: 'summary_large_image',
  },
}

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={inter.variable}>
      <head>
        <link rel="help" type="text/plain" title="LLMs Knowledge Index" href="https://helpfulbench.com/llms.txt" />
        <link rel="alternate" type="text/plain" title="LLMs Full Knowledge Base" href="https://helpfulbench.com/llms-full.txt" />
        <link rel="alternate" type="application/rss+xml" title="HelpfulBench RSS Feed" href="https://helpfulbench.com/feed.xml" />
      </head>
      <body>
        <MotionProvider>{children}</MotionProvider>
      </body>
    </html>
  )
}
