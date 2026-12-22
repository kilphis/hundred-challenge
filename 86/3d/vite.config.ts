import { defineConfig } from 'vite';
// base './' = フォルダの名前が変わっても(86 → 86_xxx)そのまま動く。
// emptyOutDir は切る: 開発モードの記録 dist/feedback/ をビルドで消さないため。
export default defineConfig({
  base: './',
  resolve: { dedupe: ['three'] },
  optimizeDeps: { exclude: ['3d-tiles-renderer'], include: ['three'] },
  build: { emptyOutDir: false, chunkSizeWarningLimit: 1500 },
});
