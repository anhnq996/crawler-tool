'use client'

import Link from 'next/link'
import { useRef, type ReactNode } from 'react'
import {
  MotionConfig,
  motion,
  useScroll,
  useSpring,
  useTransform,
} from 'motion/react'
import { PhoneScreen } from './FeatureRow'

export const EASE_CALM: [number, number, number, number] = [0.22, 1, 0.36, 1]

export const SPRING_GENTLE = {
  type: 'spring' as const,
  stiffness: 280,
  damping: 30,
  mass: 0.9,
}

export const SPRING_SNAPPY = {
  type: 'spring' as const,
  stiffness: 420,
  damping: 32,
  mass: 0.75,
}

/** Thin spring-smoothed reading progress bar at the very top of the viewport. */
function ScrollProgressBar() {
  const { scrollYProgress } = useScroll()
  const scaleX = useSpring(scrollYProgress, {
    stiffness: 220,
    damping: 30,
    restDelta: 0.001,
  })

  return (
    <motion.div
      aria-hidden
      className="pointer-events-none fixed inset-x-0 top-0 z-50 h-[2.5px] origin-left bg-gradient-to-r from-[#1D4ED8] via-[#3B82F6] to-[#15803D]"
      style={{ scaleX }}
    />
  )
}

/** Global motion configuration respecting OS reduced-motion preferences. */
export function MotionProvider({ children }: { children: ReactNode }) {
  return (
    <MotionConfig reducedMotion="user">
      <ScrollProgressBar />
      {children}
    </MotionConfig>
  )
}

/** Smooth scroll-triggered reveal with calm deceleration. */
export function Reveal({
  children,
  className,
  delay = 0,
  y = 20,
  x = 0,
  scale = 1,
  duration = 0.62,
  immediate = false,
}: {
  children: ReactNode
  className?: string
  delay?: number
  y?: number
  x?: number
  scale?: number
  duration?: number
  /** Animate on mount immediately (for above-the-fold hero content). */
  immediate?: boolean
}) {
  const initial = { opacity: 0, y, x, scale }
  const target = { opacity: 1, y: 0, x: 0, scale: 1 }

  if (immediate) {
    return (
      <motion.div
        initial={initial}
        animate={target}
        transition={{ duration, delay, ease: EASE_CALM }}
        className={className}
      >
        {children}
      </motion.div>
    )
  }

  return (
    <motion.div
      initial={initial}
      whileInView={target}
      viewport={{ once: true, amount: 0.12 }}
      transition={{ duration, delay, ease: EASE_CALM }}
      className={className}
    >
      {children}
    </motion.div>
  )
}

/** Choreographed stagger container for card grids and lists. */
export function StaggerGroup({
  children,
  className,
  stagger = 0.08,
  delayChildren = 0.04,
}: {
  children: ReactNode
  className?: string
  stagger?: number
  delayChildren?: number
}) {
  return (
    <motion.ul
      initial="hidden"
      whileInView="visible"
      viewport={{ once: true, amount: 0.08 }}
      variants={{
        hidden: {},
        visible: {
          transition: {
            staggerChildren: stagger,
            delayChildren,
          },
        },
      }}
      className={className}
    >
      {children}
    </motion.ul>
  )
}

/** Child item inside a StaggerGroup. */
export function StaggerItem({
  children,
  className,
  y = 22,
}: {
  children: ReactNode
  className?: string
  y?: number
}) {
  return (
    <motion.li
      variants={{
        hidden: { opacity: 0, y, scale: 0.985 },
        visible: {
          opacity: 1,
          y: 0,
          scale: 1,
          transition: { duration: 0.58, ease: EASE_CALM },
        },
      }}
      className={className}
    >
      {children}
    </motion.li>
  )
}

/** Smooth scroll-linked parallax wrapper for device mockups and stages. */
export function ParallaxStage({
  children,
  className,
  distance = 26,
}: {
  children: ReactNode
  className?: string
  distance?: number
}) {
  const ref = useRef<HTMLDivElement>(null)
  const { scrollYProgress } = useScroll({
    target: ref,
    offset: ['start end', 'end start'],
  })
  const rawY = useTransform(scrollYProgress, [0, 1], [distance, -distance])
  const y = useSpring(rawY, { stiffness: 160, damping: 28, mass: 0.6 })

  return (
    <div ref={ref} className={className}>
      <motion.div style={{ y }} className="will-change-transform">
        {children}
      </motion.div>
    </div>
  )
}

type HeroPhoneApp = {
  name: string
  href: string
  accent: string
  accentSoft: string
}

