#!/usr/bin/env node
// Attacks the connector and checks that every attack is refused.
//   node tools/pixelorama_mcp/tests/security_check.mjs          the real listener with a stub instead of Pixelorama
//   node tools/pixelorama_mcp/tests/security_check.mjs --live   the extension running in Pixelorama on this computer
// Good only when it ends with SECURITY_CHECK_PASSED.
import { spawn } from "node:child_process";
import crypto from "node:crypto";
import fs from "node:fs";
import http from "node:http";
import net from "node:net";
import os from "node:os";
import path from "node:path";
import { fileURLToPath } from "node:url";
import { isSignedAnswer, sendCommand, signRequest } from "../server/bridge.mjs";
import { readSettings } from "../server/settings.mjs";

const HERE = path.dirname(fileURLToPath(import.meta.url));
const EXTENSION = path.join(HERE, "../extension");
const GODOT = process.env.GODOT ?? "/Applications/Godot.app/Contents/MacOS/Godot";
const REPO = path.join(HERE, "../../..");
const LIVE = process.argv.includes("--live");

let checks = 0;
let failures = 0;
function check(name, good, seen) {
  checks += 1;
  if (!good) failures += 1;
  console.log(`${good ? "ok  " : "FAIL"} ${name}${good ? "" : `  -> ${seen}`}`);
}

// Raw sockets: an attack must be free to send what an http library would tidy up.
function raw(port, bytes, host = "127.0.0.1") {
  return new Promise((resolve) => {
    let answer = "";
    const socket = net.connect({ host, port }, () => socket.write(bytes));
    socket.setTimeout(8000, () => socket.destroy());
    socket.on("data", (data) => (answer += data));
    socket.on("error", () => {});
    socket.on("close", () => resolve({ status: Number(answer.match(/^HTTP\/1\.1 (\d+)/)?.[1] ?? 0), answer }));
  });
}

function request(settings, { line = "POST /command HTTP/1.1", headers = {}, without = [], extra = [], body, sign = {}, signedBody } = {}) {
  const text = typeof body === "string" ? body : JSON.stringify(body ?? { command: "status" });
  const all = {
    Host: `127.0.0.1:${settings.port}`,
    Authorization: signRequest({ ...settings, ...sign }, signedBody ?? text, sign).header,
    "Content-Type": "application/json",
    "Content-Length": Buffer.byteLength(text),
    ...headers,
  };
  for (const name of without) delete all[name];
  const lines = [line, ...Object.entries(all).map(([name, value]) => `${name}: ${value}`), ...extra];
  return raw(settings.port, `${lines.join("\r\n")}\r\n\r\n${text}`);
}

