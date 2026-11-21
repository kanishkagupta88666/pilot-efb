import { defineConfig } from "vitest/config";
import react from "@vitejs/plugin-react";
import { serviceWorker } from "./sw/vitePlugin";

const apiProxy = {
  "/api": {
    target: process.env.API_PROXY_TARGET ?? "http://127.0.0.1:8000",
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
