'use client'

import { createContext, useContext, type ReactNode } from 'react'
import { DEFAULT_LOCALE, localePath, type Locale } from './config'
import enUi from './locales/en/ui.json'

export type UiMessages = typeof enUi

type I18nContextValue = {
  locale: Locale
  ui: UiMessages
  lpath: (path: string) => string
}

const DEFAULT_VALUE: I18nContextValue = {
  locale: DEFAULT_LOCALE,
  ui: enUi,
  lpath: (path: string) => localePath(path, DEFAULT_LOCALE),
}

const I18nContext = createContext<I18nContextValue>(DEFAULT_VALUE)

export function I18nProvider({
  locale,
  ui,
  children,
}: {
  locale: Locale
  ui: UiMessages
  children: ReactNode
}) {
  const value: I18nContextValue = {
    locale,
    ui,
    lpath: (path: string) => localePath(path, locale),
  }
  return <I18nContext.Provider value={value}>{children}</I18nContext.Provider>
}

export function useI18n(): I18nContextValue {
  return useContext(I18nContext)
}
