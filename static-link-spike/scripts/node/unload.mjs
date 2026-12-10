// Does Node unload the addon when the only worker that loaded it exits? And can it come back?
import { Worker } from 'node:worker_threads';
import { readFileSync } from 'node:fs';
const [addon, image] = process.argv.slice(2);
const mapped = () => readFileSync('/proc/self/maps', 'utf8').split('\n').filter((l) => l.endsWith('.node')).map((l) => l.split(/\s+/).pop());
const code = `
  const { workerData, parentPort } = require('node:worker_threads');
  const core = require(workerData.addon);
  core.decodeImage(workerData.image, { profile: 'srgb', strict: false, size: 200 })
    .then((b) => b.save('/tmp/unload-' + workerData.round + '.jpg', { format: 'jpeg', quality: 80, progressive: false, effort: 'low', decodingTier: 0 }, { steps: [], size: 100, fit: 'inside' }))
    .then(() => parentPort.postMessage('worker ' + workerData.round + ': vips ' + core.vipsVersion() + ', decoded and saved'))
    .catch((e) => parentPort.postMessage('worker ' + workerData.round + ' failed: ' + e.message));
`;
for (const round of [1, 2, 3]) {
  await new Promise((resolve, reject) => {
    const w = new Worker(code, { eval: true, workerData: { addon, image, round } });
    w.on('message', (m) => console.log(m));
    w.on('error', reject);
    w.on('exit', resolve);
  });
  await new Promise((r) => setTimeout(r, 200));
  console.log(`after worker ${round} exited, mapped:`, [...new Set(mapped())].join(' ') || '(nothing)');
}
console.log('main thread done');
