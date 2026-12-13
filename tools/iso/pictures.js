#!/usr/bin/env node
// Pictures of places for the phone, cut from the baked map so they show the same buildings in
// the same colours and detail:
//   assets/pixel/map_places/<place>.png       each place's lot by day, 64 x 64, for the Maps
//                                             drawer, which draws it at half size
//   assets/pixel/listings/<place>_<time>.png  each Real Estate property in its street, 360 x 122,
//                                             at each of the map's four baked times of day
// Run after baking the map:  node tools/iso/pictures.js
'use strict';
const fs = require('fs'), path = require('path');
const { shade, decode, writePng, M } = require('./bake.js');
const ROOT = path.resolve(__dirname, '..', '..');

// The map's baked times of day, which the listing pictures follow.
const TIMES = [['day', 12.5], ['golden', 17.8], ['dusk', 19.4], ['night', 22.5]];
const ICON = 64, ICON_HOUR = 12.5, INK = [18, 12, 30], LOT_MARGIN = 3;
const LISTING_W = 360, LISTING_H = 122, HEADROOM = 14, BACK = [33, 24, 47];
// The rest of the street keeps this much of its light, so the listing stands out.
const STREET = 0.7, EDGE = 48;
// Places that spread too far to read at icon size show the part that names them: the pier kiosk
// without its long walkway, and the dealership's pole sign over a row of cars rather than the
// whole car park. World units, from the building's [x0, y0, x1, y1].
const ICON_FRAMES = {
  tide_pier: r => [r[0] - LOT_MARGIN, r[1] - LOT_MARGIN, r[2] + LOT_MARGIN, r[3] + LOT_MARGIN],
  sunset_motors: r => [r[0] - LOT_MARGIN, r[1] + 48, r[0] + 46, r[3] + LOT_MARGIN],
};

// The baked map: lit view pixels, with the place, height and kind of surface under each.
function BakedMap(iso) {
  const man = JSON.parse(fs.readFileSync(path.join(iso, 'iso.json'), 'utf8'));
  const CS = man.chunk, baked = new Set(man.lod0.map(([x, y]) => x + '_' + y)), chunks = new Map();
  const sea = [[M.P.water[0], M.P.water[1], M.P.water[2], 255], [0, 0, 0, 255 - (14 << 4)], [0, 0, 0, 255], [0, 4, 0, 255]];
  const layers = [0, 1, 2, 3].map(() => new Uint8Array(4)), rgb = new Uint8ClampedArray(3);
  function chunk(gx, gy) {
    const key = gx + '_' + gy;
    if (!chunks.has(key)) chunks.set(key, baked.has(key) ? decode(path.join(iso, 'l0', key + '.png')).data : null);
    return chunks.get(key);
  }
  this.man = man;
  // Lights the pixel at view (sx, sy) with L. Open sea has no chunk and is lit as still water.
  this.at = function (sx, sy, L) {
    const gx = Math.floor(sx / CS), gy = Math.floor(sy / CS), data = gx >= 0 && gy >= 0 ? chunk(gx, gy) : null;
    let lay = sea;
    if (data) {
      const x = sx - gx * CS, y = sy - gy * CS;
      for (let q = 0; q < 4; q++) { const o = (((q >> 1) * CS + y) * CS * 2 + (q & 1) * CS + x) * 4; for (let k = 0; k < 4; k++) layers[q][k] = data[o + k]; }
      lay = layers;
    }
    shade(lay[0], lay[1], lay[2], lay[3], L, 0, rgb, 0);
    const z = lay[3][1] / 2 - 2, a = (sx - man.OX) / 2 + (sy - man.OY), b = (sy - man.OY) - (sx - man.OX) / 2;
    return { r: rgb[0], g: rgb[1], b: rgb[2], place: 255 - lay[0][3], kind: (255 - lay[1][3]) >> 4, z, X: a + z, Y: b + z };
  };
}

// Is this pixel part of the place's lot: its building, or what stands on its ground?
function onLot(q, p, frame) {
  const inside = q.X >= frame[0] && q.X <= frame[2] && q.Y >= frame[1] && q.Y <= frame[3];
  return inside && (q.place === p.index || (q.kind !== 14 && q.z > -1));
}

// The ground a place stands on, in world units: everything of its own, and a margin of pavement.
function lotFrame(map, id) {
  const p = map.man.places[id];
  if (ICON_FRAMES[id]) return ICON_FRAMES[id](p.rect);
  const L = M.lightAt(ICON_HOUR), f = [Infinity, Infinity, -Infinity, -Infinity];
  for (let sy = p.box[1]; sy <= p.box[3]; sy++) for (let sx = p.box[0]; sx <= p.box[2]; sx++) {
    const q = map.at(sx, sy, L);
    if (q.place !== p.index) continue;
    f[0] = Math.min(f[0], q.X); f[1] = Math.min(f[1], q.Y); f[2] = Math.max(f[2], q.X); f[3] = Math.max(f[3], q.Y);
  }
  return [f[0] - LOT_MARGIN, f[1] - LOT_MARGIN, f[2] + LOT_MARGIN, f[3] + LOT_MARGIN];
}

