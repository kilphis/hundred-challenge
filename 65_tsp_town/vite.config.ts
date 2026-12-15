import { defineConfig, type Plugin } from "vite";

// ソースの入口は src/index.html。ビルドするとフォルダ直下の index.html と assets/ ができ、
// それがそのまま動く本体になる(GitHub Pages・ファイルを直接開く・serve.py のどれでも動く)。
// ・base: './' … 相対パスだけ。フォルダを改名しても壊れない
// ・ファイル名固定 … 古いハッシュ付きファイルが溜まらない
// ・iife + defer … file:// で開いても module の制限(CORS)に当たらない
const classicScript = (): Plugin => ({
  name: "classic-script",
  enforce: "post",
  transformIndexHtml(html) {
    return html.replace(/<script type="module" crossorigin/g, "<script defer").replace(/ crossorigin/g, "");
  },
});

export default defineConfig({
  root: "src",
  base: "./",
  plugins: [classicScript()],
  server: { port: 5165 },
  build: {
    outDir: "..",
    emptyOutDir: false,
    cssCodeSplit: false,
    rollupOptions: {
      output: {
        format: "iife",
        entryFileNames: "assets/app.js",
        assetFileNames: "assets/app[extname]",
      },
    },
  },
});
