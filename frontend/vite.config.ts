import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
import { serviceWorker } from "./sw/vitePlugin";

const apiProxy = {
  "/api": {
    // The pilot app's backend. Team A's admin portal uses 8000 locally.
    target: process.env.API_PROXY_TARGET ?? "http://127.0.0.1:8001",
    changeOrigin: true,
  },
};

export default defineConfig({
  plugins: [react(), serviceWorker()],
  test: {
    environment: "jsdom",
  },
  server: { proxy: apiProxy },
  // The built app (with the service worker) served locally, for offline tests.
  preview: { proxy: apiProxy },
});
