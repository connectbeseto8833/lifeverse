import { useState } from 'react'
import { useTranslation } from 'react-i18next'
import { useSearchParams } from 'react-router-dom'
import { supabase } from '../lib/supabase'

const providers = ['google', 'kakao'] as const
type Provider = typeof providers[number]

export default function Login() {
  const { t } = useTranslation()
  const [params] = useSearchParams()
  const [pending, setPending] = useState<Provider | null>(null)
  const [failed, setFailed] = useState(false)

  async function signIn(provider: Provider) {
    if (!supabase) return
    setPending(provider)
    setFailed(false)
    try {
      const { error } = await supabase.auth.signInWithOAuth({
        provider,
        options: {
          redirectTo: new URL('/auth/callback', window.location.origin).href,
          ...(provider === 'kakao' ? { scopes: 'profile_nickname profile_image' } : {}),
        },
      })
      if (!error) return
    } catch {
      // Keep provider diagnostics out of the user-facing message.
    }
    setFailed(true)
    setPending(null)
  }

  return (
    <main>
      <h1>{t('auth.title')}</h1>
      {!supabase && <p>{t('auth.unconfigured')}</p>}
      {params.get('status') === 'cancelled' && <p role="status">{t('auth.cancelled')}</p>}
      {(failed || params.get('status') === 'error') && <p role="alert">{t('auth.signInFailed')}</p>}
      {supabase && (
        <div className="auth-actions">
          {providers.map(provider => (
            <button key={provider} type="button" disabled={pending !== null} onClick={() => void signIn(provider)}>
              {pending === provider ? t('auth.connecting') : t('auth.' + provider)}
            </button>
          ))}
        </div>
      )}
    </main>
  )
}
