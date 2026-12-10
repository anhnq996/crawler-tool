import type { LandingContent } from '../templates/AppLandingPage'
import type { ComparisonContent } from '../templates/ComparisonPage'
import type { ToolContent } from '../templates/ToolPage'
import { subscriptionCostCalculator } from './tools/subscription-cost-calculator'
import { bloodPressureChart } from './tools/blood-pressure-chart'
import { costPerWearCalculator } from './tools/cost-per-wear-calculator'
import { freeTrialEndDate } from './tools/free-trial-end-date'
import { pulselogContent } from './pulselog'
import { closetcraftContent } from './closetcraft'
import { kansoContent } from './kanso'
import { kansoVsBobbyRocketMoney } from './compare/kanso-vs-bobby-rocket-money'
import { pulselogVsCloudHealthApps } from './compare/pulselog-vs-cloud-health-apps'
import { closetcraftVsSubscriptionClosetApps } from './compare/closetcraft-vs-subscription-closet-apps'

/** Landing page content by app slug (/apps/:slug). */
export const LANDING_CONTENT: Record<string, LandingContent> = {
  pulselog: pulselogContent,
  closetcraft: closetcraftContent,
  kanso: kansoContent,
}

/** Comparison page content by URL slug (/compare/:slug). */
export const COMPARE_CONTENT: Record<string, ComparisonContent> = {
  'bobby-rocket-money-alternative': kansoVsBobbyRocketMoney,
  'pulselog-vs-cloud-health-apps': pulselogVsCloudHealthApps,
  'closetcraft-vs-subscription-closet-apps': closetcraftVsSubscriptionClosetApps,
}

/** Free tool pages by slug (/tools/:slug). */
export const TOOL_CONTENT: Record<string, ToolContent> = {
  'subscription-cost-calculator': subscriptionCostCalculator,
  'blood-pressure-chart': bloodPressureChart,
  'cost-per-wear-calculator': costPerWearCalculator,
  'free-trial-end-date': freeTrialEndDate,
}

export { BLOG_ARTICLES } from './blog'
export { PRIVACY_DOCS, SUPPORT_DOCS } from './legal'
