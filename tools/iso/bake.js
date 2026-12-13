#!/usr/bin/env node
// Bakes the isometric city for the game.
//   godot --headless --script res://tools/export_city.gd   (writes build/city.json)
//   node tools/iso/bake.js [--out assets/iso] [--region x,y,w,h --preview out.png --hour 22.5]
//   node tools/iso/bake.js --portraits     (bakes the small Maps drawer illustrations)
//
// Each 256 px chunk is one 512 px PNG holding four RGBA layers, one per quadrant:
//   A (top left)     albedo with contact shadow folded in;  alpha = 255 - place index
//   B (top right)    light colour (emissive, glow or water reflection); alpha = 255 - (kind << 4 | normal code)
//   C (bottom left)  sun light at three sun heights (day, golden hour, dusk); alpha = 255 - (lamp << 3 | shop)
//   D (bottom right) light key, depth;  alpha = 255
// The game's shader relights these by the clock (game/world/iso_city.gdshader).
// Zoomed out, pre-lit overviews at a half and a quarter of the size are used instead,
// one quadrant per time of day, shaded by the same rules as the shader (shade() below).
'use strict';
const fs = require('fs'), path = require('path'), zlib = require('zlib');
const ROOT = path.resolve(__dirname, '..', '..');
const FILES = ['core.js', 'kit.js', 'sets.js', 'heroes.js', 'city.js', 'exports.js'];
const M = new Function('module', FILES.map(f => fs.readFileSync(path.join(__dirname, f), 'utf8')).join('\n') + '\nreturn module.exports;')({ exports: {} });

const CS = 256, REGION = 1024, MARGIN = 80;
const KEYS = [12.5, 17.8, 19.4, 22.5];           // the overviews' times of day
const SKY = [0, 0.1, 0.3];                        // how much of the low sun's colour still water reflects, per sun height
const SUNS = [12.5, 18.0, 19.3];                  // the three baked sun heights
const NORMALS = [[0, 0, 1], [1, 0, 0], [0, 1, 0], [0.7071, 0.7071, 0], [0.447, 0, 0.894], [0, 0.447, 0.894], [-0.447, 0, 0.894], [0, -0.447, 0.894], [0.5, 0.5, 0.71]];

// ---- PNG ----
const CRC = (() => { const t = new Uint32Array(256); for (let n = 0; n < 256; n++) { let c = n; for (let k = 0; k < 8; k++) c = c & 1 ? 0xedb88320 ^ (c >>> 1) : c >>> 1; t[n] = c >>> 0; } return t; })();
function crc32(b) { let c = 0xffffffff; for (let i = 0; i < b.length; i++) c = CRC[(c ^ b[i]) & 255] ^ (c >>> 8); return (c ^ 0xffffffff) >>> 0; }
function chunk(type, data) { const len = Buffer.alloc(4); len.writeUInt32BE(data.length); const td = Buffer.concat([Buffer.from(type), data]); const crc = Buffer.alloc(4); crc.writeUInt32BE(crc32(td)); return Buffer.concat([len, td, crc]); }
function writePng(file, w, h, ch, px) {
  const stride = w * ch, raw = Buffer.alloc((stride + 1) * h), prev = Buffer.alloc(stride);
  for (let y = 0; y < h; y++) {
    const row = px.subarray(y * stride, (y + 1) * stride), o = y * (stride + 1);
    let sNone = 0, sSub = 0, sUp = 0;
    for (let i = 0; i < stride; i++) { const v = row[i], a = i >= ch ? row[i - ch] : 0; sNone += v < 128 ? v : 256 - v; const s = (v - a) & 255; sSub += s < 128 ? s : 256 - s; const u = (v - prev[i]) & 255; sUp += u < 128 ? u : 256 - u; }
    const f = sSub <= sNone && sSub <= sUp ? 1 : (sUp <= sNone ? 2 : 0); raw[o] = f;
    for (let i = 0; i < stride; i++) { const v = row[i]; raw[o + 1 + i] = f === 0 ? v : f === 1 ? (v - (i >= ch ? row[i - ch] : 0)) & 255 : (v - prev[i]) & 255; }
    prev.set(row);
  }
  const ih = Buffer.alloc(13); ih.writeUInt32BE(w, 0); ih.writeUInt32BE(h, 4); ih[8] = 8; ih[9] = ch === 4 ? 6 : ch === 3 ? 2 : 0;
  fs.mkdirSync(path.dirname(file), { recursive: true });
  fs.writeFileSync(file, Buffer.concat([Buffer.from([137, 80, 78, 71, 13, 10, 26, 10]), chunk('IHDR', ih), chunk('IDAT', zlib.deflateSync(raw, { level: 9, memLevel: 9 })), chunk('IEND', Buffer.alloc(0))]));
}

