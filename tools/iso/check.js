#!/usr/bin/env node
// Checks that the map in assets/iso is what the baker makes from the current city data:
// the same pictures, pixel for pixel, and the same manifest. Then that the place pictures in
// assets/pixel are what tools/iso/pictures.js cuts from it.
//   godot --headless --script res://tools/export_city.gd   (writes build/city.json)
//   node tools/iso/check.js
// On a mismatch, rebake with: node tools/iso/bake.js --out assets/iso
'use strict';
const fs = require('fs'), path = require('path'), os = require('os');
const { bake, decode } = require('./bake.js');
const { pictures: placePictures } = require('./pictures.js');
const BAKED = path.resolve(__dirname, '..', '..', 'assets', 'iso');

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
// The phone's place icons and listing pictures are cut from the map, so they follow it too.
const PIXEL = path.resolve(__dirname, '..', '..', 'assets', 'pixel'), cut = fs.mkdtempSync(path.join(os.tmpdir(), 'pictures-'));
const made = placePictures(fresh, cut);
for (const f of made) {
  if (!fs.existsSync(path.join(PIXEL, f))) { problems.push(`missing assets/pixel/${f}`); continue; }
  const a = decode(path.join(cut, f)), b = decode(path.join(PIXEL, f));
  if (a.w !== b.w || a.h !== b.h || a.ch !== b.ch || !a.data.equals(b.data)) problems.push(`assets/pixel/${f} differs from the map`);
}
for (const dir of ['map_places', 'listings'])
  for (const name of fs.readdirSync(path.join(PIXEL, dir))) if (name.endsWith('.png') && !made.includes(`${dir}/${name}`)) problems.push(`left over assets/pixel/${dir}/${name}`);
fs.rmSync(cut, { recursive: true, force: true });
fs.rmSync(fresh, { recursive: true, force: true });
if (problems.length) {
  console.error(problems.slice(0, 40).join('\n') + (problems.length > 40 ? `\n... ${problems.length - 40} more` : ''));
  console.error('The baked map is out of date: node tools/iso/bake.js --out assets/iso, then node tools/iso/pictures.js');
  process.exit(1);
}
console.log(`assets/iso matches the city data: ${want.length} pictures and the manifest, and ${made.length} place pictures follow it`);
