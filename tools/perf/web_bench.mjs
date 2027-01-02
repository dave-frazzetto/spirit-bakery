#!/usr/bin/env node
// Frame-time benchmark of the web build, in a headless Chrome on the real GPU (never opens a window).
//
//   tools/web_shots/build.sh . <out>                       once per change of the game (not of this tool or of the switches)
//   node tools/perf/web_bench.mjs <out> [options]
//
//   --scenes a,b       explore1 walk1 explore2 explore4 explore6 boss fight4 fight_juice bakery shop espresso pastry_time book
//                      grimoire reveal offer map main_menu (default: ALL below); the scenes are the _stage_* functions of web_bench_probe.gd
//   --size WxH         canvas size (1920x1080). A phone: --size 1688x780 --touch, what an iPhone 13 draws
//   --touch            touch mode (?touch=1)
//   --throttle N       slows the page's main thread N times (4 stands in for a phone's CPU; the GPU stays this Mac's)
//   --switches a,b     what to turn off, each on its own, by name from switches.json ("all": every one of the file)
//   --switch-file f    another file of switches
//   --cycles N         on/off pairs per switch (6)      --frames N   frames per block (60)      --settle N   skipped first (12)
//   --mode free|serial   (free) see below
//   --repeat N         repeats of the baseline (3)      --info       print what each scene holds (scripts per frame, lights...)
//   --hitches a,b      instead of the scenes: runs these one-off actions in this order, in one fresh game after its boot
//                      warm-up, and lists the longest frames of each (_hitch_* in the probe). "all": the whole round
//   --shots prefix     a picture of each scene, and of each switch turned off
//   --json file        everything measured
//
// How it measures. The game runs with --fixed-fps 60: every frame is exactly one physics step and 1/60 s of game time, however
// fast it is drawn, so frames are the same work on every run. Nothing is capped to the screen. Columns, in ms per frame:
//   frame    time from one frame to the next, uncapped: about the slowest of main + wait, gpuP and gpu, which overlap
//   main     the page's main thread at work = scripts (physics and _process) + draw + a little engine
//   draw     culling, sorting and handing the frame to WebGL (RenderingServer's frame_pre_draw to frame_post_draw, less `wait`)
//   wait     the main thread standing still until Chrome's GPU process has caught up (see SCISSOR_TEST in web_bench_page.js)
//   gpu      the graphics chip alone (EXT_disjoint_timer_query_webgl2)
//   cpu/gpuP processor time used by the page's main thread, and by Chrome's GPU process that turns WebGL into Metal. Other
//            programs stretch the clock columns (frame, main, scripts, draw, wait), hardly these two and gpu: trust these three
//            on a busy machine
// --mode serial waits for the GPU after every frame, so nothing overlaps and frame = main + wait + other. The chip clocks down in
// the pauses, so its times come out up to twice as long and noisier: for checking only.
// A switch is measured on, off, on, off... in one page; each off block is compared with the mean of the on blocks round it, and the
// median of those differences is what the thing costs (positive: turning it off saves that much). "+-" is the noise of that median.
// "nothing" is always measured first: a switch that does nothing. A cost below its own noise or that of "nothing" is not shown to exist (~).
//
// A new switch: add it to switches.json (parts and selectors: _switch_off and _select_all in web_bench_probe.gd). No new build.
import fs from 'fs';
import { openChrome, saveShots, sleep } from '../web_shots/chrome_page.mjs';

const here = (name) => new URL(name, import.meta.url);
const ALL = ['explore1', 'explore4', 'explore6', 'boss', 'fight4', 'bakery', 'shop', 'pastry_time', 'book', 'grimoire', 'reveal', 'map', 'main_menu'];
const COLUMNS = ['frame', 'main', 'scripts', 'draw', 'wait', 'gpu', 'cpu', 'gpuP'];

