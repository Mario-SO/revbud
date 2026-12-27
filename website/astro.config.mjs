import { defineConfig } from 'astro/config';

export default defineConfig({
  site: 'https://revbud.app',
  output: 'static',
  trailingSlash: 'always',
  devToolbar: { enabled: false },
  // The CSS goes in the page: a separate file holds the first paint back by a round trip.
  build: { inlineStylesheets: 'always' },
  vite: {
    // The palettes, the keys and the sample are read from the app's own source, one folder up.
    server: { fs: { allow: ['..'] } },
    build: { assetsInlineLimit: (file) => (file.endsWith('.woff2') ? false : undefined) },
  },
});
