import { execFileSync } from "node:child_process";
import path from "node:path";
import { defineConfig, type Plugin } from "vite";
import { cloudflare } from "@cloudflare/vite-plugin";

const workerEnvironment = "strawboar";

export default defineConfig({
  publicDir: "src/app/public",
  plugins: [
    moonbit(),
    cloudflare({
      viteEnvironment: { name: workerEnvironment },
      persistState: { path: process.env.STRAWBOAR_STATE_DIR ?? ".cloudflare/state" },
    }),
  ],
});

const buildDir = "_build/js/release/build";
const appModule = `${buildDir}/app/app.js`;
const serverModule = `/${buildDir}/server/server.js`;

function moonbit(): Plugin {
  const build = () => execFileSync("moon", ["build", "--target", "js", "--release"], { stdio: "inherit" });
  let root = process.cwd();
  return {
    name: "moonbit",
    config(_, { isPreview }) {
      if (!isPreview) {
        build();
      }
      return { server: { watch: { ignored: ["**/_build/**", "**/.mooncakes/**"] } } };
    },
    configResolved(config) {
      root = config.root;
    },
    resolveId(id) {
      if (id === "/main.js") {
        return path.resolve(root, appModule);
      }
    },
    transform(code, id) {
      if (!id.endsWith(serverModule)) {
        return;
      }
      const exports = /\nexport \{([^}]*)\}\s*$/.exec(code);
      if (exports === null) {
        this.error("no export list at the end of the MoonBit output");
      }
      const entries = exports[1].split(",").map((entry) => {
        const [local, exported = local] = entry.trim().split(/\s+as\s+/);
        return `${exported}: ${local}`;
      });
      const body = code.slice(0, exports.index);
      return { code: `export default function load() {\n${body}\nreturn { ${entries.join(", ")} };\n}\n`, map: null };
    },
    configureServer(server) {
      server.watcher.on("change", (file) => {
        if (!/\.(mbt|mbti)$|moon\.(pkg|mod)(\.json)?$/.test(file)) {
          return;
        }
        try {
          build();
        } catch {
          return;
        }
        for (const environment of [server.environments.client, server.environments[workerEnvironment]]) {
          environment.moduleGraph.invalidateAll();
          environment.hot.send({ type: "full-reload" });
        }
      });
    },
  };
}
