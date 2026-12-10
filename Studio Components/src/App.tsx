import Home from './pages/Home'
import ComponentLibrary from './pages/ComponentLibrary'
import AppLandingPage from './templates/AppLandingPage'
import ComparisonPage from './templates/ComparisonPage'
import ToolPage from './templates/ToolPage'
import { COMPARE_CONTENT, LANDING_CONTENT, TOOL_CONTENT } from './content'

export default function App() {
  const path = window.location.pathname.replace(/\/+$/, '')
  if (path === '/components') return <ComponentLibrary />
  const appMatch = path.match(/^\/apps\/([\w-]+)$/)
  const content = appMatch && LANDING_CONTENT[appMatch[1]]
  if (content) return <AppLandingPage content={content} />
  const compareMatch = path.match(/^\/compare\/([\w-]+)$/)
  const comparison = compareMatch && COMPARE_CONTENT[compareMatch[1]]
  if (comparison) return <ComparisonPage content={comparison} />
  const toolMatch = path.match(/^\/tools\/([\w-]+)$/)
  const tool = toolMatch && TOOL_CONTENT[toolMatch[1]]
  if (tool) return <ToolPage key={toolMatch[1]} content={tool} />
  return <Home />
}
