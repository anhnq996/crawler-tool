import { LEGAL_APPS, type AppInfo } from '../../components/data'
import type { FaqItem } from '../../components/FaqAccordion'
import enLegal from '../../i18n/locales/en/legal.json'

export type PrivacyDoc = {
  app: AppInfo
  updated: string
  summary: [string, string, string]
  sections: { id: string; title: string; body: string[]; list?: string[] }[]
}

export type SupportDoc = {
  app: AppInfo
  intro: string
  email: string
  groups: { title: string; items: FaqItem[] }[]
}

type LegalSlug = keyof typeof enLegal.privacy

export const PRIVACY_DOCS: Record<string, PrivacyDoc> = Object.fromEntries(
  LEGAL_APPS.map((app) => {
    const raw = enLegal.privacy[app.slug as LegalSlug]
    const doc: PrivacyDoc = {
      app,
      updated: raw.updated,
      summary: [raw.summary[0], raw.summary[1], raw.summary[2]],
      sections: raw.sections,
    }
    return [app.slug, doc]
  }),
)

export const SUPPORT_DOCS: Record<string, SupportDoc> = Object.fromEntries(
  LEGAL_APPS.map((app) => {
    const raw = enLegal.support[app.slug as LegalSlug]
    const doc: SupportDoc = {
      app,
      intro: raw.intro,
      email: 'support@helpfulbench.com',
      groups: raw.groups,
    }
    return [app.slug, doc]
  }),
)