const args = process.argv.slice(2);
const opt = { size: '1920x1080', cycles: 6, frames: 60, settle: 12, repeat: 3, throttle: 1, mode: 'free', scenes: ALL.join(','), switches: '', hitches: '', 'switch-file': here('switches.json') };
const FLAGS = ['touch', 'info'];
let build = null;
for (let i = 0; i < args.length; i++) {
	const name = args[i].replace(/^--/, '');
	if (!args[i].startsWith('--')) build = args[i];
	else if (FLAGS.includes(name)) opt[name] = true;
	else if (name in opt || ['shots', 'json'].includes(name)) opt[name] = args[++i];
	else { console.error('unknown option', args[i]); process.exit(2); }
}
if (!build || !fs.existsSync(build + '/web/index.pck')) { console.error('usage: node web_bench.mjs <out dir of build.sh> [options]'); process.exit(2); }
for (const n of ['cycles', 'frames', 'settle', 'repeat', 'throttle']) opt[n] = Number(opt[n]);
const library = JSON.parse(fs.readFileSync(opt['switch-file'], 'utf8'));
const wanted = opt.switches === 'all' ? Object.keys(library) : opt.switches.split(',').filter(Boolean);
for (const name of wanted) if (!library[name]) { console.error('no switch', name, 'in', String(opt['switch-file'])); process.exit(2); }

//#region Numbers
const median = (v) => { const s = [...v].sort((a, b) => a - b); return s.length ? (s[(s.length - 1) >> 1] + s[s.length >> 1]) / 2 : NaN; };
const quantile = (v, q) => { const s = [...v].sort((a, b) => a - b); return s.length ? s[Math.min(s.length - 1, Math.floor(q * s.length))] : NaN; };
const mean = (v) => v.reduce((a, b) => a + b, 0) / v.length;
// Mean without the 10% lowest and highest: keeps work done every few frames, which a median would miss, and drops hiccups.
const typical = (v) => { const s = [...v].sort((a, b) => a - b), cut = Math.floor(s.length * 0.1); return s.length ? mean(s.slice(cut, s.length - cut)) : NaN; };
// Standard error of a median, from the median distance to it.
const noise = (v) => { const m = median(v); return 1.2533 * 1.4826 * median(v.map((x) => Math.abs(x - m))) / Math.sqrt(v.length); };
const ms = (x) => Number.isFinite(x) ? x.toFixed(2) : '-';
//#endregion

const t0 = Date.now();
const page = await openChrome({
	build, size: opt.size.split('x').map(Number),
	flags: ['--disable-frame-rate-limit', '--disable-gpu-vsync'],
	// Isolated pages get a clock of 5 microseconds instead of 100.
	headers: { 'Cross-Origin-Opener-Policy': 'same-origin', 'Cross-Origin-Embedder-Policy': 'require-corp' },
	html: (s) => { const t = s.replace('"args":[]', '"args":["--fixed-fps","60"]'); if (t === s) throw new Error('index.html: no place for arguments'); return t; },
	onLog: (line) => console.log('|', line),
});
const fail = async (why) => { console.error('FAILED:', why); await page.close(); process.exit(1); };
await page.send('Performance.enable', { timeDomain: 'threadTicks' });
await page.addScript(fs.readFileSync(here('web_bench_page.js'), 'utf8') + `;window.__out=[];window.__probe=${JSON.stringify(fs.readFileSync(here('web_bench_probe.gd'), 'utf8'))}`);
await page.open(opt.touch ? '?touch=1' : '');

async function until(expression, seconds, what) {
	const end = Date.now() + seconds * 1000;
	for (;;) {
		const value = await page.evaluate(expression);
		if (value) return value;
		const done = await page.evaluate('window.__done');
		if (done) await fail(`${what}: the probe ended (${done})`);
		if (Date.now() > end) await fail(`${what}: nothing after ${seconds} s`);
		await sleep(50);
	}
}
async function game(op, more = {}, seconds = 120) {
	await page.evaluate(`window.__reply=null;window.sbBench(${JSON.stringify(JSON.stringify({ op, ...more }))});0`);
	const reply = JSON.parse(await until('window.__reply', seconds, op));
	if (reply.error) await fail(reply.error);
	return reply;
}
/** Turns a switch off in the game and in the page ("page"); returns how many things it touched. */
async function turnOff({ page: inPage, ...inGame }) {
	const { touched } = await game('off', { switch: inGame });
	if (!inPage) return touched;
	if (!(await page.evaluate(`window.__bench.off('${inPage}')`))) await fail(`no page switch ${inPage}`);
	return touched + 1;
}
/** Everything as it was; returns how many of the changes the game had undone by itself. */
async function turnOn() {
	await page.evaluate('window.__bench.on()');
	return (await game('on')).undone_by_game;
}
const frames = async (n) => { const from = await page.evaluate('window.__bench.frames'); await until(`window.__bench.frames>=${from + n}`, 120, 'frames'); };
async function cpu() {
	const [page_, all] = [await page.send('Performance.getMetrics'), await page.browser('SystemInfo.getProcessInfo')];
	return { main: page_.metrics.find((m) => m.name === 'ThreadTime').value * 1000, gpuP: all.processInfo.find((p) => p.type === 'GPU').cpuTime * 1000 };
}

