import { createClient } from '@supabase/supabase-js'
import { isPublicKey } from './publicSupabaseKey'

const url = import.meta.env.VITE_SUPABASE_URL?.trim()
const publicKey = import.meta.env.VITE_SUPABASE_ANON_KEY?.trim()

function isProjectUrl(value: string) {
  try {
    const parsed = new URL(value)
    return parsed.protocol === 'https:' ||
      (parsed.protocol === 'http:' && ['localhost', '127.0.0.1'].includes(parsed.hostname))
  } catch {
    return false
  }
}

export const supabase = url && publicKey && isProjectUrl(url) && isPublicKey(publicKey)
  ? createClient(url, publicKey, { auth: { flowType: 'pkce' } })
  : null
