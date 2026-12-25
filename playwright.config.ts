import { defineConfig, devices } from "@playwright/test";

const isCI = !!process.env.CI;

const projects = [
  { name: "desktop", port: 8788, use: devices["Desktop Chrome"] },
  { name: "mobile", port: 8789, use: devices["Pixel 7"] },
  { name: "tablet", port: 8790, use: devices["iPad Pro 11 landscape"] },
];

const e2eDir = ".cloudflare/e2e";
const baseURL = (port: number) => `http://localhost:${port}`;

export default defineConfig({
  testDir: "./e2e",
  fullyParallel: false,
  forbidOnly: isCI,
  retries: isCI ? 2 : 0,
  workers: projects.length,
  reporter: "html",
  use: {
    trace: "on-first-retry",
  },

  projects: projects.map(({ name, port, use }) => ({
    name,
    use: { ...use, baseURL: baseURL(port) },
  })),

  webServer: projects.map(({ name, port }, i) => ({
    command: [
      ...(i === 0 ? ["node --run e2e:prepare", ...projects.map((p) => `cp -r ${e2eDir}/template ${e2eDir}/${p.name}`)] : []),
      `npx vite preview --port ${port} --strictPort --bypass-lock`,
    ].join(" && "),
    env: { STRAWBOAR_STATE_DIR: `${e2eDir}/${name}` },
    url: `${baseURL(port)}/api/chores`,
    reuseExistingServer: false,
    timeout: 180_000,
    gracefulShutdown: { signal: "SIGTERM", timeout: 5_000 },
  })),
});
