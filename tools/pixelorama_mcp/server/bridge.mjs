// Sends one command to the extension inside Pixelorama. node:http and not fetch: fetch adds browser headers
// (Sec-Fetch-Mode), which the extension refuses.
import http from "node:http";

const TIMEOUT_MS = 30_000;
const MAX_ANSWER = 32 * 1024 * 1024;

export function sendCommand({ port, token }, command, params) {
  const body = Buffer.from(JSON.stringify({ command, params }));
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
          Authorization: `Bearer ${token}`,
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
          try {
            resolve(JSON.parse(Buffer.concat(chunks).toString("utf8")));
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
