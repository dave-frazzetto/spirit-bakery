// node run.mjs <build out dir> <probe.gd> <png prefix> [WxH=1920x1080] [query, e.g. ?touch=1] : runs a probe in headless Chrome
import fs from 'fs';
import { openChrome, saveShots, sleep } from './chrome_page.mjs';
const [, , build, probe, prefix, wh = '1920x1080', query = ''] = process.argv;
const page = await openChrome({ build, size: wh.split('x').map(Number), onLog: (line) => console.log('|', line) });
const end = async (code) => { await page.close(); process.exit(code); };
await page.addScript(`window.__out=[];window.__probe=${JSON.stringify(fs.readFileSync(probe, 'utf8'))}`);
await page.open(query);
const t0 = Date.now();
for (;;) {
	await sleep(400);
	for (const file of await saveShots(page, prefix)) console.log('saved', file);
	const done = await page.evaluate('window.__done');
	if (done && !(await page.evaluate('window.__out.length'))) { console.log('DONE', done); await end(done === 'ok' ? 0 : 1); }
	if (Date.now() - t0 > 100000) { console.log('TIMEOUT'); await end(3); }
}