// The lot cut out of the map at 1:1, with transparent surroundings. Palms, cars and lamps on it
// stay; anything of another place's that towers over the building, like a dock's light mast, goes.
function cutOut(map, id) {
  const p = map.man.places[id], frame = lotFrame(map, id), L = M.lightAt(ICON_HOUR), OX = map.man.OX, OY = map.man.OY;
  const corners = [[frame[0], frame[1]], [frame[2], frame[1]], [frame[0], frame[3]], [frame[2], frame[3]]].map(([X, Y]) => [X - Y + OX, (X + Y) / 2 + OY]);
  const x0 = Math.floor(Math.min(...corners.map(c => c[0]), p.box[0])) - 2, x1 = Math.ceil(Math.max(...corners.map(c => c[0]), p.box[2])) + 2;
  const y0 = Math.floor(Math.min(...corners.map(c => c[1]), p.box[1]) - p.top - 40), y1 = Math.ceil(Math.max(...corners.map(c => c[1]), p.box[3])) + 2;
  const w = x1 - x0, h = y1 - y0, px = new Uint8ClampedArray(w * h * 4), standing = new Float32Array(w * h).fill(-1);
  for (let y = 0; y < h; y++) for (let x = 0; x < w; x++) {
    const q = map.at(x0 + x, y0 + y, L), o = (y * w + x) * 4;
    if (!onLot(q, p, frame)) continue;
    px[o] = q.r; px[o + 1] = q.g; px[o + 2] = q.b; px[o + 3] = 255;
    if (q.place !== p.index && q.z > 1.5) standing[y * w + x] = q.z;
  }
  dropTall(px, standing, w, h, Math.max(44, p.top + 16));
  dropSpecks(px, w, h, 12);
  return { w, h, px };
}

// Clears whatever stands on the lot without belonging to the place and rises above limit.
function dropTall(px, standing, w, h, limit) {
  const seen = new Uint8Array(w * h);
  for (let start = 0; start < w * h; start++) {
    if (seen[start] || standing[start] < 0) continue;
    const part = [start]; let top = standing[start]; seen[start] = 1;
    for (let k = 0; k < part.length; k++) {
      const i = part[k], x = i % w, y = (i / w) | 0;
      for (const j of [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1])
        if (j >= 0 && !seen[j] && standing[j] >= 0) { seen[j] = 1; part.push(j); top = Math.max(top, standing[j]); }
    }
    if (top > limit) for (const i of part) px[i * 4 + 3] = 0;
  }
}

// Clears pieces smaller than n pixels: a bollard or a lamp left on its own reads as dirt.
function dropSpecks(px, w, h, n) {
  const seen = new Uint8Array(w * h);
  for (let start = 0; start < w * h; start++) {
    if (seen[start] || !px[start * 4 + 3]) continue;
    const part = [start]; seen[start] = 1;
    for (let k = 0; k < part.length; k++) {
      const i = part[k], x = i % w, y = (i / w) | 0;
      for (const j of [x > 0 ? i - 1 : -1, x < w - 1 ? i + 1 : -1, y > 0 ? i - w : -1, y < h - 1 ? i + w : -1])
        if (j >= 0 && !seen[j] && px[j * 4 + 3]) { seen[j] = 1; part.push(j); }
    }
    if (part.length < n) for (const i of part) px[i * 4 + 3] = 0;
  }
}

// Fits a cut-out into size x size, keeping a pixel free on each side for the outline. Each new
// pixel takes the map colour closest to the average of the pixels it covers, so the icon only
// uses colours that are on the map.
function fit(img, size) {
  let x0 = img.w, y0 = img.h, x1 = 0, y1 = 0;
  for (let y = 0; y < img.h; y++) for (let x = 0; x < img.w; x++) if (img.px[(y * img.w + x) * 4 + 3]) {
    x0 = Math.min(x0, x); y0 = Math.min(y0, y); x1 = Math.max(x1, x + 1); y1 = Math.max(y1, y + 1);
  }
  if (x1 <= x0) throw new Error('Empty place picture');
  const f = Math.min(1, (size - 2) / Math.max(x1 - x0, y1 - y0));
  const ow = Math.max(1, Math.round((x1 - x0) * f)), oh = Math.max(1, Math.round((y1 - y0) * f));
  const dx = Math.floor((size - ow) / 2), dy = Math.floor((size - oh) / 2), out = new Uint8ClampedArray(size * size * 4);
  for (let y = 0; y < oh; y++) for (let x = 0; x < ow; x++) {
    const sx0 = x0 + x / f, sx1 = x0 + (x + 1) / f, sy0 = y0 + y / f, sy1 = y0 + (y + 1) / f, covered = [];
    let area = 0, cover = 0, r = 0, g = 0, b = 0;
    for (let sy = Math.floor(sy0); sy < Math.ceil(sy1); sy++) for (let sx = Math.floor(sx0); sx < Math.ceil(sx1); sx++) {
      const part = (Math.min(sx + 1, sx1) - Math.max(sx, sx0)) * (Math.min(sy + 1, sy1) - Math.max(sy, sy0));
      if (part <= 0) continue;
      const o = (sy * img.w + sx) * 4; area += part;
      if (!img.px[o + 3]) continue;
      cover += part; r += img.px[o] * part; g += img.px[o + 1] * part; b += img.px[o + 2] * part; covered.push(o);
    }
    if (cover < 0.5 * area) continue;
    r /= cover; g /= cover; b /= cover;
    let best = covered[0], nearest = Infinity;
    for (const o of covered) {
      const d = (img.px[o] - r) ** 2 + (img.px[o + 1] - g) ** 2 + (img.px[o + 2] - b) ** 2;
      if (d < nearest) { nearest = d; best = o; }
    }
    const t = ((dy + y) * size + dx + x) * 4;
    out[t] = img.px[best]; out[t + 1] = img.px[best + 1]; out[t + 2] = img.px[best + 2]; out[t + 3] = 255;
  }
  return out;
}

