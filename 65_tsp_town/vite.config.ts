import { defineConfig } from "vite";
// base: './' にして、dist/ を _devkit/serve.py でそのまま配信できるようにする
export default defineConfig({ base: "./", server: { port: 5165 } });
