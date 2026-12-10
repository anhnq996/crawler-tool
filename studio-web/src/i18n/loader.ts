import type { Locale } from './config'
import type enUi from './locales/en/ui.json'
import type enLandings from './locales/en/landings.json'
import type enTools from './locales/en/tools.json'
import type enCompares from './locales/en/compares.json'
import type enLegal from './locales/en/legal.json'

export type UiMessages = typeof enUi
export type LandingsMessages = typeof enLandings
export type ToolsMessages = typeof enTools
export type ComparesMessages = typeof enCompares
export type LegalMessages = typeof enLegal

export async function getUi(locale: Locale): Promise<UiMessages> {
  switch (locale) {
    case 'en-GB':
      return (await import('./locales/en-GB/ui.json')).default
    case 'vi':
      return (await import('./locales/vi/ui.json')).default
    case 'ja':
      return (await import('./locales/ja/ui.json')).default
    case 'ko':
      return (await import('./locales/ko/ui.json')).default
    case 'de':
      return (await import('./locales/de/ui.json')).default
    case 'fr':
      return (await import('./locales/fr/ui.json')).default
    case 'es':
      return (await import('./locales/es/ui.json')).default
    case 'it':
      return (await import('./locales/it/ui.json')).default
    case 'pt-BR':
      return (await import('./locales/pt-BR/ui.json')).default
    case 'pt-PT':
      return (await import('./locales/pt-PT/ui.json')).default
    case 'nl':
      return (await import('./locales/nl/ui.json')).default
    case 'pl':
      return (await import('./locales/pl/ui.json')).default
    case 'sv':
      return (await import('./locales/sv/ui.json')).default
    case 'da':
      return (await import('./locales/da/ui.json')).default
    case 'nb':
      return (await import('./locales/nb/ui.json')).default
    case 'fi':
      return (await import('./locales/fi/ui.json')).default
    case 'cs':
      return (await import('./locales/cs/ui.json')).default
    case 'tr':
      return (await import('./locales/tr/ui.json')).default
    case 'zh-Hans':
      return (await import('./locales/zh-Hans/ui.json')).default
    case 'zh-Hant':
      return (await import('./locales/zh-Hant/ui.json')).default
    case 'th':
      return (await import('./locales/th/ui.json')).default
    case 'id':
      return (await import('./locales/id/ui.json')).default
    case 'en':
    default:
      return (await import('./locales/en/ui.json')).default
  }
}

export async function getLandings(locale: Locale): Promise<LandingsMessages> {
  switch (locale) {
    case 'en-GB':
      return (await import('./locales/en-GB/landings.json')).default
    case 'vi':
      return (await import('./locales/vi/landings.json')).default
    case 'ja':
      return (await import('./locales/ja/landings.json')).default
    case 'ko':
      return (await import('./locales/ko/landings.json')).default
    case 'de':
      return (await import('./locales/de/landings.json')).default
    case 'fr':
      return (await import('./locales/fr/landings.json')).default
    case 'es':
      return (await import('./locales/es/landings.json')).default
    case 'it':
      return (await import('./locales/it/landings.json')).default
    case 'pt-BR':
      return (await import('./locales/pt-BR/landings.json')).default
    case 'pt-PT':
      return (await import('./locales/pt-PT/landings.json')).default
    case 'nl':
      return (await import('./locales/nl/landings.json')).default
    case 'pl':
      return (await import('./locales/pl/landings.json')).default
    case 'sv':
      return (await import('./locales/sv/landings.json')).default
    case 'da':
      return (await import('./locales/da/landings.json')).default
    case 'nb':
      return (await import('./locales/nb/landings.json')).default
    case 'fi':
      return (await import('./locales/fi/landings.json')).default
    case 'cs':
      return (await import('./locales/cs/landings.json')).default
    case 'tr':
      return (await import('./locales/tr/landings.json')).default
    case 'zh-Hans':
      return (await import('./locales/zh-Hans/landings.json')).default
    case 'zh-Hant':
      return (await import('./locales/zh-Hant/landings.json')).default
    case 'th':
      return (await import('./locales/th/landings.json')).default
    case 'id':
      return (await import('./locales/id/landings.json')).default
    case 'en':
    default:
      return (await import('./locales/en/landings.json')).default
  }
}

