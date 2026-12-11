export type MigrationStep = { title: string; body: string; notes?: { label: string; body: string }[] }

/** Numbered how-to steps. Pair with HowTo JSON-LD in the page template. */
export default function MigrationSteps({ steps }: { steps: MigrationStep[] }) {
  return (
    <ol className="relative">
      {steps.map((s, i) => (
        <li key={s.title} className="relative grid grid-cols-[36px_1fr] gap-4 pb-9 last:pb-0 @3xl:gap-5">
          {i < steps.length - 1 && <span aria-hidden className="absolute top-10 bottom-1 left-[17.5px] w-px bg-line-strong/70" />}
          <span className="relative grid size-9 place-items-center rounded-full bg-ink text-[14px] font-semibold text-white tabular-nums">{i + 1}</span>
          <div className="pt-1">
            <h3 id={`migration-step-${i + 1}`} className="text-[18px] font-semibold tracking-[-0.01em] text-ink">{s.title}</h3>
            <p className="mt-2 text-[16px] leading-relaxed text-ink-soft">{s.body}</p>
            {s.notes && (
              <dl className="mt-4 space-y-2.5 rounded-2xl bg-white p-4 ring-1 ring-line @3xl:p-5">
                {s.notes.map((n) => (
                  <div key={n.label} className="text-[14px] leading-relaxed">
                    <dt className="inline font-semibold text-ink">{n.label}: </dt>
                    <dd className="inline text-ink-soft">{n.body}</dd>
                  </div>
                ))}
              </dl>
            )}
          </div>
        </li>
      ))}
    </ol>
  )
}
