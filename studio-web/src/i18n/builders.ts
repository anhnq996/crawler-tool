import type { Cell } from '@/components/ComparisonTable'
import { COMPARE_CONTENT, LANDING_CONTENT, PRIVACY_DOCS, TOOL_CONTENT } from '@/content'
import { SUPPORT_DOCS, type PrivacyDoc, type SupportDoc } from '@/content/legal'
import type { LandingContent } from '@/templates/AppLandingPage'
import type { ComparisonContent } from '@/templates/ComparisonPage'
import type { ToolContent } from '@/templates/ToolPage'
import { SITE_URL, getLanguageOption, localePath, type Locale } from './config'
import { getComparesContent, getLandings, getLegalContent, getToolsContent, getUi, type UiMessages } from './loader'
import {
  getLocalizedApps,
  getLocalizedBrandValues,
  getLocalizedLegalApps,
  getLocalizedTools,
  legalAppBySlug,
  localizedAppBySlug,
} from './shared'

export {
  getLocalizedApps,
  getLocalizedBrandValues,
  getLocalizedLegalApps,
  getLocalizedTools,
  legalAppBySlug,
  localizedAppBySlug,
}

function mergeCell(baseCell: Cell, text: string): Cell {
  if (typeof baseCell === 'string') return text
  return { mark: baseCell.mark, text }
}

export async function getLocalizedLanding(
  slug: string,
  locale: Locale,
): Promise<{ content: LandingContent; ui: UiMessages } | null> {
  const base = LANDING_CONTENT[slug]
  if (!base) return null

  const [ui, landings] = await Promise.all([getUi(locale), getLandings(locale)])
  const loc = landings[slug as keyof typeof landings]
  if (!loc) return null

  const app = localizedAppBySlug(slug, ui, locale)
  const langOpt = getLanguageOption(locale)

  const content: LandingContent = {
    app,
    seo: {
      title: loc.seo.title,
      description: loc.seo.description,
      canonical: `${SITE_URL}${localePath(`/apps/${slug}`, locale)}`,
    },
    breadcrumb: [
      { label: ui.common.home, href: localePath('/', locale) },
      { label: ui.common.apps, href: localePath('/apps', locale) },
      { label: app.name, href: localePath(`/apps/${slug}`, locale) },
    ],
    hero: {
      screen: base.hero.screen,
      title: loc.hero.title,
      subtitle: loc.hero.subtitle,
      trust: loc.hero.trust,
    },
    pain: base.pain
      ? {
          eyebrow: loc.pain.eyebrow,
          title: loc.pain.title,
          intro: loc.pain.intro,
          fixLabel: loc.pain.fixLabel,
          items: loc.pain.items,
        }
      : undefined,
    features: base.features
      ? {
          eyebrow: loc.features.eyebrow,
          title: loc.features.title,
          intro: loc.features.intro,
          items: base.features.items.map((item, idx) => {
            const locItem = loc.features.items[idx]
            return {
              screen: item.screen,
              darkScreen: item.darkScreen,
              eyebrow: locItem?.eyebrow ?? item.eyebrow,
              tag: locItem && locItem.tag ? locItem.tag : undefined,
              title: locItem?.title ?? item.title,
              body: locItem?.body ?? item.body,
              points: locItem?.points ?? item.points,
            }
          }),
        }
      : undefined,
    screenshots: base.screenshots
      ? {
          eyebrow: loc.screenshots.eyebrow,
          title: loc.screenshots.title,
          intro: loc.screenshots.intro,
          items: base.screenshots.items.map((item, idx) => {
            const locItem = loc.screenshots.items[idx]
            return {
              screen: item.screen,
              dark: item.dark,
              title: locItem?.title ?? item.title,
              caption: locItem?.caption ?? item.caption,
            }
          }),
        }
      : undefined,
    pricing: base.pricing
      ? {
          eyebrow: loc.pricing.eyebrow,
          title: loc.pricing.title,
          intro: loc.pricing.intro,
          note: loc.pricing.note,
          comparison:
            'comparison' in loc.pricing && loc.pricing.comparison
              ? loc.pricing.comparison
              : base.pricing.comparison,
          plans: loc.pricing.plans.map((locPlan, idx) => {
            const fallback = base.pricing!.plans[idx]
            return {
              ...fallback,
              name: locPlan.name,
              price: locPlan.price,
              cadence: locPlan.cadence,
              description: locPlan.description,
              featuresLabel: locPlan.featuresLabel || undefined,
              tag: locPlan.tag || undefined,
              ctaNote: locPlan.ctaNote || undefined,
              features: locPlan.features,
              highlight: fallback ? fallback.highlight : idx === loc.pricing.plans.length - 1,
            }
          }),
        }
      : undefined,
    compare: base.compare
      ? {
          eyebrow: loc.compare.eyebrow,
          title: loc.compare.title,
          intro: loc.compare.intro,
          caption: loc.compare.caption,
          link: base.compare.link
            ? {
                label: loc.compare.linkLabel,
                href: localePath(base.compare.link.href, locale),
              }
            : undefined,
          columns: base.compare.columns.map((c, idx) => ({
            ...c,
            name: loc.compare.columnNames[idx] ?? c.name,
            note: loc.compare.columnNotes[idx] || undefined,
          })),
          rows: base.compare.rows.map((r, rIdx) => {
            const locRow = loc.compare.rows[rIdx]
            return {
              label: locRow?.label ?? r.label,
              cells: r.cells.map((cell, cIdx) => mergeCell(cell, locRow?.cells[cIdx] ?? '')),
            }
          }),
        }
      : undefined,
    faq: loc.faq,
    cta: base.cta
      ? {
          title: loc.cta.title,
          body: loc.cta.body,
          secondary: base.cta.secondary
            ? {
                label: loc.cta.secondaryLabel,
                href: localePath(base.cta.secondary.href, locale),
              }
            : undefined,
        }
      : undefined,
    disclaimer: 'disclaimer' in loc && loc.disclaimer ? loc.disclaimer : undefined,
    schema: base.schema
      ? {
          ...base.schema,
          inLanguage: langOpt.hreflang,
          url: `${SITE_URL}${localePath(`/apps/${slug}`, locale)}`,
          description: loc.schemaDescription,
        }
      : undefined,
  }

  return { content, ui }
}