export async function getToolsContent(locale: Locale): Promise<ToolsMessages> {
  switch (locale) {
    case 'en-GB':
      return (await import('./locales/en-GB/tools.json')).default
    case 'vi':
      return (await import('./locales/vi/tools.json')).default
    case 'ja':
      return (await import('./locales/ja/tools.json')).default
    case 'ko':
      return (await import('./locales/ko/tools.json')).default
    case 'de':
      return (await import('./locales/de/tools.json')).default
    case 'fr':
      return (await import('./locales/fr/tools.json')).default
    case 'es':
      return (await import('./locales/es/tools.json')).default
    case 'it':
      return (await import('./locales/it/tools.json')).default
    case 'pt-BR':
      return (await import('./locales/pt-BR/tools.json')).default
    case 'pt-PT':
      return (await import('./locales/pt-PT/tools.json')).default
    case 'nl':
      return (await import('./locales/nl/tools.json')).default
    case 'pl':
      return (await import('./locales/pl/tools.json')).default
    case 'sv':
      return (await import('./locales/sv/tools.json')).default
    case 'da':
      return (await import('./locales/da/tools.json')).default
    case 'nb':
      return (await import('./locales/nb/tools.json')).default
    case 'fi':
      return (await import('./locales/fi/tools.json')).default
    case 'cs':
      return (await import('./locales/cs/tools.json')).default
    case 'tr':
      return (await import('./locales/tr/tools.json')).default
    case 'zh-Hans':
      return (await import('./locales/zh-Hans/tools.json')).default
    case 'zh-Hant':
      return (await import('./locales/zh-Hant/tools.json')).default
    case 'th':
      return (await import('./locales/th/tools.json')).default
    case 'id':
      return (await import('./locales/id/tools.json')).default
    case 'en':
    default:
      return (await import('./locales/en/tools.json')).default
  }
}

export async function getComparesContent(locale: Locale): Promise<ComparesMessages> {
  switch (locale) {
    case 'en-GB':
      return (await import('./locales/en-GB/compares.json')).default
    case 'vi':
      return (await import('./locales/vi/compares.json')).default
    case 'ja':
      return (await import('./locales/ja/compares.json')).default
    case 'ko':
      return (await import('./locales/ko/compares.json')).default
    case 'de':
      return (await import('./locales/de/compares.json')).default
    case 'fr':
      return (await import('./locales/fr/compares.json')).default
    case 'es':
      return (await import('./locales/es/compares.json')).default
    case 'it':
      return (await import('./locales/it/compares.json')).default
    case 'pt-BR':
      return (await import('./locales/pt-BR/compares.json')).default
    case 'pt-PT':
      return (await import('./locales/pt-PT/compares.json')).default
    case 'nl':
      return (await import('./locales/nl/compares.json')).default
    case 'pl':
      return (await import('./locales/pl/compares.json')).default
    case 'sv':
      return (await import('./locales/sv/compares.json')).default
    case 'da':
      return (await import('./locales/da/compares.json')).default
    case 'nb':
      return (await import('./locales/nb/compares.json')).default
    case 'fi':
      return (await import('./locales/fi/compares.json')).default
    case 'cs':
      return (await import('./locales/cs/compares.json')).default
    case 'tr':
      return (await import('./locales/tr/compares.json')).default
    case 'zh-Hans':
      return (await import('./locales/zh-Hans/compares.json')).default
    case 'zh-Hant':
      return (await import('./locales/zh-Hant/compares.json')).default
    case 'th':
      return (await import('./locales/th/compares.json')).default
    case 'id':
      return (await import('./locales/id/compares.json')).default
    case 'en':
    default:
      return (await import('./locales/en/compares.json')).default
  }
}

export async function getLegalContent(locale: Locale): Promise<LegalMessages> {
  switch (locale) {
    case 'en-GB':
      return (await import('./locales/en-GB/legal.json')).default
    case 'vi':
      return (await import('./locales/vi/legal.json')).default
    case 'ja':
      return (await import('./locales/ja/legal.json')).default
    case 'ko':
      return (await import('./locales/ko/legal.json')).default
    case 'de':
      return (await import('./locales/de/legal.json')).default
    case 'fr':
      return (await import('./locales/fr/legal.json')).default
    case 'es':
      return (await import('./locales/es/legal.json')).default
    case 'it':
      return (await import('./locales/it/legal.json')).default
    case 'pt-BR':
      return (await import('./locales/pt-BR/legal.json')).default
    case 'pt-PT':
      return (await import('./locales/pt-PT/legal.json')).default
    case 'nl':
      return (await import('./locales/nl/legal.json')).default
    case 'pl':
      return (await import('./locales/pl/legal.json')).default
    case 'sv':
      return (await import('./locales/sv/legal.json')).default
    case 'da':
      return (await import('./locales/da/legal.json')).default
    case 'nb':
      return (await import('./locales/nb/legal.json')).default
    case 'fi':
      return (await import('./locales/fi/legal.json')).default
    case 'cs':
      return (await import('./locales/cs/legal.json')).default
    case 'tr':
      return (await import('./locales/tr/legal.json')).default
    case 'zh-Hans':
      return (await import('./locales/zh-Hans/legal.json')).default
    case 'zh-Hant':
      return (await import('./locales/zh-Hant/legal.json')).default
    case 'th':
      return (await import('./locales/th/legal.json')).default
    case 'id':
      return (await import('./locales/id/legal.json')).default
    case 'en':
    default:
      return (await import('./locales/en/legal.json')).default
  }
}
