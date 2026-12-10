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
          <div
            style={{
              width: '44px',
              height: '44px',
              borderRadius: '12px',
              backgroundColor: '#0F172A',
              display: 'flex',
              alignItems: 'center',
              justifyContent: 'center',
              color: '#FFFFFF',
              fontSize: '22px',
              fontWeight: 700,
            }}
          >
            H
          </div>
          <span style={{ fontSize: '28px', fontWeight: 700, letterSpacing: '-0.02em' }}>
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
            PulseLog &middot; ClosetCraft &middot; Kanso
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