export async function getLocalizedToolPage(
  slug: string,
  locale: Locale,
): Promise<{ content: ToolContent; ui: UiMessages } | null> {
  const base = TOOL_CONTENT[slug]
  if (!base) return null

  const [ui, tools] = await Promise.all([getUi(locale), getToolsContent(locale)])
  const loc = tools[slug as keyof typeof tools]
  if (!loc) return null

  const app = localizedAppBySlug(base.app.slug, ui, locale)

  const content: ToolContent = {
    slug: base.slug,
    app,
    seo: {
      title: loc.seo.title,
      description: loc.seo.description,
      canonical: `${SITE_URL}${localePath(`/tools/${slug}`, locale)}`,
    },
    breadcrumb: [
      { label: ui.common.home, href: localePath('/', locale) },
      { label: ui.common.freeTools, href: localePath('/tools', locale) },
      { label: loc.breadcrumbLabel, href: localePath(`/tools/${slug}`, locale) },
    ],
    title: loc.title,
    titleTail: loc.titleTail || undefined,
    intro: loc.intro,
    Tool: base.Tool,
    badges: loc.badges,
    cta: loc.cta,
    howTo: {
      title: loc.howTo.title,
      steps: loc.howTo.steps,
      sections: loc.howTo.sections?.map((sec) => ({
        title: sec.title,
        paragraphs: sec.paragraphs,
        list: sec.list && sec.list.length > 0 ? sec.list : undefined,
      })),
    },
    faq: loc.faq,
    disclaimer: 'disclaimer' in loc && loc.disclaimer ? loc.disclaimer : undefined,
  }

  return { content, ui }
}