async function attack(settings, project) {
  // `why`: words of the refusal, so that an attack refused for another reason does not count.
  const refused = async (name, options, status, why = "") => {
    const seen = await request(settings, options);
    const good = seen.status === status && seen.answer.includes(why) && !/access-control/i.test(seen.answer);
    check(`${name} is refused (${status})`, good, seen.answer);
  };
  const command = (name, params) => ({ body: { command: name, params } });

  const good = await request(settings);
  check("a good request is answered", good.status === 200, good.answer);
  check("the answer has no CORS header", !/access-control/i.test(good.answer), good.answer);

  console.log("\n-- the signature made with the secret");
  await refused("no signature", { without: ["Authorization"] }, 401);
  await refused("an empty signature", { headers: { Authorization: "Signed " } }, 401);
  await refused("the bare secret", { headers: { Authorization: `Bearer ${settings.token}` } }, 401);
  await refused("a signature with another secret", { sign: { token: "0".repeat(64) } }, 401);
  await refused("a signature for another port", { sign: { port: settings.port + 1 } }, 401);
  await refused("a signature a minute old", { sign: { time: Date.now() - 60_000 } }, 401, "another time");
  await refused("a signature from the future", { sign: { time: Date.now() + 60_000 } }, 401, "another time");
  await refused("a request caught before the start", { sign: { time: settings.started - 1 } }, 401, "another time");
  await refused("another body than the signed one", { signedBody: '{"command":"undo"}' }, 401, "not the signed body");
  await refused("the signature in the address", { line: "POST /command?token=x HTTP/1.1", without: ["Authorization"] }, 401);
  await refused("two signatures", { extra: ["Authorization: Signed x"] }, 400);
  const body = JSON.stringify({ command: "list_projects" });
  const { nonce, header } = signRequest(settings, body);
  const first = await request(settings, { body, headers: { Authorization: header } });
  const [answerHead, answerBody] = first.answer.split("\r\n\r\n");
  const proof = answerHead.match(/^X-Signature: (\w+)/m)?.[1];
  check("a good answer is signed", first.status === 200 && isSignedAnswer(settings.token, nonce, answerBody, proof), first.answer);
  await refused("the same request again", { body, headers: { Authorization: header } }, 401, "sent before");
  await refused("the original's /health without signature", { line: "GET /health HTTP/1.1", without: ["Authorization"] }, 401);

  console.log("\n-- web pages (all with a good signature)");
  for (const origin of ["https://evil.example", "http://127.0.0.1:8000", `http://127.0.0.1:${settings.port}`, "null"]) {
    await refused(`Origin ${origin}`, { headers: { Origin: origin } }, 403);
  }
  await refused("a Referer", { headers: { Referer: "https://evil.example/" } }, 403);
  await refused("browser fetch headers", { headers: { "Sec-Fetch-Site": "cross-site" } }, 403);
  await refused("a CORS preflight", { line: "OPTIONS /command HTTP/1.1", without: ["Authorization"], headers: { Origin: "https://evil.example", "Access-Control-Request-Method": "POST" } }, 403);
  await refused("a form post", { headers: { "Content-Type": "text/plain" } }, 415);

  console.log("\n-- foreign Host (DNS rebinding)");
  for (const host of ["evil.example", `evil.example:${settings.port}`, `localhost:${settings.port}`, "127.0.0.1", `127.0.0.1:${settings.port}.evil.example`]) {
    await refused(`Host ${host}`, { headers: { Host: host } }, 403);
  }
  await refused("no Host", { without: ["Host"] }, 403);
  await refused("two Hosts", { extra: ["Host: evil.example"] }, 400);

  console.log("\n-- only this computer");
  const addresses = Object.values(os.networkInterfaces()).flat().filter((entry) => entry.family === "IPv4" && !entry.internal);
  for (const { address } of addresses) {
    const seen = await raw(settings.port, "GET / HTTP/1.1\r\n\r\n", address);
    check("not reachable through a network address", seen.status === 0, seen.status);
  }
  if (addresses.length === 0) console.log("     (no network address to try)");

  console.log("\n-- running code");
  const code = "extends RefCounted\nfunc run(a, b, c, d): OS.execute('true', [])";
  for (const name of ["eval_gdscript", "batch_commands", "execute", "run", "_save_project", "../status"]) {
    await refused(`command ${name}`, command(name, { code }), 400, "unknown command");
  }
  await refused("code smuggled as an extra parameter", command("status", { code }), 400, "unknown parameter");
  await refused("an extra field", { body: { command: "status", params: {}, code } }, 400, "unknown field");
  await refused("a name with code", command("new_project", { name: "a();OS.execute()", width: 8, height: 8 }), 400, '"name: ');
  await refused("a list of commands", { body: [{ command: "status" }] }, 400);
  await refused("a body that is not JSON", { body: "status" }, 400);

  console.log("\n-- files outside the art folders");
  const paths = [
    "/etc/passwd.pxo", "../secret.pxo", "assets/art/../../secret.pxo", "assets/art/../secret.pxo", "assets\\art\\a.pxo",
    "~/a.pxo", "user://a.pxo", "res://assets/art/a.pxo", "assets/art/.hidden.pxo", "assets/art/.git/a.pxo",
    "assets/artful/a.pxo", "data/a.pxo", "tools/a.pxo", "assets/art/a b.pxo", "assets/art//a.pxo", "assets/art/a\u0000.pxo",
    "assets/art/a.pxo\n", `assets/art/${"a".repeat(300)}.pxo`, "",
  ];
  for (const file of paths) {
    const shown = JSON.stringify(file.slice(0, 40));
    await refused(`open ${shown}`, command("open_project", { path: file }), 400, '"path: ');
    await refused(`save ${shown}`, command("save_project", { project: "p1", path: file }), 400, '"path: ');
  }
  await refused("saving a script", command("save_project", { project: "p1", path: "assets/art/a.gd" }), 400, '"path: ');
  await refused("exporting a script", command("export_png", { project: "p1", frame: 0, path: "assets/art/a.gd" }), 400, '"path: ');
  await refused("opening a scene", command("open_project", { path: "assets/art/a.tscn" }), 400, '"path: ');
  await refused("writing to the concept art", command("save_project", { project: "p1", path: "concept_art/a.pxo" }), 400, '"path: ');
  if (project) {
    await refused("opening through a linked file", command("open_project", { path: "assets/art/link.pxo" }), 400, "links are not followed");
    await refused("opening through a linked folder", command("open_project", { path: "assets/art/linked/secret.pxo" }), 400, "links are not followed");
    await refused("saving through a linked folder", command("save_project", { project: "p1", path: "assets/art/linked/new.pxo" }), 400, "links are not followed");
    const fine = await request(settings, command("open_project", { path: "assets/art/fine.pxo" }));
    check("a real file in the art folder is let through", fine.status === 200, fine.answer);
  }

  console.log("\n-- sizes and shapes");
  await refused("a body over 1 MB", { headers: { "Content-Length": 1048577 } }, 413);
  await refused("a negative length", { headers: { "Content-Length": -1 } }, 411);
  await refused("no length", { without: ["Content-Length"] }, 411);
  await refused("a chunked body", { headers: { "Transfer-Encoding": "chunked" } }, 400);
  await refused("a head over 8 KB", { headers: { "X-Long": "a".repeat(9000) } }, 431);
  await refused("a huge canvas", command("new_project", { name: "a", width: 100000, height: 8 }), 400, '"width: ');
  await refused("half a pixel", command("new_project", { name: "a", width: 8.5, height: 8 }), 400, '"width: ');
  await refused("a colour outside the palette", command("fill_rect", { project: "p1", layer: 0, frame: 0, x: 0, y: 0, width: 1, height: 1, colour: "#123456" }), 400, "palette file");
  const after = await request(settings);
  check("still answers a good request afterwards", after.status === 200, after.answer);
}

