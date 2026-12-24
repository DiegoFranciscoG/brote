import solid from "vite-plugin-solid";
import { defineConfig } from "vitest/config";
import { offline, policy } from "./scripts/offline.ts";

export default defineConfig({
  // Rutas relativas: sirve igual en GitHub Pages, dentro de /brote/, que en el contenedor.
  base: "./",
  plugins: [solid(), offline(), policy()],
  build: { target: "es2022", assetsInlineLimit: 0 },
  test: {
    environment: "node",
    include: ["test/**/*.test.ts"],
    coverage: { include: ["src/**/*.ts"], reporter: ["text"] },
  },
});