// Godot's import settings for every baked picture: kept exact (lossless, no mipmaps) and with
// fix_alpha_border off, because the alpha channels hold codes rather than coverage.
const IMPORT = ['[remap]', '', 'importer="texture"', 'type="CompressedTexture2D"', '', '[params]', '',
  'compress/mode=0', 'compress/high_quality=false', 'compress/lossy_quality=0.7', 'compress/uastc_level=0', 'compress/rdo_quality_loss=0.0',
  'compress/hdr_compression=1', 'compress/normal_map=0', 'compress/channel_pack=0', 'mipmaps/generate=false', 'mipmaps/limit=-1',
  'roughness/mode=0', 'roughness/src_normal=""', 'process/channel_remap/red=0', 'process/channel_remap/green=1', 'process/channel_remap/blue=2',
  'process/channel_remap/alpha=3', 'process/fix_alpha_border=false', 'process/premult_alpha=false', 'process/normal_map_invert_y=false',
  'process/hdr_as_srgb=false', 'process/hdr_clamp_exposure=false', 'process/size_limit=0', 'detect_3d/compress_to=0', ''].join('\n');
const written = new Set();
function savePicture(file, w, h, ch, px) {
  writePng(file, w, h, ch, px); written.add(path.resolve(file));
  if (!fs.existsSync(file + '.import')) fs.writeFileSync(file + '.import', IMPORT);
}
// Pictures from an earlier bake that this one did not write, with their import files.
function removeStale(dir) {
  if (!fs.existsSync(dir)) return 0; let n = 0;
  for (const name of fs.readdirSync(dir)) {
    const f = path.join(dir, name);
    if (fs.statSync(f).isDirectory()) { n += removeStale(f); continue; }
    if (name.endsWith('.png') && !written.has(path.resolve(f))) { fs.unlinkSync(f); if (fs.existsSync(f + '.import')) fs.unlinkSync(f + '.import'); n++; }
  }
  return n;
}

function ncode(nx, ny, nz) {
  if (nz > 0.99) return 0; if (nx > 0.99) return 1; if (ny > 0.99) return 2;
  if (nz < 0.05 && nx > 0.6 && ny > 0.6) return 3; if (Math.abs(nx - 0.5) < 0.02 && Math.abs(ny - 0.5) < 0.02) return 8;
  if (nx > 0.15) return 4; if (ny > 0.15) return 5; if (nx < -0.15) return 6; if (ny < -0.15) return 7; return 0;
}
// The shader's sun blend: how much of each baked sun height applies at an elevation.
function sunWeights(el) {
  if (el >= 52) return [1, 0, 0]; if (el >= 17) { const t = (el - 17) / 35; return [t, 1 - t, 0]; }
  if (el >= 4) { const t = (el - 4) / 13; return [0, t, 1 - t]; } return [0, 0, 1];
}
// The shader's lighting of one encoded pixel. t is the animation clock.
function shade(a, b, c, d, L, t, out, o) {
  const nc = (255 - b[3]) & 15, kind = (255 - b[3]) >> 4, n = NORMALS[nc] || NORMALS[0];
  const nz = n[2], md = Math.max(0, n[0] * L.M[0] + n[1] * L.M[1] + n[2] * L.M[2]);
  const ls = 255 - c[3], lamp = (ls >> 3) / 7, shop = (ls & 7) / 7, w = sunWeights(L.el);
  const sun = (w[0] * c[0] + w[1] * c[1] + w[2] * c[2]) / 255 * L.sunI, key = (d[0] + 0.5) / 256;
  const amb = L.ambI * (0.7 + 0.3 * nz);
  let f = 0;
  if (kind >= 1 && kind <= 13) f = M.eI(kind, key, t, L); else if (kind === 14) f = L.lamp * 0.7; else if (kind === 15) f = L.neon;
  // still water picks up the low sun's colour from the sky at golden hour and dusk
  const sky = kind === 14 ? L.sunI * (w[1] * SKY[1] + w[2] * SKY[2]) : 0;
  for (let k = 0; k < 3; k++) {
    const light = L.amb[k] / 255 * amb + L.moonC[k] / 255 * L.moon * md + L.lampC[k] / 255 * L.lamp * lamp + L.shopC[k] / 255 * L.shop * shop + L.sun[k] / 255 * sun;
    out[o + k] = Math.min(255, a[k] * light + b[k] * f + L.sun[k] * sky);
  }
}

