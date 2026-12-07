export function isPublicKey(key: string) {
  if (key.startsWith('sb_publishable_')) return true

  // Legacy public keys are JWTs with the anon role.
  const payload = key.split('.')[1]
  if (!payload) return false

  try {
    const decoded = atob(payload.replaceAll('-', '+').replaceAll('_', '/'))
    return JSON.parse(decoded)?.role === 'anon'
  } catch {
    return false
  }
}