/** Interactive 3-phone hero stage with spring entrance, scroll parallax fan-out, and hover lift. */
export function HomeHeroPhones({
  stillhum,
  subward,
  pulse,
}: {
  stillhum: HeroPhoneApp
  subward: HeroPhoneApp
  pulse: HeroPhoneApp
}) {
  const stageRef = useRef<HTMLDivElement>(null)
  const { scrollYProgress } = useScroll({
    target: stageRef,
    offset: ['start end', 'end start'],
  })

  const smoothProgress = useSpring(scrollYProgress, {
    stiffness: 150,
    damping: 26,
    mass: 0.6,
  })

  const centerY = useTransform(smoothProgress, [0, 1], [16, -24])
  const sideY = useTransform(smoothProgress, [0, 1], [28, -10])
  const leftX = useTransform(smoothProgress, [0, 1], [6, -12])
  const rightX = useTransform(smoothProgress, [0, 1], [-6, 12])

  return (
    <motion.div
      ref={stageRef}
      initial={{ opacity: 0, y: 28, scale: 0.985 }}
      animate={{ opacity: 1, y: 0, scale: 1 }}
      transition={{ duration: 0.78, delay: 0.24, ease: EASE_CALM }}
      className="relative h-[300px] overflow-hidden rounded-[28px] bg-gradient-to-b from-white to-[#ECF0F6] ring-1 ring-line @3xl:h-[500px] @3xl:rounded-[36px]"
    >
      {/* Subtle ambient breathing glows */}
      <div
        aria-hidden
        className="hb-glow-orb absolute top-[30%] left-[18%] size-[45%] rounded-full blur-3xl"
        style={{ background: stillhum.accent, opacity: 0.1 }}
      />
      <div
        aria-hidden
        className="hb-glow-orb-delayed absolute top-[20%] left-[30%] size-[40%] rounded-full blur-3xl"
        style={{ background: subward.accent, opacity: 0.11 }}
      />
      <div
        aria-hidden
        className="hb-glow-orb absolute top-[35%] right-[16%] size-[40%] rounded-full blur-3xl"
        style={{ background: '#15803D', opacity: 0.08 }}
      />

      <div className="absolute inset-x-0 bottom-0 flex translate-y-[24%] items-end justify-center">
        {/* Left phone: StillHum */}
        <motion.div
          initial={{ opacity: 0, y: 56, rotate: -14 }}
          animate={{ opacity: 1, y: 0, rotate: -8 }}
          transition={{ duration: 0.85, delay: 0.36, ease: EASE_CALM }}
          whileHover={{ y: -14, rotate: -5, scale: 1.03, transition: SPRING_GENTLE }}
          style={{ y: sideY, x: leftX }}
          className="-mr-5 translate-y-[8%] will-change-transform @3xl:-mr-10"
        >
          <Link href={stillhum.href} aria-label={stillhum.name} className="group block">
            <PhoneScreen
              accent={stillhum.accent}
              accentSoft={stillhum.accentSoft}
              kind="grid"
              className="w-[112px] @3xl:w-[224px]"
            />
          </Link>
        </motion.div>

        {/* Center phone: SubWard */}
        <motion.div
          initial={{ opacity: 0, y: 44, scale: 0.94 }}
          animate={{ opacity: 1, y: 0, scale: 1 }}
          transition={{ duration: 0.8, delay: 0.28, ease: EASE_CALM }}
          whileHover={{ y: -16, scale: 1.035, transition: SPRING_GENTLE }}
          style={{ y: centerY }}
          className="relative z-10 will-change-transform"
        >
          <Link href={subward.href} aria-label={subward.name} className="group block">
            <PhoneScreen
              accent={subward.accent}
              accentSoft={subward.accentSoft}
              kind="list"
              className="w-[136px] @3xl:w-[264px]"
            />
          </Link>
        </motion.div>

        {/* Right phone: PulseLog */}
        <motion.div
          initial={{ opacity: 0, y: 56, rotate: 14 }}
          animate={{ opacity: 1, y: 0, rotate: 8 }}
          transition={{ duration: 0.85, delay: 0.42, ease: EASE_CALM }}
          whileHover={{ y: -14, rotate: 5, scale: 1.03, transition: SPRING_GENTLE }}
          style={{ y: sideY, x: rightX }}
          className="-ml-5 translate-y-[8%] will-change-transform @3xl:-ml-10"
        >
          <Link href={pulse.href} aria-label={pulse.name} className="group block">
            <PhoneScreen
              accent={pulse.accent}
              accentSoft={pulse.accentSoft}
              kind="chart"
              className="w-[112px] @3xl:w-[224px]"
            />
          </Link>
        </motion.div>
      </div>
    </motion.div>
  )
}
