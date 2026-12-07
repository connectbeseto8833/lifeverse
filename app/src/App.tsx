import { useEffect, useState } from 'react'
import type { Session } from '@supabase/supabase-js'
import { BrowserRouter, Navigate, Route, Routes } from 'react-router-dom'
import { useTranslation } from 'react-i18next'
import { supabase } from './lib/supabase'
import AuthCallback from './routes/AuthCallback'
import DiaryHome from './routes/DiaryHome'
import Login from './routes/Login'
import './i18n'

export default function App() {
  const { t } = useTranslation()
  const [session, setSession] = useState<Session | null | undefined>(
    supabase ? undefined : null,
  )

  useEffect(() => {
    const listener = supabase?.auth.onAuthStateChange((_event, nextSession) => {
      setSession(nextSession)
    })
    return () => listener?.data.subscription.unsubscribe()
  }, [])

  if (session === undefined) {
    return <main><p role="status">{t('auth.checkingSession')}</p></main>
  }

  return (
    <BrowserRouter>
      <Routes>
        <Route path="/login" element={session && !window.location.search ? <Navigate to="/" replace /> : <Login />} />
        <Route path="/auth/callback" element={<AuthCallback signedIn={Boolean(session)} />} />
        <Route path="/" element={session ? <DiaryHome key={session.user.id} /> : <Navigate to="/login" replace />} />
        <Route path="*" element={<Navigate to="/" replace />} />
      </Routes>
    </BrowserRouter>
  )
}
