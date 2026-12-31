// Serves a build of build.sh and opens it in a headless Chrome of its own: the part run.mjs (screenshots) and
// tools/perf/web_bench.mjs (frame times) share. Never opens a window and never leaves Chrome running.
import http from 'http';
import fs from 'fs';
import os from 'os';
import path from 'path';
import { spawn, spawnSync } from 'child_process';

const CHROME = '/Applications/Google Chrome.app/Contents/MacOS/Google Chrome';
const TYPES = { '.html': 'text/html', '.js': 'text/javascript', '.wasm': 'application/wasm' };
export const sleep = (ms) => new Promise((r) => setTimeout(r, ms));

/**
 * Opens a Chrome. `build`: out dir of build.sh; `size`: [w, h]; `flags`: more Chrome flags; `headers`: more response
 * headers; `html`: function that may rewrite index.html; `onLog`: gets every console line.
 * Returns {url, send(method, params), evaluate(js), addScript(js), open(query), browser(method), close()}.
 */
export async function openChrome({ build, size: [w, h], flags = [], headers = {}, html = (s) => s, onLog = () => {} }) {
	spawnSync(new URL('clean_orphans.sh', import.meta.url).pathname, { stdio: 'ignore' }); // Chromes of earlier runs that died
	const server = http.createServer((req, res) => {
		const file = req.url.split('?')[0];
		fs.readFile(path.join(build, 'web', file), (err, data) => {
			if (err) { res.writeHead(404); res.end(); return; }
			res.writeHead(200, { 'content-type': TYPES[path.extname(file)] || 'application/octet-stream', ...headers });
			res.end(file === '/index.html' ? html(data.toString('utf8')) : data);
		});
	});
	await new Promise((r) => server.listen(0, '127.0.0.1', r));
	const profile = fs.mkdtempSync(os.tmpdir() + '/wl-');
	const port = 9400 + process.pid % 500;
	// clean_orphans.sh knows our Chromes by the first three arguments: keep their order.
	const chrome = spawn(CHROME, ['--headless=new', '--remote-debugging-port=' + port, '--user-data-dir=' + profile,
		`--window-size=${w},${h}`, '--hide-scrollbars', '--no-first-run', '--mute-audio', ...flags, 'about:blank'], { stdio: 'ignore' });
	const removeProfile = () => { try { fs.rmSync(profile, { recursive: true, force: true }); } catch {} };
	// Also when interrupted or on an error: never leave Chrome running (a force-killed run is cleared by clean_orphans.sh).
	process.on('exit', () => { chrome.kill(); removeProfile(); });
	const close = async () => { chrome.kill(); server.close(); await sleep(300); removeProfile(); };
	for (const s of ['SIGINT', 'SIGTERM', 'SIGHUP']) process.on(s, async () => { await close(); process.exit(130); });

	const json = async (what) => (await fetch(`http://127.0.0.1:${port}/json${what}`)).json();
	let target;
	for (let i = 0; i < 60 && !target; i++) {
		await sleep(250);
		try { target = (await json('')).find((x) => x.type === 'page'); } catch {}
	}
	if (!target) { await close(); throw new Error('Chrome did not start'); }
	const connect = async (address, onEvent) => {
		const ws = new WebSocket(address);
		await new Promise((r) => { ws.onopen = r; });
		let id = 0;
		const waiting = {};
		ws.onmessage = (m) => {
			const d = JSON.parse(m.data);
			if (d.id) { waiting[d.id]?.(d); delete waiting[d.id]; } else onEvent(d);
		};
		return (method, params = {}) => new Promise((r) => {
			waiting[++id] = (d) => r(d.result);
			ws.send(JSON.stringify({ id, method, params }));
		});
	};
	const send = await connect(target.webSocketDebuggerUrl, (d) => {
		if (d.method !== 'Runtime.consoleAPICalled') return;
		const line = d.params.args.map((a) => a.value).join(' ');
		if (line.trim()) onLog(line.slice(0, 400));
	});
	await send('Runtime.enable');
	await send('Page.enable');
	await send('Emulation.setDeviceMetricsOverride', { width: w, height: h, deviceScaleFactor: 1, mobile: false });
	return {
		send, close,
		evaluate: async (expression) => (await send('Runtime.evaluate', { expression, returnByValue: true }))?.result?.value,
		addScript: (source) => send('Page.addScriptToEvaluateOnNewDocument', { source }),
		open: (query = '') => send('Page.navigate', { url: `http://127.0.0.1:${server.address().port}/index.html${query}` }),
		browser: async (method, params) => (await connect((await json('/version')).webSocketDebuggerUrl, () => {}))(method, params),
	};
}

/** Saves the pictures host.shot() left in the page as <prefix><name>.png; returns their paths. */
export async function saveShots(page, prefix) {
	const saved = [];
	const n = (await page.evaluate('window.__out.length')) || 0;
	for (let i = 0; i < n; i++) {
		const [name, data] = await page.evaluate('window.__out.shift()');
		fs.writeFileSync(prefix + name + '.png', Buffer.from(data, 'base64'));
		saved.push(prefix + name + '.png');
	}
	return saved;
}
