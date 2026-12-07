import { defineConfig } from "astro/config";

export default defineConfig({
  site: "https://veille-gouv.example",
  trailingSlash: "never",
  build: { format: "file" },
});
