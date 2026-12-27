#!/usr/bin/env node
// Writes the connector's settings for this computer: a random secret, the port and the game repo Claude may draw in.
//   node tools/pixelorama_mcp/setup.mjs [--project <game repo or worktree>] [--port <n>] [--new-token]
// Run it again to change the folder (used at once) or the port (restart Pixelorama). The secret is never printed.
import crypto from "node:crypto";
import fs from "node:fs";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { parseArgs } from "node:util";
import { DEFAULT_PORT, SETTINGS_PATH, readSettings } from "./server/settings.mjs";

const { values } = parseArgs({
  options: { project: { type: "string" }, port: { type: "string" }, "new-token": { type: "boolean" } },
});
let old = {};
try {
  old = readSettings();
} catch {
  // First run, or a damaged file: start over.
}
const project = fs.realpathSync(values.project ?? path.join(path.dirname(fileURLToPath(import.meta.url)), "../.."));
if (!fs.existsSync(path.join(project, "project.godot"))) throw new Error(`${project} is not the game repo`);
const port = Number(values.port ?? old.port ?? DEFAULT_PORT);
if (!Number.isInteger(port) || port < 1024 || port > 65535) throw new Error("the port must be from 1024 to 65535");
const token = values["new-token"] || !old.token ? crypto.randomBytes(32).toString("hex") : old.token;

fs.mkdirSync(path.dirname(SETTINGS_PATH), { recursive: true, mode: 0o700 });
// Written apart and moved in place: the extension never reads half a file, and it is private from the start.
const fresh = `${SETTINGS_PATH}.${process.pid}`;
fs.writeFileSync(fresh, JSON.stringify({ token, port, project_root: project.replaceAll("\\", "/") }, null, "\t"), {
  mode: 0o600,
  flag: "wx",
});
fs.renameSync(fresh, SETTINGS_PATH);
console.log(`Settings written to ${SETTINGS_PATH}\nClaude may draw in ${project}\nPort ${port}`);
