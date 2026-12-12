import { ImageResponse } from 'next/og'

export const alt = 'HelpfulBench — Calm, private iOS apps you pay for once'
export const size = { width: 1200, height: 630 }
export const contentType = 'image/png'

export default function OpenGraphImage() {
  return new ImageResponse(
    (
      <div
        style={{
          width: '100%',
          height: '100%',
          display: 'flex',
          flexDirection: 'column',
          justifyContent: 'space-between',
          backgroundColor: '#F6F8FB',
          padding: '64px 72px',
          fontFamily: 'system-ui, -apple-system, BlinkMacSystemFont, sans-serif',
          color: '#0F172A',
        }}
      >
        <div style={{ display: 'flex', alignItems: 'center', gap: '16px' }}>
          <svg width="52" height="52" viewBox="0 0 512 512" fill="none">
            <rect x="8" y="8" width="496" height="496" rx="112" fill="#111C44" />
            <rect x="14" y="14" width="484" height="484" rx="106" stroke="#FFFFFF" strokeOpacity="0.16" strokeWidth="6" />
            <circle cx="256" cy="256" r="190" stroke="#93C5FD" strokeOpacity="0.18" strokeWidth="5" />
            <circle cx="390" cy="122" r="24" fill="#10B981" stroke="#FFFFFF" strokeWidth="6" />
            <rect x="96" y="152" width="320" height="58" rx="24" fill="#FFFFFF" />
            <rect x="136" y="226" width="58" height="144" rx="22" fill="#E2E8F0" />
            <rect x="318" y="226" width="58" height="144" rx="22" fill="#E2E8F0" />
            <rect x="208" y="276" width="96" height="36" rx="18" fill="#3B82F6" />
          </svg>
          <span style={{ fontSize: '30px', fontWeight: 700, letterSpacing: '-0.025em' }}>
            HelpfulBench
          </span>
          <span
            style={{
              marginLeft: '12px',
              padding: '6px 14px',
              borderRadius: '999px',
              backgroundColor: '#E8EEFC',
              color: '#1D4ED8',
              fontSize: '18px',
              fontWeight: 600,
            }}
          >
            helpfulbench.com
          </span>
        </div>

        <div style={{ display: 'flex', flexDirection: 'column', gap: '20px', maxWidth: '960px' }}>
          <div style={{ fontSize: '64px', fontWeight: 700, lineHeight: 1.06, letterSpacing: '-0.035em' }}>
            Calm, private iOS apps you pay for once.
          </div>
          <div style={{ fontSize: '28px', color: '#334155', lineHeight: 1.4 }}>
            PulseLog &middot; SubWard &middot; StillHum
          </div>
        </div>

        <div style={{ display: 'flex', gap: '16px' }}>
          {['Zero ads', 'No accounts', '100% on-device data', 'Free tiers + Lifetime Pro'].map((pill) => (
            <div
              key={pill}
              style={{
                padding: '10px 20px',
                borderRadius: '999px',
                backgroundColor: '#FFFFFF',
                border: '1px solid #CBD5E1',
                fontSize: '20px',
                fontWeight: 500,
                color: '#334155',
              }}
            >
              {pill}
            </div>
          ))}
        </div>
      </div>
    ),
    { ...size },
  )
}
