import { useEffect, useRef } from 'react'
import { Navigate, useSearchParams } from 'react-router-dom'
import { supabase } from '../lib/supabase'

export default function AuthCallback({ signedIn }: { signedIn: boolean }) {
  const [params] = useSearchParams()
  const sent = useRef(false)
  const error = params.get('error_code') ?? params.get('error')
  const successful = signedIn && !error

  useEffect(() => {
    if (successful && !sent.current && supabase) {
      sent.current = true
      void supabase.rpc('touch_seen').then(() => undefined, () => undefined)
    }
  }, [successful])

  if (successful) return <Navigate to="/" replace />

  const status = error === 'access_denied' || error === 'user_cancelled' ? 'cancelled' : 'error'
  return <Navigate to={'/login?status=' + status} replace />
}
