import { spawnSync } from "node:child_process";
import { readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { databaseId } from "../cloudflare.config.ts";

const args = process.argv.slice(2);
const commandLength = args.findIndex((arg) => arg.startsWith("-"));
const command = commandLength === -1 ? args : args.slice(0, commandLength);
const options = (commandLength === -1 ? [] : args.slice(commandLength)).map((arg, i, all) =>
  all[i - 1] === "--sql" && arg.startsWith("@") ? readFileSync(arg.slice(1), "utf8") : arg,
);
if (command.length === 0) {
  console.error("Usage: node db/d1.ts <cf d1 command> [options], e.g. `migrations apply --local` or `raw --local --sql @db/seed.sql`");
  process.exit(1);
}

const defaults = [
  ...(command[0] === "migrations" ? ["--dir", "db/migrations"] : []),
  ...(options.includes("--local") && !options.includes("--persist-to") ? ["--persist-to", ".cloudflare/state"] : []),
];

const cf = fileURLToPath(new URL("bin/cf", import.meta.resolve("cf/package.json")));
const result = spawnSync(process.execPath, [cf, "d1", ...command, databaseId, ...options, ...defaults], { stdio: "inherit" });
process.exit(result.status ?? 1);