export async function getLocalizedComparePage(
  slug: string,
  locale: Locale,
): Promise<{ content: ComparisonContent; ui: UiMessages } | null> {
  const base = COMPARE_CONTENT[slug]
  if (!base) return null

  const [ui, compares] = await Promise.all([getUi(locale), getComparesContent(locale)])
  const loc = compares[slug as keyof typeof compares]
  if (!loc) return null

  const app = localizedAppBySlug(base.app.slug, ui, locale)

  const content: ComparisonContent = {
    app,
    competitors: base.competitors.map((c, idx) => ({
      ...c,
      name: loc.competitorNames[idx] ?? c.name,
      maker: loc.competitorMakers[idx] ?? c.maker,
    })),
    seo: {
      title: loc.seo.title,
      description: loc.seo.description,
      canonical: `${SITE_URL}${localePath(`/compare/${slug}`, locale)}`,
    },
    breadcrumb: [
      { label: ui.common.home, href: localePath('/', locale) },
      { label: ui.common.compare, href: localePath('/compare', locale) },
      { label: loc.breadcrumbLabel, href: localePath(`/compare/${slug}`, locale) },
    ],
    hero: {
      eyebrow: loc.hero.eyebrow,
      title: loc.hero.title,
      intro: loc.hero.intro,
      byline: loc.hero.byline,
      updated: {
        iso: base.hero.updated.iso,
        label: loc.hero.updatedLabel,
      },
    },
    verdict: {
      summary: loc.verdict.summary,
      picks: base.verdict.picks.map((p, idx) => ({
        ...p,
        label: loc.verdict.picks[idx]?.label ?? p.label,
        body: loc.verdict.picks[idx]?.body ?? p.body,
      })),
    },
    table: {
      title: loc.table.title,
      caption: loc.table.caption,
      columns: base.table.columns.map((c, idx) => ({
        ...c,
        name: loc.table.columnNames[idx] ?? c.name,
        note: loc.table.columnNotes[idx] || undefined,
      })),
      rows: base.table.rows.map((r, rIdx) => {
        const locRow = loc.table.rows[rIdx]
        return {
          label: locRow?.label ?? r.label,
          cells: r.cells.map((cell, cIdx) => mergeCell(cell, locRow?.cells[cIdx] ?? '')),
        }
      }),
      footnote: loc.table.footnote || undefined,
    },
    whoShouldSwitch: base.whoShouldSwitch
      ? {
          title: loc.whoShouldSwitch.title,
          intro: loc.whoShouldSwitch.intro,
          switchTitle: loc.whoShouldSwitch.switchTitle,
          switchItems: loc.whoShouldSwitch.switchItems,
          stayTitle: loc.whoShouldSwitch.stayTitle,
          stayItems: loc.whoShouldSwitch.stayItems,
        }
      : undefined,
    prosCons: base.prosCons
      ? {
          title: loc.prosCons.title,
          entries: base.prosCons.entries.map((e, idx) => {
            const locEntry = loc.prosCons.entries[idx]
            return {
              app: e.app ? app : undefined,
              competitor: e.competitor
                ? {
                    ...e.competitor,
                    name: locEntry?.name ?? e.competitor.name,
                    maker: locEntry?.maker || e.competitor.maker,
                  }
                : undefined,
              bestFor: locEntry?.bestFor ?? e.bestFor,
              pros: locEntry?.pros ?? e.pros,
              cons: locEntry?.cons ?? e.cons,
            }
          }),
        }
      : undefined,
    migration: base.migration
      ? {
          title: loc.migration.title,
          intro: loc.migration.intro,
          steps: loc.migration.steps.map((s) => ({
            title: s.title,
            body: s.body,
            notes: s.notes && s.notes.length > 0 ? s.notes : undefined,
          })),
        }
      : undefined,
    methodology: base.methodology
      ? {
          reviewed: loc.methodology.reviewed,
          method: loc.methodology.method,
          disclosure: loc.methodology.disclosure,
          sources: base.methodology.sources.map((s, idx) => ({
            label: loc.methodology.sourceLabels[idx] ?? s.label,
            href: s.href.startsWith('/') ? localePath(s.href, locale) : s.href,
          })),
          corrections: {
            label: loc.methodology.correctionsLabel,
            href: localePath(base.methodology.corrections.href, locale),
          },
        }
      : undefined,
    faq: loc.faq,
    cta: {
      title: loc.cta.title,
      body: loc.cta.body,
      secondary: base.cta.secondary
        ? {
            label: loc.cta.secondaryLabel,
            href: localePath(base.cta.secondary.href, locale),
          }
        : undefined,
    },
    trademarkNote: loc.trademarkNote || undefined,
  }

  return { content, ui }
}

export async function getLocalizedAllCompares(
  locale: Locale,
): Promise<{ entries: [string, ComparisonContent][]; ui: UiMessages }> {
  const [ui] = await Promise.all([getUi(locale)])
  const slugs = Object.keys(COMPARE_CONTENT)
  const loaded = await Promise.all(slugs.map((slug) => getLocalizedComparePage(slug, locale)))
  const entries: [string, ComparisonContent][] = []
  slugs.forEach((slug, i) => {
    const res = loaded[i]
    if (res) entries.push([slug, res.content])
  })
  return { entries, ui }
}

export async function getLocalizedPrivacyDoc(
  slug: string,
  locale: Locale,
): Promise<{ doc: PrivacyDoc; ui: UiMessages } | null> {
  const base = PRIVACY_DOCS[slug]
  if (!base) return null

  const [ui, legal] = await Promise.all([getUi(locale), getLegalContent(locale)])
  const loc = legal.privacy[slug as keyof typeof legal.privacy]
  if (!loc) return null

  const app = legalAppBySlug(slug, ui, locale, legal)
  const doc: PrivacyDoc = {
    app,
    updated: loc.updated,
    summary: [loc.summary[0], loc.summary[1], loc.summary[2]],
    sections: loc.sections,
  }
  return { doc, ui }
}

export async function getLocalizedSupportDoc(
  slug: string,
  locale: Locale,
): Promise<{ doc: SupportDoc; ui: UiMessages } | null> {
  const base = SUPPORT_DOCS[slug]
  if (!base) return null

  const [ui, legal] = await Promise.all([getUi(locale), getLegalContent(locale)])
  const loc = legal.support[slug as keyof typeof legal.support]
  if (!loc) return null

  const app = legalAppBySlug(slug, ui, locale, legal)
  const doc: SupportDoc = {
    app,
    intro: loc.intro,
    email: base.email,
    groups: loc.groups,
  }
  return { doc, ui }
}
