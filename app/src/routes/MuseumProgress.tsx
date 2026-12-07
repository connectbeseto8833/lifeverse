import { useEffect, useState } from 'react'
import { useTranslation } from 'react-i18next'
import { supabase } from '../lib/supabase'

type Eligibility = {
  distinct_years: number
  valid_pages: number
  eligible: boolean
}

type Result = { status: 'loading' } | { status: 'error' } | {
  status: 'ready'
  eligibility: Eligibility
}

const requiredYears = 10
const requiredPages = 100

export default function MuseumProgress() {
  const { t, i18n } = useTranslation()
  const [result, setResult] = useState<Result>({ status: 'loading' })
  const [attempt, setAttempt] = useState(0)
  const number = new Intl.NumberFormat(i18n.resolvedLanguage)

  useEffect(() => {
    const client = supabase
    if (!client) return
    const controller = new AbortController()

    const load = async () => {
      const response = await client
        .rpc('my_eligibility')
        .abortSignal(controller.signal)
        .single<Eligibility>()

      if (controller.signal.aborted) return
      if (response.error || !response.data) {
        setResult({ status: 'error' })
        return
      }
      setResult({ status: 'ready', eligibility: response.data })
    }

    void load().catch(() => {
      if (!controller.signal.aborted) setResult({ status: 'error' })
    })
    return () => controller.abort()
  }, [attempt])

  function retry() {
    setResult({ status: 'loading' })
    setAttempt((previous) => previous + 1)
  }

  return (
    <section className="museum-progress" aria-labelledby="museum-progress-title">
      <h2 id="museum-progress-title">{t('museum.progressTitle')}</h2>
      {result.status === 'loading' && <p role="status">{t('museum.loading')}</p>}
      {result.status === 'error' && (
        <>
          <p role="alert">{t('museum.loadFailed')}</p>
          <button className="auth-button" type="button" onClick={retry}>{t('museum.retry')}</button>
        </>
      )}
      {result.status === 'ready' && (
        <>
          <p role="status">{t(result.eligibility.eligible ? 'museum.eligible' : 'museum.ineligible')}</p>
          <div className="museum-progress-meters">
            <label>
              <span>{t('museum.lifeYears')}</span>
              <strong>{number.format(result.eligibility.distinct_years)} / {number.format(requiredYears)}</strong>
              <progress max={requiredYears} value={Math.min(requiredYears, result.eligibility.distinct_years)} />
            </label>
            <label>
              <span>{t('museum.validPages')}</span>
              <strong>{number.format(result.eligibility.valid_pages)} / {number.format(requiredPages)}</strong>
              <progress max={requiredPages} value={Math.min(requiredPages, result.eligibility.valid_pages)} />
            </label>
          </div>
          <p>{t('museum.criteria')}</p>
        </>
      )}
    </section>
  )
}
