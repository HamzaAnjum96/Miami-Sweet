#!/usr/bin/env node
// Checks that the map in assets/iso is what the baker makes from the current city data:
// the same pictures, pixel for pixel, and the same manifest.
//   godot --headless --script res://tools/export_city.gd   (writes build/city.json)
//   node tools/iso/check.js
// On a mismatch, rebake with: node tools/iso/bake.js --out assets/iso
'use strict';
const fs = require('fs'), path = require('path'), os = require('os'), zlib = require('zlib');
const { bake } = require('./bake.js');
const BAKED = path.resolve(__dirname, '..', '..', 'assets', 'iso');

// The pixels of a PNG (8 bits per channel, grey, RGB or RGBA), unfiltered.
function decode(file) {
  const buf = fs.readFileSync(file);
  let at = 8, w = 0, h = 0, ch = 0; const idat = [];
  while (at < buf.length) {
    const len = buf.readUInt32BE(at), type = buf.toString('ascii', at + 4, at + 8), data = buf.subarray(at + 8, at + 8 + len);
    if (type === 'IHDR') { w = data.readUInt32BE(0); h = data.readUInt32BE(4); ch = { 0: 1, 2: 3, 6: 4 }[data[9]]; if (data[8] !== 8 || !ch || data[12]) throw new Error(`${file}: unsupported PNG`); }
    else if (type === 'IDAT') idat.push(data);
    at += 12 + len;
  }
  const raw = zlib.inflateSync(Buffer.concat(idat)), stride = w * ch, out = Buffer.alloc(stride * h);
  for (let y = 0; y < h; y++) {
    const f = raw[y * (stride + 1)], src = raw.subarray(y * (stride + 1) + 1, (y + 1) * (stride + 1)), row = y * stride;
    for (let i = 0; i < stride; i++) {
      const a = i >= ch ? out[row + i - ch] : 0, b = y ? out[row - stride + i] : 0, c = i >= ch && y ? out[row - stride + i - ch] : 0;
      let p = 0;
      if (f === 1) p = a; else if (f === 2) p = b; else if (f === 3) p = (a + b) >> 1;
      else if (f === 4) { const e = a + b - c, pa = Math.abs(e - a), pb = Math.abs(e - b), pc = Math.abs(e - c); p = pa <= pb && pa <= pc ? a : pb <= pc ? b : c; }
      out[row + i] = (src[i] + p) & 255;
    }
  }
  return { w, h, ch, data: out };
}

function pictures(dir, base = dir) {
  let out = [];
  for (const name of fs.readdirSync(dir).sort()) {
    const f = path.join(dir, name);
    if (fs.statSync(f).isDirectory()) out = out.concat(pictures(f, base));
    else if (name.endsWith('.png')) out.push(path.relative(base, f));
  }
  return out;
}

const fresh = fs.mkdtempSync(path.join(os.tmpdir(), 'iso-'));
bake({ out: fresh });
const problems = [], want = pictures(fresh), have = pictures(BAKED);
for (const f of want) if (!have.includes(f)) problems.push(`missing ${f}`);
for (const f of have) if (!want.includes(f)) problems.push(`left over ${f}`);
for (const f of want.filter(f => have.includes(f))) {
  const a = decode(path.join(fresh, f)), b = decode(path.join(BAKED, f));
  if (a.w !== b.w || a.h !== b.h || a.ch !== b.ch) { problems.push(`${f}: ${b.w}x${b.h}x${b.ch}, expected ${a.w}x${a.h}x${a.ch}`); continue; }
  if (!a.data.equals(b.data)) { let n = 0; for (let i = 0; i < a.data.length; i++) if (a.data[i] !== b.data[i]) n++; problems.push(`${f}: ${n} bytes differ`); }
}
for (const f of have) if (!fs.existsSync(path.join(BAKED, f + '.import'))) problems.push(`${f} has no import settings`);
const manifest = f => JSON.stringify(JSON.parse(fs.readFileSync(path.join(f, 'iso.json'), 'utf8')));
if (manifest(fresh) !== manifest(BAKED)) problems.push('iso.json differs');
fs.rmSync(fresh, { recursive: true, force: true });
if (problems.length) {
  console.error(problems.slice(0, 40).join('\n') + (problems.length > 40 ? `\n... ${problems.length - 40} more` : ''));
  console.error('The baked map is out of date: node tools/iso/bake.js --out assets/iso');
  process.exit(1);
}
console.log(`assets/iso matches the city data: ${want.length} pictures and the manifest`);
