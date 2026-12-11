import type { LandingContent } from '../templates/AppLandingPage'
import type { ComparisonContent } from '../templates/ComparisonPage'
import type { ToolContent } from '../templates/ToolPage'
import { subscriptionCostCalculator } from './tools/subscription-cost-calculator'
import { bloodPressureChart } from './tools/blood-pressure-chart'
import { whiteNoiseMixer } from './tools/white-noise-mixer'
import { freeTrialEndDate } from './tools/free-trial-end-date'
import { pulselogContent } from './pulselog'
import { stillhumContent } from './stillhum'
import { subwardContent } from './subward'
import { subwardVsBobbyRocketMoney } from './compare/subward-vs-bobby-rocket-money'
import { pulselogVsCloudHealthApps } from './compare/pulselog-vs-cloud-health-apps'
import { stillhumVsSubscriptionWhiteNoiseApps } from './compare/stillhum-vs-subscription-white-noise-apps'

/** Landing page content by app slug (/apps/:slug). */
export const LANDING_CONTENT: Record<string, LandingContent> = {
  pulselog: pulselogContent,
  subward: subwardContent,
  stillhum: stillhumContent,
}

/** Comparison page content by URL slug (/compare/:slug). */
export const COMPARE_CONTENT: Record<string, ComparisonContent> = {
  'bobby-rocket-money-alternative': subwardVsBobbyRocketMoney,
  'pulselog-vs-cloud-health-apps': pulselogVsCloudHealthApps,
  'stillhum-vs-subscription-white-noise-apps': stillhumVsSubscriptionWhiteNoiseApps,
}

/** Free tool pages by slug (/tools/:slug). */
export const TOOL_CONTENT: Record<string, ToolContent> = {
  'blood-pressure-chart': bloodPressureChart,
  'subscription-cost-calculator': subscriptionCostCalculator,
  'free-trial-end-date': freeTrialEndDate,
  'white-noise-mixer': whiteNoiseMixer,
}

export { PRIVACY_DOCS, SUPPORT_DOCS } from './legal'
