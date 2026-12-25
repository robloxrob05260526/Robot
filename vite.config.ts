import { defineConfig } from 'vite';

// base './'：可放在任何子路徑或靜態空間直接開啟
export default defineConfig({
  base: './',
  build: { target: 'es2022', assetsInlineLimit: 0, chunkSizeWarningLimit: 1500, modulePreload: { polyfill: false } },
});
