// @ts-check
import { defineConfig } from 'astro/config';

// GitHub Pages(main ブランチのルート配信)。出力は 50_portfolio/web/ に置いて commit する。
export default defineConfig({
  site: 'https://kilphis.github.io',
  base: '/hundred-challenge/50_portfolio/web/',
  outDir: '../web',
});
