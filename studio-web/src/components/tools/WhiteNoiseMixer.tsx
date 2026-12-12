'use client'

import { useEffect, useRef, useState } from 'react'
import { InsightCard, ResultBig, ToolPanel } from './ToolUI'

type NoiseColor = 'white' | 'pink' | 'brown' | 'green'

const NOISE_META: Record<
  NoiseColor,
  { label: string; slope: string; bestFor: string; summary: string; tip: string }
> = {
  white: {
    label: 'White Noise',
    slope: 'Flat 0 dB/oct',
    bestFor: 'Masking sudden sharp sounds (hallways, alarms, traffic)',
    summary: 'Equal energy per frequency across the audible spectrum.',
    tip: 'Keep volume moderate (under 50 dBA in nurseries) and lower warmth if it feels bright.',
  },
  pink: {
    label: 'Pink Noise',
    slope: '-3 dB/oct (Voss-McCartney)',
    bestFor: 'Deep sleep, steady rain-like masking, and tinnitus relief',
    summary: 'Softer high frequencies with balanced natural energy per octave.',
    tip: 'Most listeners prefer pink noise overnight because it avoids harsh high-end hiss.',
  },
  brown: {
    label: 'Brown Noise',
    slope: '-6 dB/oct (Brownian)',
    bestFor: 'Restless minds, ADHD focus, and low-frequency cabin/waterfall rumble',
    summary: 'Deep, warm bass roll-off with minimal treble.',
    tip: 'Ideal on headphones or bedside speakers when you want deep rumble without hiss.',
  },
  green: {
    label: 'Green Noise',
    slope: 'Mid-band focused (~500 Hz)',
    bestFor: 'Calm nature ambience, background wind, and gentle focus',
    summary: 'Band-centered natural spectrum reminiscent of ocean wind and foliage.',
    tip: 'Layer with soft rain or box fan inside StillHum for an organic outdoor soundscape.',
  },
}

const TIMER_OPTIONS = [0, 15, 30, 45, 60] as const