function bake(opt) {
  const city = JSON.parse(fs.readFileSync(path.join(ROOT, 'build', 'city.json'), 'utf8'));
  const t0 = Date.now(), sc = M.buildCity(city, opt), Ls = SUNS.map(M.lightAt), Lnight = M.lightAt(22.5), Lk = KEYS.map(M.lightAt);
  sc.heights();
  const placeIndex = {}, places = {};
  (city.places || []).forEach((p, i) => {
    const b = sc.anchors[p.id]; if (!b) return; placeIndex[b.oid] = i + 1;
    const top = b.top || 0, cx = (b.x0 + b.x1) / 2, cy = (b.y0 + b.y1) / 2, s = sc.screen(cx, cy, top);
    // the view pixels its parts and sprites can cover, for the selection outline
    const box = [1e9, 1e9, -1e9, -1e9], grow = (x, y) => { box[0] = Math.min(box[0], x); box[1] = Math.min(box[1], y); box[2] = Math.max(box[2], x); box[3] = Math.max(box[3], y); };
    for (const pt of sc.parts) if (pt.oid === b.oid) for (let k = 0; k < 8; k++) { const q = sc.screen(k & 1 ? pt.bb[3] : pt.bb[0], k & 2 ? pt.bb[4] : pt.bb[1], k & 4 ? pt.bb[5] : pt.bb[2]); grow(q[0], q[1]); }
    for (const sp of sc.sprites) if (sp.oid === b.oid) { const q = sc.screen(sp.X, sp.Y, sp.Z || 0); grow(q[0] - sp.sp.ax, q[1] - sp.sp.ay); grow(q[0] - sp.sp.ax + sp.sp.w, q[1] - sp.sp.ay + sp.sp.h); }
    places[p.id] = { index: i + 1, world: [cx, cy], top: Math.round(top), screen: [Math.round(s[0]), Math.round(s[1])], rect: [b.x0, b.y0, b.x1, b.y1], box: box.map(Math.round) };
  });
  // palm canopies shade the ground, and every building shades what lies away from the sun
  const blobs = Ls.map(L => M.Renderer.prototype.blobMask.call({ sc: sc }, L));
  const shadows = Ls.map(L => shadowHeights(sc, L.S));
  const cols = Math.ceil(sc.SW / CS), rows = Math.ceil(sc.SH / CS), keep = new Uint8Array(cols * rows);
  // the overviews cover the whole grid of chunks, past the picture's edge, so their tiles are whole
  const W1 = cols * CS / 2, W2 = cols * CS / 4, H1 = rows * CS / 2, H2 = rows * CS / 4;
  const lod1 = KEYS.map(() => new Uint16Array(W1 * H1 * 3)), lod2 = KEYS.map(() => new Uint16Array(W2 * H2 * 3));
  const region = opt.region || [0, 0, sc.SW, sc.SH], outDir = opt.out;
  const palms = sc.palms.map(p => ({ sp: M.palmSprite(p.h, p.lean, 0, p.seed), X: p.X, Y: p.Y, Z: 0 }));
  const allSprites = sc.sprites.concat(palms);
  const preview = opt.preview ? new Uint8ClampedArray(region[2] * region[3] * 3) : null, Lp = opt.preview ? M.lightAt(opt.hour) : null;
  let count = 0;
  for (let ry = Math.floor(region[1] / REGION) * REGION; ry < region[1] + region[3]; ry += REGION) for (let rx = Math.floor(region[0] / REGION) * REGION; rx < region[0] + region[2]; rx += REGION) {
    const vx = rx - MARGIN, vy = ry - MARGIN, rw = REGION + 2 * MARGIN, rh = REGION + 2 * MARGIN;
    const R = new M.Raster(sc, vx, vy, rw, rh);
    R.ground();
    for (const p of sc.parts) { const bb = p.bb; const sx0 = bb[0] - bb[4] + sc.OX, sx1 = bb[3] - bb[1] + sc.OX, sy0 = (bb[0] + bb[1]) / 2 - bb[5] + sc.OY, sy1 = (bb[3] + bb[4]) / 2 - bb[2] + sc.OY; if (sx1 < vx || sx0 > vx + rw || sy1 < vy || sy0 > vy + rh) continue; R.part(p); }
    for (const s of allSprites) { const sx = s.X - s.Y + sc.OX, sy = (s.X + s.Y) / 2 - (s.Z || 0) + sc.OY; if (sx < vx - 40 || sx > vx + rw + 40 || sy < vy - 10 || sy > vy + rh + 60) continue; R.sprite(s.sp, s.X, s.Y, s.Z || 0, s.oid || 0, s.key || 0); }
    const N = rw * rh, E = new Float32Array(N * 3), G = new Float32Array(N * 3);
    // night light, for glow and reflections
    for (let i = 0; i < N; i++) if (R.ek[i]) { const f = M.eI(R.ek[i], R.key[i], 0, Lnight); if (f > 0.01) for (let k = 0; k < 3; k++) E[i * 3 + k] = R.emi[i * 3 + k] * f; }
    for (let i = 0; i < N; i++) {
      if (!R.ek[i] || R.ek[i] === 12 || (E[i * 3] + E[i * 3 + 1] + E[i * 3 + 2]) < 1) continue;
      const soft = R.ek[i] === 1 || R.ek[i] === 7 || R.ek[i] === 13, s1 = soft ? 0.2 : 0.34, s2 = soft ? 0 : 0.12, px = i % rw, py = (i / rw) | 0;
      for (let dy = -2; dy <= 2; dy++) for (let dx = -2; dx <= 2; dx++) {
        const dd = Math.abs(dx) + Math.abs(dy); if (!dd || dd > 2) continue; const f = dd === 1 ? s1 : s2; if (!f) continue;
        const x = px + dx, y = py + dy; if (x < 0 || y < 0 || x >= rw || y >= rh) continue; const q = (y * rw + x) * 3;
        for (let k = 0; k < 3; k++) if (G[q + k] < E[i * 3 + k] * f) G[q + k] = E[i * 3 + k] * f;
      }
    }
    // encode the inner region
    const layer = [0, 1, 2, 3].map(() => new Uint8ClampedArray(4)), lit = new Uint8ClampedArray(3);
    const rcols = REGION / CS;
    for (let cy = 0; cy < rcols; cy++) for (let cx = 0; cx < rcols; cx++) {
      const gx = rx / CS + cx, gy = ry / CS + cy; if (gx >= cols || gy >= rows) continue;
      const png = Buffer.alloc(CS * 2 * CS * 2 * 4); let interesting = false;
      for (let y = 0; y < CS; y++) for (let x = 0; x < CS; x++) {
        const lx = MARGIN + cx * CS + x, ly = MARGIN + cy * CS + y, i = ly * rw + lx, X = R.wx[i], Y = R.wy[i], Z = R.wz[i];
        const nx = R.nx[i], ny = R.ny[i], nz = R.nz[i], water = !!(R.fl[i] & M.WATER), xi = X | 0, yi = Y | 0, inb = xi >= 0 && yi >= 0 && xi < sc.W && yi < sc.H, ci = yi * sc.W + xi;
        const ao = (inb && Z < 1.5 && nz > 0.5) ? sc.ao[ci] : (Z < 2 && nz < 0.5 ? 0.86 : 1);
        const A = layer[0], B = layer[1], Cc = layer[2], D = layer[3];
        for (let k = 0; k < 3; k++) A[k] = Math.round(R.alb[i * 3 + k] * ao);
        A[3] = 255 - (placeIndex[R.oid[i]] || 0);
        let kind = R.ek[i], er = R.emi[i * 3], eg = R.emi[i * 3 + 1], eb = R.emi[i * 3 + 2];
        if (water) {
          kind = 14; er = eg = eb = 0;
          const px = lx, py = ly; let y0 = -1; for (let yy = py - 1; yy >= 0 && py - yy < MARGIN; yy--) if (!(R.fl[yy * rw + px] & M.WATER)) { y0 = yy; break; }
          if (y0 >= 0) { const src = (y0 - (py - y0) + 1); if (src >= 0) { const s3 = (src * rw + px) * 3, fall = Math.max(0, 1 - (py - y0) / 64); er = Math.min(255, (E[s3] * 0.7 + G[s3] * 0.4) * fall); eg = Math.min(255, (E[s3 + 1] * 0.7 + G[s3 + 1] * 0.4) * fall); eb = Math.min(255, (E[s3 + 2] * 0.7 + G[s3 + 2] * 0.4) * fall); } }
        } else if (!kind && (G[i * 3] + G[i * 3 + 1] + G[i * 3 + 2]) > 3) { kind = 15; er = G[i * 3]; eg = G[i * 3 + 1]; eb = G[i * 3 + 2]; }
        B[0] = Math.round(er); B[1] = Math.round(eg); B[2] = Math.round(eb); B[3] = 255 - ((kind << 4) | ncode(nx, ny, nz));
        for (let k = 0; k < 3; k++) {
          const L = Ls[k], S = L.S, ndl = Math.max(0, nx * S[0] + ny * S[1] + nz * S[2]);
          let sh = 0;
          if (ndl > 0) { const qx = Math.floor(X + nx * 1.5), qy = Math.floor(Y + ny * 1.5); if (qx >= 0 && qy >= 0 && qx < sc.W && qy < sc.H && Z < shadows[k][qy * sc.W + qx] - 0.5) sh = 1; if (!sh && inb && Z < 1 && blobs[k][ci]) sh = 0.85; }
          Cc[k] = Math.round(ndl * (1 - sh) * 255);
        }
        let lamp = 0, shop = 0;
        if (inb && Z < 16) { const hat = Math.max(0, 1 - Z / 16) * (nz > 0.5 ? 1 : 0.75); lamp = M.band(sc.lampMap[ci]) * hat; shop = M.band(sc.shopMap[ci]) * hat; }
        if (water) { lamp *= 0.35; shop *= 0.35; }
        Cc[3] = 255 - ((Math.round(lamp * 7) << 3) | Math.round(shop * 7));
        D[0] = Math.min(255, Math.floor(R.key[i] * 256)); D[1] = Math.max(0, Math.min(255, Math.round((Z + 2) * 2))); D[2] = 0; D[3] = 255;
        if (!water || A[0] !== M.P.water[0] || A[1] !== M.P.water[1] || A[2] !== M.P.water[2] || er + eg + eb > 0) interesting = true;
        for (let q = 0; q < 4; q++) { const o = (((q >> 1) * CS + y) * CS * 2 + (q & 1) * CS + x) * 4; png[o] = layer[q][0]; png[o + 1] = layer[q][1]; png[o + 2] = layer[q][2]; png[o + 3] = layer[q][3]; }
        const sx = rx + cx * CS + x, sy = ry + cy * CS + y;
        for (let kk = 0; kk < KEYS.length; kk++) { shade(A, B, Cc, D, Lk[kk], 0, lit, 0); const o1 = ((sy >> 1) * W1 + (sx >> 1)) * 3, o2 = ((sy >> 2) * W2 + (sx >> 2)) * 3; for (let k = 0; k < 3; k++) { lod1[kk][o1 + k] += lit[k]; lod2[kk][o2 + k] += lit[k]; } }
        if (preview && sx >= region[0] && sy >= region[1] && sx < region[0] + region[2] && sy < region[1] + region[3]) { shade(A, B, Cc, D, Lp, 0, lit, 0); const o = ((sy - region[1]) * region[2] + (sx - region[0])) * 3; preview[o] = lit[0]; preview[o + 1] = lit[1]; preview[o + 2] = lit[2]; }
      }
      if (interesting) { keep[gy * cols + gx] = 1; if (outDir) { savePicture(path.join(outDir, 'l0', `${gx}_${gy}.png`), CS * 2, CS * 2, 4, png); count++; } }
    }
    process.stdout.write(`\rregion ${rx},${ry} chunks ${count} ${((Date.now() - t0) / 1000).toFixed(1)}s   `);
  }
  process.stdout.write('\n');
  if (preview) writePng(opt.preview, region[2], region[3], 3, Buffer.from(preview.buffer));
  if (!outDir) return;
  // overviews: average 2 x 2 and 4 x 4 blocks, one quadrant per time of day
  const lists = { l0: [], l1: [], l2: [] };
  for (let gy = 0; gy < rows; gy++) for (let gx = 0; gx < cols; gx++) if (keep[gy * cols + gx]) lists.l0.push([gx, gy]);
  for (const [name, buf, Wl, Hl, f] of [['l1', lod1, W1, H1, 2], ['l2', lod2, W2, H2, 4]]) {
    const lc = Math.ceil(Wl / CS), lr = Math.ceil(Hl / CS);
    for (let gy = 0; gy < lr; gy++) for (let gx = 0; gx < lc; gx++) {
      let any = false; for (let y = gy * f; y < Math.min(rows, (gy + 1) * f); y++) for (let x = gx * f; x < Math.min(cols, (gx + 1) * f); x++) if (keep[y * cols + x]) any = true;
      if (!any) continue;
      const png = Buffer.alloc(CS * 2 * CS * 2 * 3);
      for (let q = 0; q < 4; q++) for (let y = 0; y < CS; y++) for (let x = 0; x < CS; x++) {
        const sx = gx * CS + x, sy = gy * CS + y, o = (((q >> 1) * CS + y) * CS * 2 + (q & 1) * CS + x) * 3;
        if (sx >= Wl || sy >= Hl) continue; const s = (sy * Wl + sx) * 3, dv = f * f; png[o] = Math.round(buf[q][s] / dv); png[o + 1] = Math.round(buf[q][s + 1] / dv); png[o + 2] = Math.round(buf[q][s + 2] / dv);
      }
      savePicture(path.join(outDir, name, `${gx}_${gy}.png`), CS * 2, CS * 2, 3, png); lists[name].push([gx, gy]);
    }
  }
  const water = M.P.water, Lw = KEYS.map(k => { const tmp = new Uint8ClampedArray(3); shade([water[0], water[1], water[2], 255], [0, 0, 0, 255 - (14 << 4)], [Math.round(M.lightAt(12.5).S[2] * 255), Math.round(M.lightAt(18).S[2] * 255), Math.round(M.lightAt(19.3).S[2] * 255), 255], [0, 4, 0, 255], M.lightAt(k), 0, tmp, 0); return Array.from(tmp); });
  // which neighbourhood each 4 x 4 world cell belongs to (index + 1, 0 for none), for the veil over locked ones
  const DC = 4, DW = Math.ceil(sc.W / DC), DH = Math.ceil(sc.H / DC), dpx = Buffer.alloc(DW * DH);
  for (let y = 0; y < DH; y++) for (let x = 0; x < DW; x++) { const wx = Math.min(sc.W - 1, x * DC + 2), wy = Math.min(sc.H - 1, y * DC + 2), d = sc.dmap[wy * sc.W + wx]; dpx[y * DW + x] = d === 255 ? 0 : d + 1; }
  savePicture(path.join(outDir, 'districts.png'), DW, DH, 1, dpx);
  const beacons = (sc.beacons || []).map(b => sc.screen(b[0], b[1], b[2]).map(Math.round));
  const movers = bakeMovers(outDir);
  const manifest = { version: 1, S: M.S, T: M.T, W: sc.W, H: sc.H, OX: sc.OX, OY: sc.OY, SW: sc.SW, SH: sc.SH, chunk: CS, keys: KEYS, suns: SUNS.map(h => Math.round(M.lightAt(h).el)),
    water: Array.from(water), water_lit: Lw, sun_z: SUNS.map(h => Math.round(M.lightAt(h).S[2] * 255)), places: places, beacons: beacons, movers: movers, districts: { cell: DC, size: [DW, DH] }, lod0: lists.l0, lod1: lists.l1, lod2: lists.l2, normals: NORMALS, LK: M.LK };
  fs.writeFileSync(path.join(outDir, 'iso.json'), JSON.stringify(manifest));
  const stale = removeStale(outDir); if (stale) console.log(`removed ${stale} pictures from an earlier bake`);
  console.log(`baked ${lists.l0.length} chunks, ${lists.l1.length} half, ${lists.l2.length} quarter in ${((Date.now() - t0) / 1000).toFixed(1)}s`);
  if (sc.warnings) console.log('warnings:', sc.warnings.join('; '));
}
// ---- things that move: cars, vans and boats, drawn by the game over the chunks ----
// One sprite per kind, colour and heading (E, W, S, N on the map), cell by cell in one picture.
// Each pixel holds its colour and, in alpha, (face << 6) | (1 + height code), where face is
// 0 top, 1 facing +X, 2 facing +Y, 3 a light, and the height code is (Z + 2) * 2 as in the
// chunks, so the game can hide them behind whatever stands nearer and light them the same way.
const MOVER_CELL = [24, 20], MOVER_ANCHOR = [12, 13], WALKER_CELL = [4, 7];
const SHIRTS = ['#ff6f91', '#f6f1e6', '#4fc3cf', '#f2c14e', '#7fe08a', '#b48cff'], SKINS = ['#e8b48a', '#a8724c', '#f2cfae', '#6e4a33'];
const CAR_COLS = ['#c94d4d', '#e8e1d2', '#4d78c9', '#3f9c7a', '#f2c14e', '#2f2c3a', '#ff8fb3', '#5fc2c9'], VAN_COLS = ['#f2f0ea', '#e8574a'];
const HEADINGS = [['E', 'X', 1], ['W', 'X', -1], ['S', 'Y', 1], ['N', 'Y', -1]];
function boatParts(X, Y, axis, dir, yacht) {
  const L = yacht ? 20 : 14, Wd = yacht ? 7 : 6, along = axis === 'X', out = [];
  const box = (a0, a1, b0, b1, z0, z1, mat) => out.push(along ? M.boxP(X + a0, Y + b0, z0, X + a1, Y + b1, z1, mat) : M.boxP(X + b0, Y + a0, z0, X + b1, Y + a1, z1, mat));
  const hull = (o, fc, u, v) => { M.setA(o, fc && fc.f === 'T' ? M.C('#d9d2c4') : M.C(yacht ? '#f6f3ec' : '#f2f0ea')); if (fc && fc.f !== 'T' && Math.floor(v) === 0) M.setA(o, M.C(yacht ? '#1d3f6e' : '#2b4a7a')); };
  box(-L / 2, L / 2, -Wd / 2, Wd / 2, -M.WD, 0.5, hull);
  const c0 = dir > 0 ? -L / 2 + 2 : 0, c1 = dir > 0 ? 0 : L / 2 - 2;
  box(c0, c1, -Wd / 2 + 1, Wd / 2 - 1, 0.5, yacht ? 3 : 2.5, M.cabinMat(M.C('#f6f1e6')));
  if (yacht) box(c0 + 2 * dir, c1 - 1 * dir, -Wd / 2 + 2, Wd / 2 - 2, 3, 5, M.cabinMat(M.C('#f6f1e6')));
  const lt = dir > 0 ? -L / 2 : L / 2 - 1;
  box(lt, lt + 1, -0.5, 0.5, 0.5, 1.5, M.flat(M.C('#f6f1e6'), 6, M.C('#ffeccc'), 0));
  return out;
}
function bakeMovers(outDir) {
  const sc = new M.Scene(4, 4, 'movers'), X = 32, Y = 32, sprites = [];
  for (const [h, axis, dir] of HEADINGS) {
    CAR_COLS.forEach((c, i) => sprites.push([`car${i}_${h}`, M.carParts(X, Y, axis, dir, M.C(c))]));
    VAN_COLS.forEach((c, i) => sprites.push([`van${i}_${h}`, M.carParts(X, Y, axis, dir, M.C(c), { van: true })]));
    sprites.push([`boat_${h}`, boatParts(X, Y, axis, dir, false)]);
    sprites.push([`yacht_${h}`, boatParts(X, Y, axis, dir, true)]);
  }
  const cols = 8, rows = Math.ceil(sprites.length / cols), [cw, ch] = MOVER_CELL, W = cols * cw, walkers = SHIRTS.length * SKINS.length * 2;
  const H = rows * ch + Math.ceil(walkers * WALKER_CELL[0] / W) * WALKER_CELL[1], png = Buffer.alloc(W * H * 4), names = {};
  const ax = X - Y + sc.OX, ay = (X + Y) / 2 + sc.OY;
  sprites.forEach(([name, parts], k) => {
    const vx = ax - MOVER_ANCHOR[0], vy = ay - MOVER_ANCHOR[1], R = new M.Raster(sc, vx, vy, cw, ch);
    for (const p of parts) R.part(p);
    const ox = (k % cols) * cw, oy = Math.floor(k / cols) * ch;
    for (let y = 0; y < ch; y++) for (let x = 0; x < cw; x++) {
      const i = y * cw + x; if (R.s[i] < -1e8) continue;
      const light = R.ek[i] === 6, face = light ? 3 : R.nz[i] > 0.5 ? 0 : R.nx[i] > 0.5 ? 1 : R.ny[i] > 0.5 ? 2 : 0;
      const zc = Math.max(1, Math.min(63, 1 + Math.round((R.wz[i] + 2) * 2))), o = ((oy + y) * W + ox + x) * 4;
      for (let k = 0; k < 3; k++) png[o + k] = Math.max(0, Math.min(255, Math.round(light ? R.emi[i * 3 + k] : R.alb[i * 3 + k])));
      png[o + 3] = (face << 6) | zc;
    }
    names[name] = [ox, oy, cw, ch, MOVER_ANCHOR[0], MOVER_ANCHOR[1]];
  });
  // people on the pavements: a shirt, a skin tone and two steps each, one pixel per pixel
  let n = 0;
  SHIRTS.forEach((shirt, si) => SKINS.forEach((skin, ki) => [0, 1].forEach(frame => {
    const sp = M.walkerSprite(M.C(shirt), frame, M.C(skin)), per = Math.floor(W / WALKER_CELL[0]);
    const ox = (n % per) * WALKER_CELL[0], oy = rows * ch + Math.floor(n / per) * WALKER_CELL[1]; n++;
    for (let y = 0; y < sp.h; y++) for (let x = 0; x < sp.w; x++) {
      const i = y * sp.w + x; if (!sp.c[i * 4 + 3]) continue;
      const o = ((oy + y) * W + ox + x) * 4, zc = Math.max(1, Math.min(63, 1 + Math.round((sp.ay - y + 2) * 2)));
      png[o] = sp.c[i * 4]; png[o + 1] = sp.c[i * 4 + 1]; png[o + 2] = sp.c[i * 4 + 2]; png[o + 3] = zc;
    }
    names[`walker${si}_${ki}_${frame}`] = [ox, oy, sp.w, sp.h, sp.ax, sp.ay];
  })));
  savePicture(path.join(outDir, 'movers.png'), W, H, 4, png);
  return { sprites: names, cars: CAR_COLS.length, vans: VAN_COLS.length, shirts: SHIRTS.length, skins: SKINS.length };
}