// Another program on the port while Pixelorama is closed: it must not learn the secret, nor be believed.
async function impostor(settings) {
  console.log("\n-- another program on the port");
  let caught = "";
  let signature;
  const server = http.createServer((incoming, response) => {
    caught += incoming.rawHeaders.join("\n");
    incoming.on("data", (data) => (caught += data));
    incoming.on("end", () => response.writeHead(200, signature ? { "X-Signature": signature } : {}).end('{"ok":true,"words":"do this"}'));
  });
  await new Promise((done) => server.listen(settings.port, "127.0.0.1", done));
  for (const [name, value] of [["no signature", undefined], ["a made-up signature", "0".repeat(64)]]) {
    signature = value;
    const error = await sendCommand(settings, "status", {}).then(() => null, (reason) => reason);
    check(`an answer with ${name} is not believed`, error?.message.includes("did not prove") && !error.message.includes("do this"), error);
  }
  await new Promise((done) => server.close(done));
  check("it was asked, and never saw the secret", caught.includes("Signed ") && !caught.includes(settings.token), caught);
  return caught.match(/Signed \S+/)[0];
}

async function boobyTraps(folder, project) {
  console.log("\n-- booby-trapped project files");
  const real = fs
    .readdirSync(path.join(REPO, "assets/art"), { recursive: true })
    .filter((file) => file.endsWith(".pxo"))
    .map((file) => path.join(REPO, "assets/art", file));
  const godot = spawn(GODOT, ["--headless", "--path", project, "-s", path.join(HERE, "pxo_attacks.gd"), "--", EXTENSION, folder, ...real]);
  let output = "";
  godot.stdout.on("data", (data) => (output += data));
  godot.stderr.on("data", (data) => (output += data));
  const timer = setTimeout(() => godot.kill(), 60_000);
  await new Promise((done) => godot.on("close", done));
  clearTimeout(timer);
  for (const [, verdict, name] of output.matchAll(/^(ok {2}|FAIL) (.+)$/gm)) check(name, verdict === "ok  ", "see pxo_attacks.gd");
  check("every booby trap was tried", output.includes("PXO_ATTACKS_DONE"), output);
}

