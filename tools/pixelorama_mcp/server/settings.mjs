// The connector's settings on this computer: ~/.spirit-bakery/pixelorama_mcp.json (see setup.mjs and bridge_config.gd).
import fs from "node:fs";
import os from "node:os";
import path from "node:path";

export const DEFAULT_PORT = 47373;
export const SETTINGS_PATH = path.join(os.homedir(), ".spirit-bakery", "pixelorama_mcp.json");

export function readSettings(file = SETTINGS_PATH) {
  let settings;
  try {
    settings = JSON.parse(fs.readFileSync(file, "utf8"));
  } catch {
    throw new Error("The connector is not set up on this computer: see tools/pixelorama_mcp/README.md.");
  }
  if (!/^[0-9a-f]{64}$/.test(settings.token) || !Number.isInteger(settings.port)) {
    throw new Error("The connector's settings file is damaged: run tools/pixelorama_mcp/setup.mjs again.");
  }
  return settings;
}
