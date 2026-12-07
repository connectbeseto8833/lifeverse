import { fileURLToPath } from 'node:url'
import react from '@vitejs/plugin-react'
import { defineConfig, loadEnv } from 'vite'
import { VitePWA } from 'vite-plugin-pwa'
import { isPublicKey } from './src/lib/publicSupabaseKey.ts'

const envDir = fileURLToPath(new URL('../', import.meta.url))

export default defineConfig(({ mode }) => {
  const key = loadEnv(mode, envDir).VITE_SUPABASE_ANON_KEY?.trim()
  if (key && !isPublicKey(key)) {
    throw new Error('VITE_SUPABASE_ANON_KEY must be a public Supabase key.')
  }

  return {
    envDir,
    plugins: [
      react(),
      VitePWA({
        registerType: 'autoUpdate',
        manifest: false,
        workbox: {
          globPatterns: ['**/*.{html,js,css,webmanifest,png}'],
          navigateFallbackDenylist: [/^\/(api|auth|rest|storage|functions)\//],
        },
      }),
    ],
  }
})
