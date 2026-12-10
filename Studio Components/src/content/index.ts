import type { LandingContent } from '../templates/AppLandingPage'
import type { ComparisonContent } from '../templates/ComparisonPage'
import type { ToolContent } from '../templates/ToolPage'
import { subscriptionCostCalculator } from './tools/subscription-cost-calculator'
import { bloodPressureChart } from './tools/blood-pressure-chart'
import { costPerWearCalculator } from './tools/cost-per-wear-calculator'
import { pulselogContent } from './pulselog'
import { kansoVsBobbyRocketMoney } from './compare/kanso-vs-bobby-rocket-money'

/** Landing page content by app slug (/apps/:slug). Add closetcraft / kanso entries here. */
export const LANDING_CONTENT: Record<string, LandingContent> = {
  pulselog: pulselogContent,
}

/** Comparison page content by URL slug (/compare/:slug). */
export const COMPARE_CONTENT: Record<string, ComparisonContent> = {
  'bobby-rocket-money-alternative': kansoVsBobbyRocketMoney,
}

/** Free tool pages by slug (/tools/:slug). */
export const TOOL_CONTENT: Record<string, ToolContent> = {
  'subscription-cost-calculator': subscriptionCostCalculator,
  'blood-pressure-chart': bloodPressureChart,
  'cost-per-wear-calculator': costPerWearCalculator,
}
