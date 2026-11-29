import { bindings, defineConfig, triggers } from "cf/config";

export const databaseId = "a571afe0-a00d-4237-b107-a285f19264ac";

const devAuthBypassModes = ["development", "e2e"];

export default defineConfig(({ mode }) => ({
  worker: {
    name: "strawboar",
    compatibilityDate: "2026-09-01",
    entrypoint: "./src/server/worker.js",
    assets: {
      notFoundHandling: "single-page-application",
      runWorkerFirst: ["/api/*"],
    },
    env: {
      DB: bindings.d1({ id: databaseId, name: "strawboar" }),
      ACCESS_TEAM_DOMAIN: bindings.secret(),
      ACCESS_AUD: bindings.secret(),
      ALLOWED_EMAILS: bindings.secret(),
      DEV_AUTH_BYPASS_EMAIL: mode !== undefined && devAuthBypassModes.includes(mode) && bindings.secret(),
    },
    triggers: [triggers.scheduled({ schedule: "0 19 * * *" })],
    workersDev: true,
    previewUrls: false,
    observability: { enabled: true },
  },
}));
