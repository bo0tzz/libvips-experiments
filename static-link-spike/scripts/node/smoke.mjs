// Decode, resize and encode a JPEG through the addon; print what was linked.
import { readFileSync } from 'node:fs';
import { createRequire } from 'node:module';
const addon = process.argv[2];
const require = createRequire(import.meta.url);
const core = require(addon);
const input = process.argv[3];
const out = process.argv[4];
console.log('vips', core.vipsVersion(), 'rsvgStub(3)', core.rsvgStub?.(3) ?? 'n/a');
for (const source of [input, readFileSync(input)]) {
  const bitmap = await core.decodeImage(source, { profile: 'srgb', strict: false, size: 1440 });
  console.log('decoded', typeof source === 'string' ? 'path' : 'buffer', bitmap.width, 'x', bitmap.height);
  await bitmap.save(out, { format: 'jpeg', quality: 80, progressive: false, effort: 'medium', decodingTier: 0 },
    { steps: [], size: 250, fit: 'inside' });
  const dims = await core.imageDimensions(out);
  console.log('encoded', out, dims.width, 'x', dims.height);
  const webp = out.replace(/\.jpg$/, '.webp');
  await bitmap.save(webp, { format: 'webp', quality: 80, progressive: false, effort: 'low', decodingTier: 0 },
    { steps: ['rotate90'], size: 100, fit: 'inside' });
  console.log('encoded', webp, JSON.stringify(await core.imageDimensions(webp)));
  bitmap.close();
}