export default function WhiteNoiseMixer() {
  const [color, setColor] = useState<NoiseColor>('pink')
  const [volume, setVolume] = useState(45)
  const [warmth, setWarmth] = useState(65)
  const [timerMins, setTimerMins] = useState<number>(30)
  const [playing, setPlaying] = useState(false)
  const [secondsLeft, setSecondsLeft] = useState<number | null>(null)

  const ctxRef = useRef<AudioContext | null>(null)
  const gainRef = useRef<GainNode | null>(null)
  const filterRef = useRef<BiquadFilterNode | null>(null)
  const sourceRef = useRef<AudioBufferSourceNode | null>(null)

  const stopAudio = () => {
    try {
      sourceRef.current?.stop()
    } catch {
      // Ignore if already stopped
    }
    sourceRef.current?.disconnect()
    sourceRef.current = null
    if (ctxRef.current) {
      void ctxRef.current.close()
      ctxRef.current = null
    }
    gainRef.current = null
    filterRef.current = null
    setPlaying(false)
    setSecondsLeft(null)
  }

  const buildNoiseBuffer = (ctx: AudioContext, kind: NoiseColor) => {
    const length = ctx.sampleRate * 4
    const buffer = ctx.createBuffer(2, length, ctx.sampleRate)

    for (let ch = 0; ch < 2; ch++) {
      const data = buffer.getChannelData(ch)
      let b0 = 0
      let b1 = 0
      let b2 = 0
      let b3 = 0
      let b4 = 0
      let b5 = 0
      let b6 = 0
      let lastOut = 0

      for (let i = 0; i < length; i++) {
        const white = Math.random() * 2 - 1
        if (kind === 'white') {
          data[i] = white * 0.25
        } else if (kind === 'pink') {
          b0 = 0.99886 * b0 + white * 0.0555179
          b1 = 0.99332 * b1 + white * 0.0750759
          b2 = 0.969 * b2 + white * 0.153852
          b3 = 0.8665 * b3 + white * 0.3104856
          b4 = 0.55 * b4 + white * 0.5329522
          b5 = -0.7616 * b5 - white * 0.016898
          data[i] = (b0 + b1 + b2 + b3 + b4 + b5 + b6 + white * 0.5362) * 0.06
          b6 = white * 0.115926
        } else if (kind === 'brown') {
          lastOut = (lastOut + 0.02 * white) / 1.02
          data[i] = lastOut * 1.4
        } else {
          // Green noise: pink base sculpted gently via bandpass in graph
          b0 = 0.997 * b0 + white * 0.06
          b1 = 0.985 * b1 + white * 0.09
          data[i] = (b0 + b1) * 0.16
        }
      }

      // 80ms equal-power crossfade between start and end for seamless looping
      const fadeSamples = Math.min(Math.floor(ctx.sampleRate * 0.08), Math.floor(length / 4))
      for (let i = 0; i < fadeSamples; i++) {
        const t = i / fadeSamples
        const fadeIn = Math.sin(t * Math.PI * 0.5)
        const fadeOut = Math.cos(t * Math.PI * 0.5)
        data[i] = data[i] * fadeIn + data[length - fadeSamples + i] * fadeOut
      }
    }

    return buffer
  }

  const startAudio = (selectedColor: NoiseColor) => {
    stopAudio()
    const AudioCtx = window.AudioContext || (window as unknown as { webkitAudioContext: typeof AudioContext }).webkitAudioContext
    if (!AudioCtx) return
    const ctx = new AudioCtx()
    const buffer = buildNoiseBuffer(ctx, selectedColor)
    const src = ctx.createBufferSource()
    src.buffer = buffer
    src.loop = true

    const filter = ctx.createBiquadFilter()
    if (selectedColor === 'green') {
      filter.type = 'bandpass'
      filter.frequency.value = 500
      filter.Q.value = 0.7
    } else {
      filter.type = 'lowpass'
      filter.frequency.value = 800 + ((100 - warmth) / 100) * 11000
    }

    const gain = ctx.createGain()
    gain.gain.setValueAtTime(0.0001, ctx.currentTime)
    gain.gain.linearRampToValueAtTime((volume / 100) * 0.65, ctx.currentTime + 0.6)

    src.connect(filter)
    filter.connect(gain)
    gain.connect(ctx.destination)
    src.start()

    ctxRef.current = ctx
    sourceRef.current = src
    filterRef.current = filter
    gainRef.current = gain
    setPlaying(true)
    setSecondsLeft(timerMins > 0 ? timerMins * 60 : null)
  }

  useEffect(() => {
    if (gainRef.current && ctxRef.current && playing) {
      gainRef.current.gain.setTargetAtTime((volume / 100) * 0.65, ctxRef.current.currentTime, 0.08)
    }
  }, [volume, playing])

  useEffect(() => {
    if (filterRef.current && ctxRef.current && playing && color !== 'green') {
      const hz = 800 + ((100 - warmth) / 100) * 11000
      filterRef.current.frequency.setTargetAtTime(hz, ctxRef.current.currentTime, 0.08)
    }
  }, [warmth, playing, color])

  useEffect(() => {
    if (!playing || secondsLeft === null) return
    if (secondsLeft <= 0) {
      stopAudio()
      return
    }
    const id = window.setInterval(() => {
      setSecondsLeft((prev) => {
        if (prev === null) return null
        if (prev <= 1) {
          stopAudio()
          return null
        }
        return prev - 1
      })
    }, 1000)
    return () => window.clearInterval(id)
  }, [playing, secondsLeft])

  useEffect(() => {
    return () => stopAudio()
  }, [])

  const meta = NOISE_META[color]
  const fmtTimer = (secs: number | null) => {
    if (secs === null) return timerMins === 0 ? 'Continuous' : `${timerMins}:00`
    const m = Math.floor(secs / 60)
    const s = secs % 60
    return `${String(m).padStart(2, '0')}:${String(s).padStart(2, '0')}`
  }

  const inputs = (
    <div className="space-y-6">
      <div>
        <p className="mb-2.5 text-[14px] font-medium text-ink">Choose noise color</p>
        <div className="grid grid-cols-2 gap-2.5 @xl:grid-cols-4">
          {(Object.keys(NOISE_META) as NoiseColor[]).map((k) => {
            const active = k === color
            return (
              <button
                key={k}
                type="button"
                aria-pressed={active}
                onClick={() => {
                  setColor(k)
                  if (playing) startAudio(k)
                }}
                className={`cursor-pointer rounded-xl px-3.5 py-3 text-left text-[14px] font-semibold transition-all ${
                  active
                    ? 'bg-ink text-white shadow-[0_8px_20px_-10px_rgba(15,23,42,0.5)]'
                    : 'bg-canvas text-ink ring-1 ring-line hover:bg-white hover:ring-line-strong'
                }`}
              >
                <span className="block">{NOISE_META[k].label}</span>
                <span className={`mt-0.5 block text-[11px] font-normal ${active ? 'text-white/75' : 'text-ink-muted'}`}>
                  {NOISE_META[k].slope}
                </span>
              </button>
            )
          })}
        </div>
      </div>

      <div className="grid gap-5 @xl:grid-cols-2">
        <div>
          <div className="mb-2 flex items-center justify-between text-[14px]">
            <label htmlFor="wn-volume" className="font-medium text-ink">
              Volume
            </label>
            <span className="font-mono text-[13px] text-ink-muted tabular-nums">{volume}%</span>
          </div>
          <input
            id="wn-volume"
            type="range"
            min={5}
            max={100}
            value={volume}
            onChange={(e) => setVolume(Number(e.target.value))}
            className="h-2 w-full cursor-pointer accent-ink"
          />
        </div>

        <div>
          <div className="mb-2 flex items-center justify-between text-[14px]">
            <label htmlFor="wn-warmth" className="font-medium text-ink">
              Tone warmth (high-cut)
            </label>
            <span className="font-mono text-[13px] text-ink-muted tabular-nums">{warmth}%</span>
          </div>
          <input
            id="wn-warmth"
            type="range"
            min={0}
            max={100}
            value={warmth}
            onChange={(e) => setWarmth(Number(e.target.value))}
            className="h-2 w-full cursor-pointer accent-ink"
          />
        </div>
      </div>

      <div>
        <p className="mb-2.5 text-[14px] font-medium text-ink">Sleep timer</p>
        <div className="flex flex-wrap gap-2">
          {TIMER_OPTIONS.map((m) => {
            const active = timerMins === m
            return (
              <button
                key={m}
                type="button"
                aria-pressed={active}
                onClick={() => {
                  setTimerMins(m)
                  if (playing) setSecondsLeft(m > 0 ? m * 60 : null)
                }}
                className={`cursor-pointer rounded-full px-4 py-2 text-[13px] font-semibold transition-colors ${
                  active ? 'bg-ink text-white' : 'bg-canvas text-ink-soft ring-1 ring-line hover:text-ink'
                }`}
              >
                {m === 0 ? 'No timer' : `${m} min`}
              </button>
            )
          })}
        </div>
      </div>

      <div className="pt-1">
        <button
          type="button"
          onClick={() => (playing ? stopAudio() : startAudio(color))}
          className="inline-flex h-12 cursor-pointer items-center justify-center rounded-full bg-ink px-7 text-[15px] font-semibold text-white transition-colors hover:bg-[#1e293b]"
        >
          {playing ? 'Stop soundscape' : `Play ${meta.label.toLowerCase()}`}
        </button>
      </div>
    </div>
  )

  const result = (
    <div role="status" aria-live="polite" className="flex h-full flex-col justify-between gap-6">
      <ResultBig
        label={playing ? 'Now synthesizing locally' : 'Ready to synthesize'}
        value={meta.label.replace(' Noise', '')}
        unit="noise"
        sub={
          <p className="text-[14px] leading-relaxed text-ink-soft">
            <strong>{meta.slope}</strong> &middot; {meta.summary}
          </p>
        }
      />

      <dl className="grid grid-cols-2 gap-3 border-t border-line pt-5 text-[14px]">
        <div>
          <dt className="text-ink-muted">Timer</dt>
          <dd className="mt-0.5 font-semibold text-ink tabular-nums">{fmtTimer(secondsLeft)}</dd>
        </div>
        <div>
          <dt className="text-ink-muted">Processing</dt>
          <dd className="mt-0.5 font-semibold text-ink">100% Web Audio</dd>
        </div>
      </dl>
    </div>
  )

  return (
    <>
      <ToolPanel inputs={inputs} result={result} />
      <InsightCard
        headline={`Best use for ${meta.label}: ${meta.bestFor}.`}
        items={[
          meta.tip,
          'Synthesized mathematically in your browser RAM — zero audio files downloaded and zero tracking.',
        ]}
      />
    </>
  )
}
