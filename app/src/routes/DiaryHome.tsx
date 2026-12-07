import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { supabase } from '../lib/supabase'
import MuseumProgress from './MuseumProgress'

export default function DiaryHome() {
  const { t } = useTranslation()
  const [pending, setPending] = useState(false)
  const [failed, setFailed] = useState(false)

  async function signOut() {
    if (!supabase) return
    setPending(true)
    setFailed(false)
    try {
      const { error } = await supabase.auth.signOut({ scope: 'local' })
      if (error) setFailed(true)
    } catch {
      setFailed(true)
    } finally {
      setPending(false)
    }
  }

  return (
    <main>
      <h1>{t('title')}</h1>
      <MuseumProgress />
      <button className="auth-button" type="button" onClick={() => void signOut()} disabled={pending}>
        {t(pending ? 'auth.signingOut' : 'auth.signOut')}
      </button>
      {failed && <p role="alert">{t('auth.signOutFailed')}</p>}
    </main>
  )
}
