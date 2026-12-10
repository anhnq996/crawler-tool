import { APPS, BRAND_VALUES, LEGAL_APPS, TOOLS, type AppInfo, type ToolInfo } from '@/components/data'
import { localePath, type Locale } from './config'
import type { UiMessages } from './I18nProvider'
import type { LegalMessages } from './loader'

export function localizedAppBySlug(slug: string, ui: UiMessages, locale: Locale): AppInfo {
  const base = APPS.find((a) => a.slug === slug) ?? APPS[0]
  const t = ui.apps[base.slug as keyof UiMessages['apps']]
  if (!t) {
    return { ...base, href: localePath(base.href, locale) }
  }
  const highlightLabel = 'highlightLabel' in t ? t.highlightLabel : undefined
  return {
    ...base,
    category: t.category,
    short: t.short,
    tagline: t.tagline,
    description: t.description,
    href: localePath(base.href, locale),
    highlight: base.highlight && highlightLabel ? { ...base.highlight, label: highlightLabel } : base.highlight,
  }
}

export function getLocalizedApps(ui: UiMessages, locale: Locale): AppInfo[] {
  return APPS.map((a) => localizedAppBySlug(a.slug, ui, locale))
}

export function legalAppBySlug(slug: string, ui: UiMessages, locale: Locale, legal?: LegalMessages): AppInfo {
  const base = LEGAL_APPS.find((a) => a.slug === slug) ?? LEGAL_APPS[0]
  const meta = legal?.appMeta?.[base.slug as keyof LegalMessages['appMeta']]
  const uiApp = ui.apps[base.slug as keyof UiMessages['apps']]
  const highlightLabel =
    meta && 'highlightLabel' in meta
      ? meta.highlightLabel
      : uiApp && 'highlightLabel' in uiApp
        ? uiApp.highlightLabel
        : undefined
  return {
    ...base,
    category: meta?.category ?? uiApp?.category ?? base.category,
    short: meta?.short ?? uiApp?.short ?? base.short,
    tagline: meta?.tagline ?? uiApp?.tagline ?? base.tagline,
    description: meta?.description ?? uiApp?.description ?? base.description,
    href: localePath(base.href, locale),
    highlight: base.highlight && highlightLabel ? { ...base.highlight, label: highlightLabel } : base.highlight,
  }
}

export function getLocalizedLegalApps(ui: UiMessages, locale: Locale, legal?: LegalMessages): AppInfo[] {
  return LEGAL_APPS.map((a) => legalAppBySlug(a.slug, ui, locale, legal))
}

export function getLocalizedTools(ui: UiMessages, locale: Locale): ToolInfo[] {
  return TOOLS.map((t) => {
    const loc = ui.toolsMeta[t.slug as keyof UiMessages['toolsMeta']]
    return {
      ...t,
      title: loc?.title ?? t.title,
      body: loc?.body ?? t.body,
      href: localePath(t.href, locale),
    }
  })
}

export function getLocalizedBrandValues(ui: UiMessages) {
  return BRAND_VALUES.map((v) => ({
    key: v.key,
    title: ui.brandValues[v.key].title,
    body: ui.brandValues[v.key].body,
  }))
}