/** One block of frames: every column of COLUMNS, and the raw frame times. */
async function measure(mode) {
	await page.evaluate(`window.__bench.mode='${mode}'`);
	await frames(opt.settle);
	await game('start');
	const before = await cpu();
	const first = await page.evaluate(`window.__bench.start('${mode}')`);
	await until(`window.__bench.recorded()>=${opt.frames}`, 300, 'measuring');
	const last = await page.evaluate('window.__bench.stop()');
	const after = await cpu();
	const parts = await game('stop');
	await frames(4);
	const raw = await page.evaluate('window.__bench.take()');
	const n = last - first;
	return {
		raw: raw.frame, frame: typical(raw.frame), main: typical(raw.main), wait: typical(raw.wait), gpu: typical(raw.gpu),
		draw: typical(parts.draw) - typical(raw.inside), scripts: typical(parts.process) + (parts.physics.length ? typical(parts.physics) : 0),
		cpu: (after.main - before.main) / n, gpuP: (after.gpuP - before.gpuP) / n,
	};
}

const row = (cells, widths) => cells.map((c, i) => i ? String(c).padStart(widths[i] ?? 9) : String(c).padEnd(widths[0])).join('');
const results = { size: opt.size, touch: !!opt.touch, throttle: opt.throttle, date: new Date().toISOString(), scenes: {} };
const save = () => { if (opt.json) fs.writeFileSync(opt.json, JSON.stringify(results, null, '\t')); };

await until('window.sbBench&&1', 180, 'starting the game');
results.gpu = await page.evaluate('window.__bench.gpu');
const system = await page.browser('SystemInfo.getInfo');
results.chrome_gpu = system.gpu.auxAttributes?.glRenderer;
console.log(`GPU: ${results.gpu}; timer queries: ${await page.evaluate('window.__bench.timer')}; ${opt.size}${opt.touch ? ' touch' : ''}, main thread slowed x${opt.throttle}`);
if (!results.gpu || /swiftshader|llvmpipe|software/i.test(results.gpu + results.chrome_gpu)) await fail('Chrome draws in software: the numbers would mean nothing');

