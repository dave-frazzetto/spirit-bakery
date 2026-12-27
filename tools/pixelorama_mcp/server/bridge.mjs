// Sends one command to the extension inside Pixelorama. node:http and not fetch: fetch adds browser headers
// (Sec-Fetch-Mode), which the extension refuses.
// The secret never leaves this process: any program could be sitting on the port while Pixelorama is closed. Requests
// are signed with it, for one use within seconds, and an answer counts only when it is signed with it too.
import crypto from "node:crypto";
import http from "node:http";

const TIMEOUT_MS = 30_000;
const MAX_ANSWER = 32 * 1024 * 1024;
const MAX_BODY = 1024 * 1024;

const sha256 = (bytes) => crypto.createHash("sha256").update(bytes).digest("hex");
const hmac = (token, text) => crypto.createHmac("sha256", token).update(text).digest("hex");

// The Authorization header of one request; the same is checked in ../extension/request_guard.gd.
export function signRequest({ port, token }, body, { time = Date.now(), nonce = crypto.randomBytes(16).toString("hex") } = {}) {
  const hash = sha256(body);
  return { nonce, header: `Signed ${time}.${nonce}.${hash}.${hmac(token, `request ${port} ${time} ${nonce} ${hash}`)}` };
}

export function isSignedAnswer(token, nonce, body, signature) {
  const good = Buffer.from(hmac(token, `answer ${nonce} ${sha256(body)}`));
  const seen = Buffer.from(String(signature ?? ""));
  return seen.length === good.length && crypto.timingSafeEqual(seen, good);
}

export function sendCommand({ port, token }, command, params) {
  const body = Buffer.from(JSON.stringify({ command, params }));
  if (body.length > MAX_BODY) return Promise.reject(new Error("the request is too large: draw it in smaller parts"));
  const { nonce, header } = signRequest({ port, token }, body);
  return new Promise((resolve, reject) => {
    const request = http.request(
      {
        host: "127.0.0.1",
        port,
        method: "POST",
        path: "/command",
        agent: false,
        timeout: TIMEOUT_MS,
        headers: {
          Authorization: header,
          "Content-Type": "application/json",
          "Content-Length": body.length,
        },
      },
      (response) => {
        const chunks = [];
        let size = 0;
        response.on("data", (chunk) => {
          size += chunk.length;
          if (size > MAX_ANSWER) request.destroy(new Error("the answer is too large"));
          chunks.push(chunk);
        });
        response.on("error", reject);
        response.on("end", () => {
          const answer = Buffer.concat(chunks);
          // Nothing of an unsigned answer is passed on: its words could be anybody's.
          if (!isSignedAnswer(token, nonce, answer, response.headers["x-signature"])) {
            reject(
              new Error(
                `what answered on port ${port} (HTTP ${response.statusCode}) did not prove to be our extension: check ` +
                  "that it is up to date and enabled in Pixelorama, run setup.mjs and restart Pixelorama",
              ),
            );
            return;
          }
          try {
            resolve(JSON.parse(answer.toString("utf8")));
          } catch {
            reject(new Error("the answer is not JSON"));
          }
        });
      },
    );
    request.on("timeout", () =>
      request.destroy(new Error("Pixelorama did not answer in time; look at the project before trying again")),
    );
    request.on("error", (error) =>
      reject(
        error.code === "ECONNREFUSED"
          ? new Error("Pixelorama is not running, or its Spirit Bakery bridge extension is not enabled")
          : error,
      ),
    );
    request.end(body);
  });
}