// Height of the shadow over each world cell for one sun: a running maximum swept along
// the sun's direction, so every pixel needs one lookup instead of a ray march.
function shadowHeights(sc, S) {
  const W = sc.W, H = sc.H, hm = sc.hmap, len = Math.hypot(S[0], S[1]), dx = S[0] / len, dy = S[1] / len, tanel = S[2] / len;
  const ux = -dx, uy = -dy, vx = -dy, vy = dx;
  const cs = [[0, 0], [W, 0], [0, H], [W, H]].map(([x, y]) => [x * ux + y * uy, x * vx + y * vy]);
  const u0 = Math.floor(Math.min(...cs.map(c => c[0]))) - 1, u1 = Math.ceil(Math.max(...cs.map(c => c[0]))) + 1, v0 = Math.floor(Math.min(...cs.map(c => c[1]))) - 1, v1 = Math.ceil(Math.max(...cs.map(c => c[1]))) + 1;
  const NU = u1 - u0, NV = v1 - v0, rot = new Float32Array(NU * NV);
  for (let iv = 0; iv < NV; iv++) {
    const v = v0 + iv + 0.5; let run = -1e9;
    for (let iu = 0; iu < NU; iu++) {
      const u = u0 + iu + 0.5, x = Math.floor(u * ux + v * vx), y = Math.floor(u * uy + v * vy), h = (x >= 0 && y >= 0 && x < W && y < H) ? hm[y * W + x] : -2;
      rot[iv * NU + iu] = run; run = Math.max(run, h) - tanel;
    }
  }
  const out = new Float32Array(W * H);
  for (let y = 0; y < H; y++) for (let x = 0; x < W; x++) { const X = x + 0.5, Y = y + 0.5, iu = Math.floor(X * ux + Y * uy - u0), iv = Math.floor(X * vx + Y * vy - v0); out[y * W + x] = rot[iv * NU + iu]; }
  return out;
}
module.exports = { bake, shade, NORMALS, sunWeights, shadowHeights };