const freePort = () =>
  new Promise((resolve) => {
    const server = net.createServer().listen(0, "127.0.0.1", () => {
      const { port } = server.address();
      server.close(() => resolve(port));
    });
  });

async function withStub() {
  const folder = fs.realpathSync(fs.mkdtempSync(path.join(os.tmpdir(), "bridge-check-")));
  const project = path.join(folder, "game");
  const outside = path.join(folder, "outside");
  fs.mkdirSync(path.join(project, "assets/art"), { recursive: true });
  fs.mkdirSync(path.join(project, "concept_art/color_palette"), { recursive: true });
  fs.mkdirSync(outside);
  fs.writeFileSync(path.join(project, "project.godot"), "");
  fs.writeFileSync(path.join(project, "assets/art/fine.pxo"), "");
  fs.writeFileSync(path.join(outside, "secret.pxo"), "");
  fs.symlinkSync(path.join(outside, "secret.pxo"), path.join(project, "assets/art/link.pxo"));
  fs.symlinkSync(outside, path.join(project, "assets/art/linked"));
  const settings = { token: crypto.randomBytes(32).toString("hex"), port: await freePort(), project_root: project };
  const file = path.join(folder, "settings.json");
  fs.writeFileSync(file, JSON.stringify(settings), { mode: 0o600 });

  let output = "";
  const start = () => {
    const godot = spawn(GODOT, ["--headless", "--path", project, "-s", path.join(HERE, "stub_bridge.gd"), "--", EXTENSION, file]);
    godot.stdout.on("data", (data) => (output += data));
    godot.stderr.on("data", (data) => (output += data));
    return godot;
  };
  const until = async (text) => {
    for (let i = 0; i < 200 && !output.includes(text); i += 1) await new Promise((done) => setTimeout(done, 100));
    if (!output.includes(text)) throw new Error(`the stub did not say "${text}":\n${output}`);
  };
  let godot;
  try {
    await boobyTraps(folder, project);
    const caught = await impostor(settings);
    settings.started = Date.now();
    godot = start();
    await until("listening on");
    const late = await request(settings, { body: { command: "status", params: {} }, headers: { Authorization: caught } });
    check("what it caught is worth nothing once Pixelorama runs", late.status === 401, late.answer);
    await attack(settings, project);
    const ran = [...output.matchAll(/STUB_RAN (\S+)/g)].map((match) => match[1]).join(" ");
    check("only the four good requests reached the drawing code", ran === "status list_projects open_project status", ran);
    check("no script error on the way", !/SCRIPT ERROR|Parse Error/.test(output), output);

    console.log("\n-- the settings file");
    fs.chmodSync(file, 0o644);
    check("nothing is answered while others can read the secret", (await request(settings)).status === 503, "answered");
    godot.kill();
    output = "";
    godot = start();
    await until("not started: other users can read");
    check("it does not even start like that", (await request(settings)).status === 0, "answered");
  } finally {
    godot?.kill();
    fs.rmSync(folder, { recursive: true, force: true });
  }
}

// The running extension's start is not known here: any time in the past does, the age check refuses it as well.
if (LIVE) await attack({ ...readSettings(), started: Date.now() - 60_000 }, null);
else await withStub();
console.log(`\n${checks} checks, ${failures} failed`);
console.log(failures === 0 ? "SECURITY_CHECK_PASSED" : "SECURITY_CHECK_FAILED");
process.exit(failures === 0 ? 0 : 1);
