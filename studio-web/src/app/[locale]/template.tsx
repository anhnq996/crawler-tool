'use client'

import type { ReactNode } from 'react'
import { motion } from 'motion/react'
import { EASE_CALM } from '@/components/MotionPrimitives'

/** Calm, ultra-smooth page entrance on every Next.js route navigation. */
export default function Template({ children }: { children: ReactNode }) {
  return (
    <motion.div
      initial={{ opacity: 0, y: 10 }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.36, ease: EASE_CALM }}
    >
      {children}
    </motion.div>
  )
}
