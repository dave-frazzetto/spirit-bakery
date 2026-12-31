// Runs in the page before the game (web_bench.mjs injects it): times every frame round the game's requestAnimationFrame
// callback, and its GPU work with EXT_disjoint_timer_query_webgl2. window.__bench.start(mode) .. stop() records.
//   free:   as in play, but not capped to the screen. The graphics chip runs at its full clock.
//   serial: after each frame one pixel is read back, so the next frame starts only when the GPU is done and nothing overlaps.
//           The chip clocks down in the pauses: its times are longer than in play.
(() => {
	const ask = window.requestAnimationFrame.bind(window);
	// A crash of the game (it stops drawing) is not a console line: make it one, or the benchmark only says "nothing after ...".
	window.addEventListener('error', (e) => console.log('PAGE ERROR', e.message, String(e.error?.stack || '').slice(0, 300)));
	window.addEventListener('unhandledrejection', (e) => console.log('PAGE ERROR', String(e.reason?.stack || e.reason).slice(0, 380)));
	const bench = window.__bench = { gl: null, mode: 'free', recording: false, frames: 0, disjoint: 0 };
	let ext = null, queries = [], last = 0, rec = null, blocked = 0;
	const pixel = new Uint8Array(4);
	const getContext = HTMLCanvasElement.prototype.getContext;
	HTMLCanvasElement.prototype.getContext = function (type, options) {
		const gl = getContext.call(this, type, options);
		if (gl && type === 'webgl2' && this.id === 'canvas' && !bench.gl) {
			bench.gl = gl;
			ext = gl.getExtension('EXT_disjoint_timer_query_webgl2');
			bench.timer = !!ext;
			const info = gl.getExtension('WEBGL_debug_renderer_info');
			// Every frame Emscripten's blitOffscreenFramebuffer asks for SCISSOR_TEST, which the browser does not know by itself:
			// the page then waits until Chrome's GPU process has worked off the whole frame. Timed here as `wait`.
			const getParameter = gl.getParameter;
			gl.getParameter = function (name) {
				const from = performance.now(), value = getParameter.call(gl, name);
				blocked += performance.now() - from;
				return value;
			};
			bench.gpu = info ? gl.getParameter(info.UNMASKED_RENDERER_WEBGL) : gl.getParameter(gl.RENDERER);
		}
		return gl;
	};
	const readQueries = (gl) => {
		if (queries.length && gl.getParameter(ext.GPU_DISJOINT_EXT)) {
			bench.disjoint++;
			for (const q of queries) gl.deleteQuery(q.query);
			queries = [];
		}
		while (queries.length && gl.getQueryParameter(queries[0].query, gl.QUERY_RESULT_AVAILABLE)) {
			const q = queries.shift();
			q.rec?.gpu.push(gl.getQueryParameter(q.query, gl.QUERY_RESULT) / 1e6);
			gl.deleteQuery(q.query);
		}
	};
	// Waits until everything sent so far is drawn.
	const sync = (gl) => {
		const target = gl.getParameter(gl.READ_FRAMEBUFFER_BINDING), pack = gl.getParameter(gl.PIXEL_PACK_BUFFER_BINDING);
		gl.bindFramebuffer(gl.READ_FRAMEBUFFER, null);
		gl.bindBuffer(gl.PIXEL_PACK_BUFFER, null);
		gl.readPixels(0, 0, 1, 1, gl.RGBA, gl.UNSIGNED_BYTE, pixel);
		gl.bindBuffer(gl.PIXEL_PACK_BUFFER, pack);
		gl.bindFramebuffer(gl.READ_FRAMEBUFFER, target);
	};
	window.requestAnimationFrame = (callback) => ask((at) => {
		const gl = bench.gl;
		if (!gl) return callback(at);
		const start = performance.now();
		if (ext) readQueries(gl);
		if (rec && last) rec.frame.push(start - last);
		last = start;
		blocked = 0;
		const query = ext && rec ? gl.createQuery() : null;
		if (query) gl.beginQuery(ext.TIME_ELAPSED_EXT, query);
		callback(at);
		if (query) {
			gl.endQuery(ext.TIME_ELAPSED_EXT);
			queries.push({ query, rec });
		}
		const done = performance.now(), inside = blocked;
		if (bench.mode === 'serial') sync(gl);
		if (rec) {
			rec.main.push(done - start - inside);
			rec.wait.push(performance.now() - done + inside);
			rec.inside.push(inside);
		}
		bench.frames++;
	});
	// Switches of the page itself ("page" in switches.json): name -> what turns it off, returning what puts it back.
	const pageSwitches = {
		// Answers the runtime's SCISSOR_TEST question from the page, without the wait.
		scissor_wait: (gl) => {
			const kept = { getParameter: gl.getParameter, enable: Object.getOwnPropertyDescriptor(gl, 'enable'), disable: Object.getOwnPropertyDescriptor(gl, 'disable') };
			let on = gl.isEnabled(gl.SCISSOR_TEST);
			const { enable, disable } = gl;
			gl.enable = function (cap) { if (cap === gl.SCISSOR_TEST) on = true; enable.call(gl, cap); };
			gl.disable = function (cap) { if (cap === gl.SCISSOR_TEST) on = false; disable.call(gl, cap); };
			gl.getParameter = (name) => name === gl.SCISSOR_TEST ? on : kept.getParameter(name);
			return () => {
				gl.getParameter = kept.getParameter;
				for (const name of ['enable', 'disable']) { delete gl[name]; if (kept[name]) Object.defineProperty(gl, name, kept[name]); }
			};
		},
	};
	let undo = null;
	bench.on = () => { undo?.(); undo = null; };
	bench.off = (name) => { bench.on(); if (!pageSwitches[name]) return false; undo = pageSwitches[name](bench.gl); return true; };
	bench.start = (mode) => { bench.mode = mode; last = 0; rec = { frame: [], main: [], wait: [], inside: [], gpu: [], from: bench.frames }; return bench.frames; };
	bench.recorded = () => rec ? rec.main.length : 0;
	bench.stop = () => { bench.stopped = rec; rec = null; return bench.frames; };
	// Later than stop(): the last GPU times arrive a few frames after their frame.
	bench.take = () => { const r = bench.stopped; bench.stopped = null; return r; };
	// What the game asks of WebGL in a frame, over the next [n] frames: {draws, calls, slowest: {function: [calls, ms]}}. A
	// function that takes long waits for Chrome's GPU process. Timing every call slows the frame: only compare the shares.
	bench.trace = (n) => new Promise((resolve) => {
		const gl = bench.gl, own = Object.getOwnPropertyDescriptors(gl), wrapped = [], seen = {};
		for (let owner = gl; owner && owner !== Object.prototype; owner = Object.getPrototypeOf(owner)) {
			for (const [name, what] of Object.entries(Object.getOwnPropertyDescriptors(owner))) {
				if (typeof what.value !== 'function' || name === 'constructor' || wrapped.includes(name)) continue;
				const real = what.value;
				wrapped.push(name);
				gl[name] = function (...args) {
					const from = performance.now(), out = real.apply(gl, args), s = seen[name] ??= [0, 0];
					s[0]++;
					s[1] += performance.now() - from;
					return out;
				};
			}
		}
		const from = bench.frames;
		const wait = () => {
			if (bench.frames < from + n) return ask(wait);
			for (const name of wrapped) { delete gl[name]; if (own[name]) Object.defineProperty(gl, name, own[name]); }
			const frames = bench.frames - from, out = { draws: 0, calls: 0, slowest: {} };
			for (const name in seen) {
				out.calls += seen[name][0] / frames;
				if (/^draw(Arrays|Elements)/.test(name)) out.draws += seen[name][0] / frames;
			}
			for (const [name, [calls, time]] of Object.entries(seen).sort((a, b) => b[1][1] - a[1][1]).slice(0, 8))
				out.slowest[name] = [+(calls / frames).toFixed(1), +(time / frames).toFixed(3)];
			resolve(out);
		};
		ask(wait);
	});
})();
