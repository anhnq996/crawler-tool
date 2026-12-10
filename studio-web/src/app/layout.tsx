import type { Metadata } from 'next'
import { Inter } from 'next/font/google'
import type { ReactNode } from 'react'
import './globals.css'

const inter = Inter({
  subsets: ['latin', 'vietnamese'],
  weight: ['400', '500', '600', '700'],
  variable: '--font-inter',
  display: 'swap',
})

export const metadata: Metadata = {
  metadataBase: new URL('https://kanso.studio'),
  title: {
    default: 'Kanso Studio — Calm, Private iOS Apps You Pay For Once',
    template: '%s | Kanso Studio',
  },
  description:
    'Kanso Studio makes calm, private iPhone apps: PulseLog, ClosetCraft, and Kanso. No ads, no accounts, data stays on your device, and you pay once.',
  icons: {
    icon: '/favicon.png',
    apple: '/favicon.png',
  },
  openGraph: {
    type: 'website',
    siteName: 'Kanso Studio',
    locale: 'en_US',
  },
}

export default function RootLayout({ children }: { children: ReactNode }) {
  return (
    <html lang="en" className={inter.variable}>
      <body>{children}</body>
    </html>
  )
}
