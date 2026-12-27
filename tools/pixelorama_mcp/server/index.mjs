#!/usr/bin/env node
// The MCP server Claude starts: JSON-RPC over stdin and stdout, one message a line. No packages on purpose: nothing to
// install, nothing to pin. The tools are exactly the commands of ../extension/commands.json.
import fs from "node:fs";
import readline from "node:readline";
import { sendCommand } from "./bridge.mjs";
import { readSettings } from "./settings.mjs";

const PROTOCOLS = ["2025-06-18", "2025-03-26", "2024-11-05"];
const COMMANDS = JSON.parse(fs.readFileSync(new URL("../extension/commands.json", import.meta.url), "utf8"));
const READ_ONLY = new Set(["status", "list_projects", "project_info", "read_pixels", "view"]);

function schemaOf({ type, min, max, description }) {
  switch (type) {
    case "integer":
      return { type, minimum: min, maximum: max, description };
    case "boolean":
      return { type, description };
    case "colour_map":
      return { type: "object", additionalProperties: { type: "string" }, description };
    case "rows":
      return { type: "array", items: { type: "string" }, maxItems: max, description };
    default:
      return { type: "string", description };
  }
}

const TOOLS = Object.entries(COMMANDS).map(([name, { description, params }]) => ({
  name,
  description,
  inputSchema: {
    type: "object",
    properties: Object.fromEntries(Object.entries(params).map(([key, spec]) => [key, schemaOf(spec)])),
    required: Object.keys(params).filter((key) => params[key].required),
    additionalProperties: false,
  },
  annotations: { readOnlyHint: READ_ONLY.has(name), openWorldHint: false },
}));

async function callTool(name, params) {
  if (!Object.hasOwn(COMMANDS, name)) throw new Error(`unknown tool ${name}`);
  const { ok, error, png_base64: png, ...fields } = await sendCommand(readSettings(), name, params ?? {});
  if (!ok) throw new Error(error ?? "Pixelorama refused");
  const content = [{ type: "text", text: JSON.stringify(fields) }];
  if (png) content.unshift({ type: "image", data: png, mimeType: "image/png" });
  return { content };
}

async function answer({ method, params }) {
  switch (method) {
    case "initialize":
      return {
        protocolVersion: PROTOCOLS.includes(params?.protocolVersion) ? params.protocolVersion : PROTOCOLS[0],
        capabilities: { tools: {} },
        serverInfo: { name: "spirit-bakery-pixelorama", version: "1.0.0" },
        instructions: "Before drawing, load the spirit-bakery-art skill of the game repo.",
      };
    case "ping":
      return {};
    case "tools/list":
      return { tools: TOOLS };
    case "tools/call":
      try {
        return await callTool(params?.name, params?.arguments);
      } catch (error) {
        return { isError: true, content: [{ type: "text", text: error.message }] };
      }
    default:
      throw Object.assign(new Error(`unknown method ${method}`), { code: -32601 });
  }
}

const send = (message) => process.stdout.write(`${JSON.stringify({ jsonrpc: "2.0", ...message })}\n`);

// One at a time and in order: two drawings must never overlap.
let queue = Promise.resolve();
readline.createInterface({ input: process.stdin }).on("line", (line) => {
  let message;
  try {
    message = JSON.parse(line);
  } catch {
    send({ id: null, error: { code: -32700, message: "not JSON" } });
    return;
  }
  // No id: a notification, which gets no answer.
  if (message?.id === undefined || message.id === null) return;
  queue = queue.then(async () => {
    try {
      send({ id: message.id, result: await answer(message) });
    } catch (error) {
      send({ id: message.id, error: { code: error.code ?? -32603, message: error.message } });
    }
  });
});