// A one-pixel ink line around the silhouette, so a building's shaded side stays clear of a dark tile.
function outline(px, size) {
  const out = Uint8ClampedArray.from(px);
  for (let y = 0; y < size; y++) for (let x = 0; x < size; x++) {
    if (px[(y * size + x) * 4 + 3]) continue;
    const touches = [[1, 0], [-1, 0], [0, 1], [0, -1]].some(([u, v]) => {
      const xx = x + u, yy = y + v;
      return xx >= 0 && yy >= 0 && xx < size && yy < size && px[(yy * size + xx) * 4 + 3];
    });
    if (touches) { const o = (y * size + x) * 4; out[o] = INK[0]; out[o + 1] = INK[1]; out[o + 2] = INK[2]; out[o + 3] = 255; }
  }
  return out;
}

function icon(map, id) {
  return Buffer.from(outline(fit(cutOut(map, id), ICON), ICON).buffer);
}

// The property in its street at one time of day: the street around it a little darker and the
// sides fading into the card, so the eye lands on the listing.
function listing(map, id, hour) {
  const p = map.man.places[id], frame = lotFrame(map, id), L = M.lightAt(hour);
  const left = Math.round((p.box[0] + p.box[2]) / 2) - LISTING_W / 2, top = p.box[1] - HEADROOM;
  const px = Buffer.alloc(LISTING_W * LISTING_H * 3);
  for (let y = 0; y < LISTING_H; y++) for (let x = 0; x < LISTING_W; x++) {
    const q = map.at(left + x, top + y, L), o = (y * LISTING_W + x) * 3;
    let keep = onLot(q, p, frame) ? 1 : STREET;
    const edge = Math.min(x, LISTING_W - 1 - x) / EDGE;
    if (edge < 1) keep *= 0.35 + 0.65 * edge * edge * (3 - 2 * edge);
    px[o] = Math.round(q.r * keep + BACK[0] * (1 - keep));
    px[o + 1] = Math.round(q.g * keep + BACK[1] * (1 - keep));
    px[o + 2] = Math.round(q.b * keep + BACK[2] * (1 - keep));
  }
  return px;
}

// Places Real Estate lists: the places of the properties for sale. Vehicles are sold on a lot.
function listedPlaces() {
  const jobs = path.join(ROOT, 'data', 'jobs'), out = new Set();
  for (const name of fs.readdirSync(jobs)) {
    const text = fs.readFileSync(path.join(jobs, name), 'utf8');
    if (!text.includes('acquire_job.gd')) continue;
    const place = /^place = "([^"]+)"/m.exec(text), asset = /path="res:\/\/(data\/assets\/[^"]+\.tres)"/.exec(text);
    if (!place || !asset) continue;
    if (/^kind = 2$/m.test(fs.readFileSync(path.join(ROOT, asset[1]), 'utf8'))) continue;
    out.add(place[1]);
  }
  return [...out].sort();
}

// Writes every picture into out (a folder laid out like assets/pixel). Returns their paths.
function pictures(iso, out) {
  const map = new BakedMap(iso), written = [];
  const save = (file, w, h, ch, px) => { const f = path.join(out, file); writePng(f, w, h, ch, px); written.push(file); };
  for (const id of Object.keys(map.man.places).sort()) save(`map_places/${id}.png`, ICON, ICON, 4, icon(map, id));
  for (const id of listedPlaces()) {
    if (!map.man.places[id]) throw new Error(`Real Estate lists ${id}, which has no building on the map`);
    for (const [time, hour] of TIMES) save(`listings/${id}_${time}.png`, LISTING_W, LISTING_H, 3, listing(map, id, hour));
  }
  return written;
}

module.exports = { pictures, BakedMap, TIMES };

if (require.main === module) {
  const written = pictures(path.join(ROOT, 'assets', 'iso'), path.join(ROOT, 'assets', 'pixel'));
  console.log(`Wrote ${written.length} place pictures to assets/pixel`);
}
