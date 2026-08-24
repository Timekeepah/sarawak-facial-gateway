import { defineConfig } from "vite";
import react from "@vitejs/plugin-react";
import { resolve } from "node:path";

export default defineConfig({
  plugins: [react()],
  build: {
    rollupOptions: {
      input: {
        index: resolve(import.meta.dirname, "index.html"),
        amount: resolve(import.meta.dirname, "amount.html"),
        scan: resolve(import.meta.dirname, "scan.html"),
        confirm: resolve(import.meta.dirname, "confirm.html"),
        receipt: resolve(import.meta.dirname, "receipt.html")
      }
    }
  },
  server: {
    host: "127.0.0.1",
    port: 5173,
    proxy: { "/api": "http://127.0.0.1:8100", "/health": "http://127.0.0.1:8100" }
  },
  test: { environment: "jsdom" }
});
