import { Worker } from 'node:worker_threads';
import { readFileSync } from 'node:fs';
const addon = process.argv[2];
const mapped = () => readFileSync('/proc/self/maps', 'utf8').split('\n').filter((l) => l.endsWith('.node')).length > 0;
for (const round of [1, 2]) {
  await new Promise((resolve, reject) => {
    const w = new Worker(`require(${JSON.stringify(addon)})`, { eval: true });
    w.on('error', reject); w.on('exit', resolve);
  });
  await new Promise((r) => setTimeout(r, 200));
  console.log(`after worker ${round} exited: ${mapped() ? 'still mapped' : 'UNLOADED'}`);
}
