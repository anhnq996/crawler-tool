import { APPS, BRAND_VALUES, TOOLS, type AppInfo, type ToolInfo } from '@/components/data'
import { localePath, type Locale } from './config'
import type { UiMessages } from './I18nProvider'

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