if (opt.hitches) {
	const ROUND = 'bakery,book,grimoire,grimoire_filter,dungeon,fight,card,card,end_turn,win,dungeon,next_room,next_room,shop,pastry_time,spore_card,spore_card';
	await game('warm_up', {}, 300);
	await page.send('Emulation.setCPUThrottlingRate', { rate: opt.throttle });
	results.hitches = [];
	for (const name of (opt.hitches === 'all' ? ROUND : opt.hitches).split(',')) {
		const from = await page.evaluate("window.__bench.start('free');performance.now()");
		const { marks } = await game('hitch', { name }, 300);
		await page.evaluate('window.__bench.stop()');
		await frames(4);
		const raw = await page.evaluate('window.__bench.take()');
		let at = 0;
		const all = raw.frame.map((ms_, i) => { const f = { at: Math.round(at), frame: ms_, main: raw.main[i], wait: raw.wait[i] }; at += ms_; return f; });
		const longest = [...all].sort((a, b) => b.frame - a.frame).slice(0, 6);
		results.hitches.push({ name, marks, frames: all.length, over_33: all.filter((f) => f.frame > 33).length, over_100: all.filter((f) => f.frame > 100).length, longest });
		console.log(`\n${name}: ${all.length} frames, ${all.filter((f) => f.frame > 33).length} over 33 ms, ${all.filter((f) => f.frame > 100).length} over 100 ms; ` + marks.map(([w, t]) => `${w} @${t.toFixed(0)}`).join(', '));
		for (const f of longest) console.log(`   at ${String(f.at).padStart(6)} ms: ${f.frame.toFixed(1).padStart(7)} ms (main ${f.main.toFixed(1)}, waiting ${f.wait.toFixed(1)})`);
		save();
	}
	opt.scenes = '';
}
for (const scene of opt.scenes.split(',').filter(Boolean)) {
	console.log(`\n== ${scene} (${((Date.now() - t0) / 1000).toFixed(0)} s)`);
	await page.send('Emulation.setCPUThrottlingRate', { rate: 1 });
	await page.evaluate(`window.__bench.mode='free'`);
	const stage = async () => { await game('stage', { scene }, 180); await frames(60); };
	await stage();
	const shot = async (name) => { if (!opt.shots) return; await game('shot', { name }); for (const f of await saveShots(page, opt.shots)) console.log('saved', f); };
	await shot(scene);
	const info = await game('info');
	const counted = await page.send('Runtime.evaluate', { expression: 'window.__bench.trace(20)', awaitPromise: true, returnByValue: true });
	info.gl = counted.result.value;
	if (opt.info) console.log(JSON.stringify(info, null, 1));
	const out = results.scenes[scene] = { info, baseline: {}, switches: {} };
	await page.send('Emulation.setCPUThrottlingRate', { rate: opt.throttle });
	const keep = async () => { if (!(await game('hold')).valid) { console.log('(the scene had ended: staged again)'); await stage(); return false; } return true; };

	const widths = [22];
	console.log(row(['baseline', 'median', 'p95', ...COLUMNS], widths) + `   (${info.draw_calls} draws of Godot, ${info.gl.draws.toFixed(0)} of WebGL)`);
	for (const mode of [opt.mode]) {
		const blocks = [];
		for (let i = 0; i < opt.repeat; i++) { await keep(); blocks.push(await measure(mode)); }
		const all = blocks.flatMap((b) => b.raw);
		const sum = out.baseline[mode] = { median: median(all), p95: quantile(all, 0.95) };
		for (const c of COLUMNS) { sum[c] = median(blocks.map((b) => b[c])); sum[c + '_spread'] = Math.max(...blocks.map((b) => b[c])) - Math.min(...blocks.map((b) => b[c])); }
		console.log(row([mode, ms(sum.median), ms(sum.p95), ...COLUMNS.map((c) => ms(sum[c]))], widths));
		console.log(row(['  spread of blocks', '', '', ...COLUMNS.map((c) => ms(sum[c + '_spread']))], widths));
	}
	save();
	if (!wanted.length) continue;

	console.log(row(['switched off: saves', 'touched', ...COLUMNS.flatMap((c) => [c, '+-'])], [28, ...Array(20).fill(8)]));
	const floor = {};
	for (const name of ['nothing', ...wanted.filter((n) => n !== 'nothing')]) {
		const part = name === 'nothing' ? {} : library[name];
		let touched = 0, lost = 0;
		if (name !== 'nothing') {
			touched = await turnOff(part);
			if (touched) { await frames(opt.settle); await shot(`${scene}_no_${name}`); }
			await turnOn();
			if (!touched) { console.log(name.padEnd(28), 'not in this scene'); out.switches[name] = { touched: 0 }; continue; }
			// Once off and on, unmeasured: whatever compiles, has compiled.
			await frames(opt.settle);
		}
		const diffs = Object.fromEntries(COLUMNS.map((c) => [c, []]));
		await keep();
		let on = await measure(opt.mode);
		for (let i = 0; i < opt.cycles; i++) {
			await turnOff(part);
			const off = await measure(opt.mode);
			lost += await turnOn();
			const fresh = await keep();
			const next = await measure(opt.mode);
			if (fresh) for (const c of COLUMNS) diffs[c].push((on[c] + next[c]) / 2 - off[c]);
			on = next;
		}
		const saved = { touched, undone_by_game: lost, pairs: diffs.frame.length };
		for (const c of COLUMNS) {
			saved[c] = median(diffs[c]);
			saved[c + '_noise'] = noise(diffs[c]);
			if (name === 'nothing') floor[c] = Math.max(Math.abs(saved[c]), saved[c + '_noise']);
			saved[c + '_sure'] = Math.abs(saved[c]) > 2 * Math.max(saved[c + '_noise'], floor[c]);
		}
		out.switches[name] = saved;
		console.log(row([name, touched, ...COLUMNS.flatMap((c) => [(saved[c + '_sure'] ? '' : '~') + ms(saved[c]), ms(saved[c + '_noise'])])], [28, ...Array(20).fill(8)])
			+ (lost ? `   the game undid ${lost} changes: measured too low` : ''));
		save();
	}
}
save();
console.log(`\nDONE in ${((Date.now() - t0) / 1000).toFixed(0)} s`);
await page.close();
process.exit(0);
