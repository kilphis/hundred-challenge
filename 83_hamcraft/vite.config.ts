import { defineConfig } from 'vite'
import { svelte } from '@sveltejs/vite-plugin-svelte'

// ビルド先は web/(追跡する。GitHub Pages と serve.py がそのまま配信できるように、相対パス・固定名)
export default defineConfig({
  base: './',
  plugins: [svelte()],
  build: {
    outDir: 'web',
    emptyOutDir: false,
    rollupOptions: {
      output: {
        entryFileNames: 'assets/app.js',
        chunkFileNames: 'assets/[name].js',
        assetFileNames: 'assets/[name][extname]',
      },
    },
  },
  test: { include: ['src/**/*.test.ts'] },
})