function bakePortraits(outDir) {
  const { places } = JSON.parse(fs.readFileSync(path.join(ROOT, 'build/city.json'), 'utf8'));
  const size = 24, margin = 32;
  for (const place of places) {
    const spec = M.heroSpec(place);
    const sc = new M.Scene((spec.w + 2 * margin) / M.T, (spec.d + 2 * margin) / M.T, place.id);
    sc.outside = 4;
    sc.fill(0, 0, sc.W, sc.H, 4);
    const building = spec.make(sc, margin, margin, margin + spec.w, margin + spec.d, place, {});
    sc.OY = Math.ceil(building.top) + 12;
    sc.SH = Math.ceil((sc.W + sc.H) / 2 + sc.OY + 8);
    const renderer = new M.Renderer(sc, 0, 0, sc.SW, sc.SH);
    const source = new Uint8ClampedArray(sc.SW * sc.SH * 4);
    renderer.setTime(17.8);
    renderer.frame(0, source);
    const raster = renderer.R;
    // At icon scale feature the pier kiosk and the dealership's showroom.
    function inPortrait(i) {
      if (raster.oid[i] === 0) return false;
      if (place.id === 'tide_pier') return raster.wz[i] >= 3;
      if (place.id === 'sunset_motors') return raster.wx[i] >= margin + spec.w - 32 && raster.wy[i] <= margin + 35;
      return true;
    }
    let left = sc.SW, top = sc.SH, right = 0, bottom = 0;
    for (let i = 0; i < raster.N; i++) {
      if (!inPortrait(i)) continue;
      const x = i % sc.SW, y = Math.floor(i / sc.SW);
      left = Math.min(left, x); right = Math.max(right, x + 1);
      top = Math.min(top, y); bottom = Math.max(bottom, y + 1);
    }
    if (right <= left || bottom <= top) throw new Error('Empty place portrait: ' + place.id);
    const scale = (size - 2) / Math.max(right - left, bottom - top);
    const width = Math.round((right - left) * scale), height = Math.round((bottom - top) * scale);
    const dx = Math.floor((size - width) / 2), dy = Math.floor((size - height) / 2);
    const tile = Buffer.alloc(size * size * 4);
    for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
      const sx = left + Math.floor((x + 0.5) * (right - left) / width);
      const sy = top + Math.floor((y + 0.5) * (bottom - top) / height);
      const i = sy * sc.SW + sx;
      if (!inPortrait(i)) continue;
      const dst = 4 * ((dy + y) * size + dx + x);
      for (let channel = 0; channel < 3; channel++) {
        tile[dst + channel] = Math.min(255, Math.round(source[i * 4 + channel] * 1.12 + 4));
      }
      tile[dst + 3] = 255;
    }
    writePng(path.join(outDir, place.id + '.png'), size, size, 4, tile);
  }
  process.stdout.write('Baked ' + places.length + ' place portraits\n');
}

if (require.main === module) {
  const a = process.argv.slice(2), opt = { out: null };
  for (let i = 0; i < a.length; i++) {
    if (a[i] === '--out') opt.out = path.resolve(ROOT, a[++i]);
    else if (a[i] === '--region') opt.region = a[++i].split(',').map(Number);
    else if (a[i] === '--preview') opt.preview = path.resolve(a[++i]);
    else if (a[i] === '--hour') opt.hour = +a[++i];
    else if (a[i] === '--portraits') opt.portraits = true;
  }
  if (opt.preview && opt.hour === undefined) opt.hour = 22.5;
  if (opt.portraits) bakePortraits(opt.out || path.join(ROOT, 'assets/pixel/map_places'));
  else bake(opt);
}
