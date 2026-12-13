// Miami Sweet: the building kit. Gameplay places and set dressing are made by
// the same functions; a hero building only adds a sign and a story prop.

function part(planes, bb, mat, b) { return { planes: planes, bb: bb, mat: typeof mat === 'function' ? mat : flat(mat), b: b || null, oid: b ? b.oid : 0 }; }
function boxP(x0, y0, z0, x1, y1, z1, mat, b) {
  var R = { f: 'R', O: [x1, y1, z0], U: [0, -1, 0], V: [0, 0, 1], Lu: y1 - y0, Lv: z1 - z0 };
  var Lf = { f: 'L', O: [x0, y1, z0], U: [1, 0, 0], V: [0, 0, 1], Lu: x1 - x0, Lv: z1 - z0 };
  var Tp = { f: 'T', O: [x0, y0, z1], U: [1, 0, 0], V: [0, 1, 0], Lu: x1 - x0, Lv: y1 - y0 };
  return part([[1, 0, 0, x1, R], [-1, 0, 0, -x0, null], [0, 1, 0, y1, Lf], [0, -1, 0, -y0, null], [0, 0, 1, z1, Tp], [0, 0, -1, -z0, null]], [x0, y0, z0, x1, y1, z1], mat, b);
}
// A box whose nearest corner is cut at 45 degrees, for deco corner towers.
function bodyP(x0, y0, z0, x1, y1, z1, ch, mat, b) {
  var p = boxP(x0, y0, z0, x1, y1, z1, mat, b); if (!ch) return p;
  var s = Math.SQRT1_2; p.planes.push([s, s, 0, (x1 + y1 - ch) * s, { f: 'C', O: [x1 - ch, y1, z0], U: [s, -s, 0], V: [0, 0, 1], Lu: ch * Math.SQRT2, Lv: z1 - z0 }]);
  return p;
}
function hipP(x0, y0, x1, y1, ze, k, ztop, mat, b) {
  var n = Math.hypot(k, 1);
  var fR = { f: 'S', O: [x1, y1, ze], U: [0, -1, 0], V: [-1 / n, 0, k / n], Lu: y1 - y0 }, fL = { f: 'S', O: [x0, y1, ze], U: [1, 0, 0], V: [0, -1 / n, k / n], Lu: x1 - x0 };
  var fB = { f: 'S', O: [x0, y1, ze], U: [0, -1, 0], V: [1 / n, 0, k / n], Lu: y1 - y0 }, fD = { f: 'S', O: [x0, y0, ze], U: [1, 0, 0], V: [0, 1 / n, k / n], Lu: x1 - x0 };
  var pl = [[k, 0, 1, ze + k * x1, fR], [0, k, 1, ze + k * y1, fL], [-k, 0, 1, ze - k * x0, fB], [0, -k, 1, ze - k * y0, fD], [0, 0, -1, -ze, null]];
  var zt = ze + k * Math.min(x1 - x0, y1 - y0) / 2;
  if (ztop !== undefined && ztop < zt) { pl.push([0, 0, 1, ztop, { f: 'T', O: [x0, y0, ztop], U: [1, 0, 0], V: [0, 1, 0], Lu: x1 - x0, Lv: y1 - y0 }]); zt = ztop; }
  return part(pl, [x0, y0, ze, x1, y1, zt], mat, b);
}
// Gable roof with its ridge running along X.
function gableP(x0, y0, x1, y1, ze, k, mat, b) {
  var n = Math.hypot(k, 1), yc = (y0 + y1) / 2, zr = ze + k * (y1 - y0) / 2;
  var fL = { f: 'S', O: [x0, y1, ze], U: [1, 0, 0], V: [0, -1 / n, k / n], Lu: x1 - x0 }, fD = { f: 'S', O: [x0, y0, ze], U: [1, 0, 0], V: [0, 1 / n, k / n], Lu: x1 - x0 };
  var fE = { f: 'G', O: [x1, y1, ze], U: [0, -1, 0], V: [0, 0, 1], Lu: y1 - y0, Lv: zr - ze };
  return part([[0, k, 1, ze + k * y1, fL], [0, -k, 1, ze - k * y0, fD], [1, 0, 0, x1, fE], [-1, 0, 0, -x0, null], [0, 0, -1, -ze, null]], [x0, y0, ze, x1, y1, zr], mat, b);
}
// A slab that slopes down and away from a wall facing +X (awnings, tile skirts).
function shedX(xf, y0, y1, zt, depth, slope, thick, mat, b) {
  var n = Math.hypot(slope, 1);
  var top = { f: 'S', O: [xf + depth, y1, zt - slope * depth], U: [0, -1, 0], V: [-1 / n, 0, slope / n], Lu: y1 - y0, Lv: depth * n, edge: false };
  var front = { f: 'E', O: [xf + depth, y1, zt - slope * depth - thick], U: [0, -1, 0], V: [0, 0, 1], Lu: y1 - y0, Lv: thick };
  var side = { f: 'E', O: [xf, y1, 0], U: [1, 0, 0], V: [0, 0, 1], Lu: depth, Lv: thick };
  return part([[slope, 0, 1, zt + slope * xf, top], [-slope, 0, -1, -(zt - thick + slope * xf), null], [-1, 0, 0, -xf, null], [1, 0, 0, xf + depth, front], [0, -1, 0, -y0, null], [0, 1, 0, y1, side]], [xf, y0, zt - thick - slope * depth, xf + depth, y1, zt], mat, b);
}
// The same, for a wall facing +Y.
function shedY(yf, x0, x1, zt, depth, slope, thick, mat, b) {
  var n = Math.hypot(slope, 1);
  var top = { f: 'S', O: [x0, yf + depth, zt - slope * depth], U: [1, 0, 0], V: [0, -1 / n, slope / n], Lu: x1 - x0, Lv: depth * n };
  var front = { f: 'E', O: [x0, yf + depth, zt - slope * depth - thick], U: [1, 0, 0], V: [0, 0, 1], Lu: x1 - x0, Lv: thick };
  var side = { f: 'E', O: [x1, yf + depth, 0], U: [0, -1, 0], V: [0, 0, 1], Lu: depth, Lv: thick };
  return part([[0, slope, 1, zt + slope * yf, top], [0, -slope, -1, -(zt - thick + slope * yf), null], [0, -1, 0, -yf, null], [0, 1, 0, yf + depth, front], [-1, 0, 0, -x0, null], [1, 0, 0, x1, side]], [x0, yf, zt - thick - slope * depth, x1, yf + depth, zt], mat, b);
}

// ---- materials ----
function flat(c, ek, ec, key) { return function (o) { setA(o, c); if (ek) setE(o, ek, ec, key || 0); }; }
function topSide(top, side) { return function (o, fc) { setA(o, fc && fc.f === 'T' ? top : side); }; }
function glassCell(o, b, f, col, row, hgt) {
  setA(o, row === hgt - 1 ? P.glassHi : P.glass); o.fl |= GLASS;
  var k = hh(b.oid * 7 + col, f, 11); setE(o, 1, hh(b.oid * 7 + col, f, 12) < 0.78 ? P.warm : P.cool, k);
}
var ROOFS = { gravel: [C('#bfb6aa'), C('#aca397')], membrane: [C('#e9e4da'), C('#d6d0c4')], deck: [C('#c99d70'), C('#b0845a')], pavers: [C('#d9906a'), C('#c27a56')], dark: [C('#8d8791'), C('#7b7580')] };
function roofTop(o, fc, u, v, b, cap) {
  var e = (u < 1.5 || v < 1.5 || u > fc.Lu - 1.5 || v > fc.Lv - 1.5); if (e) { setA(o, cap); return; }
  var st = (b && b.roof) || 'gravel', c = ROOFS[st] || ROOFS.gravel, ui = Math.floor(u), vi = Math.floor(v);
  if (st === 'deck') setA(o, (vi % 3 === 0) ? c[1] : c[0]);
  else if (st === 'membrane') setA(o, (ui % 12 === 0 || vi % 12 === 0) ? c[1] : c[0]);
  else if (st === 'pavers') setA(o, ((ui >> 2) + (vi >> 2)) & 1 ? c[0] : c[1]);
  else setA(o, hh(ui >> 1, vi >> 1, b ? b.oid : 1) < 0.15 ? c[1] : c[0]);
}
// A rooftop: pools, loungers, plant, a water tank, string lights over a roof bar.
function poolMat(o, fc, u, v) {
  if (!fc || fc.f !== 'T') { setA(o, C('#f2efe8')); return; }
  var ui = Math.floor(u), vi = Math.floor(v), edge = u < 1 || v < 1 || u > fc.Lu - 1 || v > fc.Lv - 1;
  if (edge) { setA(o, C('#f4f1ea')); return; }
  setA(o, ((ui + vi * 2) % 9 === 0) ? C('#9ff0f0') : C('#38c6d6')); setE(o, 13, C('#2fd8e6'), 0.5);
}
function rooftop(sc, b, x0, y0, x1, y1, H, r, kind) {
  var w = x1 - x0, d = y1 - y0;
  if (kind === 'pool' && w > 20 && d > 18) {
    var px0 = x0 + 4, py0 = y0 + 4, px1 = Math.min(x1 - 6, px0 + Math.max(10, w * 0.45)), py1 = Math.min(y1 - 5, py0 + Math.max(8, d * 0.45));
    sc.add(boxP(px0, py0, H, px1, py1, H + 0.6, poolMat, b));
    for (var i = 0; i < 3; i++) { var ly = py0 + 1 + i * 4; if (ly + 2 > py1) break; sc.add(boxP(px1 + 1.5, ly, H, px1 + 4.5, ly + 2, H + 1, topSide(C('#fbfaf6'), C('#d9d4cb')), b)); }
    sc.sprites.push({ sp: umbrellaSprite(b.trim || C('#ff8fb3'), C('#f6f1e6')), X: px1 + 3, Y: py1 + 2, Z: H, oid: b.oid });
    if (r() < 0.7) sc.sprites.push({ sp: stringLights(Math.round(Math.min(26, d)), 3), X: px0, Y: y1 - 2, Z: H + 8, oid: b.oid, key: r() });
  }
  if (kind === 'garden') { for (var j = 0; j < 3; j++) { var gx = x0 + 3 + r() * (w - 10), gy = y0 + 3 + r() * (d - 9); sc.add(boxP(gx, gy, H, gx + 5, gy + 4, H + 2, topSide(C('#5fa64a'), C('#c9b9a0')), b)); } }
  var n = 1 + Math.floor(r() * 3);
  for (var k = 0; k < n; k++) { var ax = x0 + 2 + r() * (w - 8), ay = y0 + 2 + r() * (d - 7); if (kind === 'pool' && ax < x0 + w * 0.55 && ay < y0 + d * 0.55) continue; sc.add(boxP(ax, ay, H, ax + 4, ay + 3, H + 3, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? (Math.floor(u) % 2 ? C('#d8d4ce') : C('#a9a49e')) : C('#bcb7b0')); }, b)); }
  if (r() < 0.45) { var tx = x0 + 3 + r() * (w - 10), ty = y0 + 3 + r() * (d - 10); sc.add(boxP(tx, ty, H, tx + 5, ty + 5, H + 7, topSide(C('#9a8f86'), C('#b9a99a')), b)); sc.add(hipP(tx - 0.5, ty - 0.5, tx + 5.5, ty + 5.5, H + 7, 0.6, undefined, flat(C('#8a7f76')), b)); }
  if (r() < 0.6) { var sx = x0 + 2, sy = y0 + d * 0.6; sc.add(boxP(sx, sy, H, sx + 6, sy + 5, H + 6, function (o, fc, u, v) { setA(o, b.wall || C('#e9e4da')); if (fc && fc.f === 'R' && Math.floor(v) < 4 && u > 1.5 && u < 3.5) setA(o, C('#5a4a52')); if (fc && fc.f === 'T') roofTop(o, fc, u, v, b, b.trim || C('#e9e4da')); }, b)); }
}
function tileMat(c1, c2, c3) {
  c1 = c1 || P.tile; c2 = c2 || P.tile2; c3 = c3 || P.tile3;
  return function (o, fc, u, v) {
    if (!fc) { setA(o, c1); return; }
    if (fc.f === 'T') { roofTop(o, fc, u, v, null, c2); return; }
    if (fc.f === 'G' || fc.f === 'E') { setA(o, c2); return; }
    var ui = Math.floor(u), vv = Math.floor(v);
    setA(o, vv % 3 === 0 ? c2 : ((ui & 1) ? c1 : c3));
  };
}
function decoMat(b, d) {
  return function (o, fc, u, v) {
    if (!fc) { setA(o, b.wall); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.trim); return; }
    var Lu = fc.Lu, H = d.H || fc.Lv, front = fc.f === 'R' || fc.f === 'C';
    if (vi >= H - 3) { if (b.neon && vi === H - 2 && fc.f !== 'L') { setA(o, P.tube); setE(o, 2, b.neon, b.nk); return; } setA(o, b.trim); return; }
    if (fc.f !== 'C' && (ui < 2 || ui >= Math.floor(Lu) - 2)) { setA(o, b.trim); return; }
    if (vi < d.gh) {
      if (vi < 1) { setA(o, mul(b.trim, 0.82)); return; }
      if (vi >= d.gh - 2) { setA(o, b.trim); if (front && b.neonBand && vi === d.gh - 2) { setA(o, P.tube); setE(o, 2, b.neonBand, (b.nk + 0.3) % 1); } return; }
      if (front) { if ((ui - 2) % 6 === 0) { setA(o, b.trim); return; } setA(o, vi === d.gh - 3 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); return; }
      if ((ui % 7) >= 3 && (ui % 7) < 5 && vi >= 3 && vi < 7) { glassCell(o, b, 0, (ui / 7 | 0) + 70, vi - 3, 4); return; }
      setA(o, b.wall); wash(o, b, v, H, front); return;
    }
    var fv = vi - d.gh, f = Math.floor(fv / d.fh) + 1, vf = fv % d.fh;
    if (d.finA !== undefined && fc.f === 'R' && u > d.finA - 1 && u < d.finB + 1) { setA(o, b.wall); return; }
    if (vf >= 2 && vf < 6) {
      if (fc.f === 'C') { if (ui >= 1 && ui < Lu - 1) { glassCell(o, b, f, 99, vf - 2, 4); return; } }
      else { var pitch = front ? 7 : 6, ww = front ? 5 : 2, off = front ? 1 : 2, cu = (ui - 2) % pitch; if (cu >= off && cu < off + ww && ui < Lu - 3) { glassCell(o, b, f, ((ui - 2) / pitch | 0) + (front ? 0 : 50), vf - 2, 4); return; } }
    }
    setA(o, b.wall); wash(o, b, v, H, front);
  };
}
// Coloured uplights wash the lower facade at night, as on Ocean Drive.
function wash(o, b, v, H, front) {
  if (!b.wash || !front) return; var k = v < H * 0.3 ? 1 : v < H * 0.55 ? 0.55 : v < H * 0.75 ? 0.22 : 0; if (!k) return;
  setE(o, 12, [b.wash[0] * o.r / 255 * k, b.wash[1] * o.g / 255 * k, b.wash[2] * o.b / 255 * k], b.nk);
}
function finMat(b) {
  return function (o, fc, u, v) {
    if (!fc) { setA(o, b.accent); return; }
    if (fc.f === 'T') { setA(o, b.trim); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'R') {
      if (b.neon2 && (ui === 0 || ui === Math.floor(fc.Lu) - 1)) { setA(o, P.tube); setE(o, 2, b.neon2, (b.nk + 0.5) % 1); return; }
      var lx = ui - Math.floor((fc.Lu - 3) / 2), ly = Math.floor(fc.Lv - 4 - v);
      if (b.sign && vtextPix(b.sign, lx, ly)) { setA(o, b.signDay || C('#1f6f86')); setE(o, 2, b.signNeon || P.pink, (b.nk + 0.7) % 1); return; }
    }
    setA(o, b.accent);
  };
}
// The broken sign lying on the ground after a fight: letters still on it, some still buzzing.
function fallenSignMat(b) {
  return function (o, fc, u, v) {
    setA(o, b.accent); if (!fc) return;
    if (fc.f === 'T') { var lx = Math.floor(u) - 1, ly = Math.floor(v) - 2; if (b.sign && vtextPix(b.sign, lx, ly)) { setA(o, b.signDay || C('#1f6f86')); if (hh(Math.floor(ly / 6), 1, 4) < 0.5) setE(o, 10, b.signNeon || P.pink, hh(ly, 2, 3)); } else if (hh(Math.floor(u), Math.floor(v), 8) < 0.12) setA(o, P.char); }
  };
}
// Wraps any material with fire and battle damage.
function wreck(mat, b) {
  return function (o, fc, u, v, X, Y, Z, pt) {
    mat(o, fc, u, v, X, Y, Z, pt); if (!fc) return;
    var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T' || fc.f === 'S') { var cn = vnoise(u / 4, v / 4, b.oid + 5); if (cn > 0.58) setA(o, hh(ui, vi, 3) < 0.5 ? P.char : P.soot); else if (cn > 0.45) { o.r *= 0.6; o.g *= 0.58; o.b *= 0.6; } else if (hh(ui, vi, 9) < 0.06) setA(o, P.concrete2); o.ek = 0; return; }
    if (o.fl & GLASS) {
      var wid = hh(Math.floor(u / 6), Math.floor(v / 7), b.oid * 3 + (fc.f === 'L' ? 1 : 0));
      o.fl &= ~GLASS; o.ek = 0;
      if (wid < b.fire) { setA(o, P.interior); setE(o, 5, (vi % 7) < 4 ? P.fire2 : P.fire, wid); }
      else if (Z < 9 && wid < 0.75) setA(o, ((ui + vi) % 3 === 0) ? P.wood2 : P.wood);
      else setA(o, hh(ui, vi, b.oid) < 0.16 ? P.glassHi : P.interior);
    } else if (o.ek === 2) { if (hh(ui >> 1, vi, 5) < 0.5) { o.ek = 10; o.key = hh(ui >> 2, vi >> 2, 7); } else o.ek = 0; }
    else if (o.ek) o.ek = 0;
    var holes = vnoise(u / 5 + b.oid * 3.1, v / 4.5, 91);
    if (holes > 0.81 && Z > 4) { setA(o, hh(ui, vi, 2) < 0.25 ? P.char : P.interior); o.ek = 0; if (holes > 0.85 && b.fire > 0) setE(o, 5, P.fire, holes); return; }
    var soot = vnoise(u / 6 + b.oid, v / 5 - 3, 77) + (holes > 0.68 ? 0.22 : 0);
    if (soot > 0.67) { var k = soot > 0.78 ? 0.36 : 0.62; o.r *= k; o.g *= k; o.b *= k; }
    if (b.tag && Z < 8 && Z > 1 && fc.f !== 'E') { var g = vnoise(u / 2.5, v / 2, 13), band2 = vnoise(u / 10, 3, 15); if (band2 > 0.42 && g > 0.6) setA(o, g > 0.72 ? b.tag : P.iron); }
  };
}
// Pieces of a broken top floor: facade where they meet the old facade, exposed floors elsewhere.
function fragMat(body, b, d, bx0, by0, fx, by1) {
  var fR = { f: 'R', Lu: by1 - by0, Lv: d.H }, fL = { f: 'L', Lu: fx - bx0, Lv: d.H };
  return function (o, fc, u, v, X, Y, Z, pt) {
    if (!fc) { setA(o, P.concrete); return; }
    if (fc.f === 'R' && Math.abs(X - fx) < 0.05) { body(o, fR, by1 - Y, Z, X, Y, Z, pt); return; }
    if (fc.f === 'L' && Math.abs(Y - by1) < 0.05) { body(o, fL, X - bx0, Z, X, Y, Z, pt); return; }
    if (fc.f === 'T') { var n = hh(Math.floor(X), Math.floor(Y), b.oid); setA(o, n < 0.22 ? P.char : (n < 0.55 ? P.concrete2 : P.concrete)); return; }
    var fz = ((Z - d.gh) % d.fh + d.fh) % d.fh;
    if (fz < 1) { setA(o, P.concrete); return; }
    setA(o, hh(Math.floor(u), Math.floor(v), b.oid + 3) < 0.18 ? P.char : P.interior);
    if (hh(Math.floor(u / 5), Math.floor(Z / d.fh), b.oid + 9) < b.fire * 0.6 && fz < 4 && fz >= 1) setE(o, 5, fz < 2.5 ? P.fire2 : P.fire, hh(Math.floor(u), 3, 1));
  };
}
function rubble(sc, x0, y0, x1, y1, n, cols, seed, b) {
  var r = rngf(seed);
  for (var i = 0; i < n; i++) {
    var w = 1 + r() * 3.5, d = 1 + r() * 3.5, x = x0 + r() * (x1 - x0 - w), y = y0 + r() * (y1 - y0 - d), hgt = 1 + Math.floor(r() * 3);
    var c = cols[Math.floor(r() * cols.length)]; sc.add(boxP(x, y, 0, x + w, y + d, hgt, topSide(mul(c, 1.06), mul(c, 0.92)), b));
  }
}

// ---- sprites ----
var SPR = {};
function palmSprite(h, lean, frame, seed) {
  var key = 'palm' + h + '_' + lean + '_' + frame + '_' + (seed % 5); if (SPR[key]) return SPR[key];
  var w = 32, H = h + 14, sp = new Spr(w, H, 16, H - 1), r = rngf(seed % 5 + 3), sway = [0, 1, -1][frame];
  for (var j = 0; j <= h; j++) { var t = j / h, x = 16 + lean * t * t + sway * t * t * 0.8, y = H - 1 - j; sp.p(x, y, (j % 3 === 0) ? P.trunk2 : P.trunk); if (j < h * 0.25) sp.p(x - 1, y, P.trunk2); }
  var cx = 16 + lean + sway * 0.8, cy = H - 1 - h, fr = 8;
  for (var k = 0; k < fr; k++) {
    var ang = (k / fr) * Math.PI * 2 + r() * 0.5, len = 7 + r() * 3.5;
    for (var s = 0; s <= len; s += 0.45) {
      var tt = s / len, fx = cx + Math.cos(ang) * s * 1.25 + sway * tt * 1.1, fy = cy + Math.sin(ang) * s * 0.55 + 0.45 * s * tt * 1.6;
      var lit = Math.sin(ang) < -0.25 || Math.cos(ang) > 0.55, c = lit ? P.frond3 : (Math.sin(ang) > 0.4 ? P.frond2 : P.frond);
      sp.p(fx, fy, c); if (tt > 0.15 && tt < 0.8) sp.p(fx, fy + 1, Math.sin(ang) > 0.2 ? P.frond2 : P.frond);
    }
  }
  sp.p(cx, cy + 1, C('#6b4a2a')); sp.p(cx - 1, cy + 1, C('#55391f')); sp.p(cx, cy, P.frond3);
  SPR[key] = sp; return sp;
}
function treeSprite(r0, seed) {
  var key = 'tree' + r0 + '_' + (seed % 4); if (SPR[key]) return SPR[key];
  var w = r0 * 2 + 4, H = r0 * 2 + 10, sp = new Spr(w, H, w >> 1, H - 1), cx = w >> 1, cy = r0 + 2;
  for (var j = 0; j < 8; j++) { sp.p(cx, H - 1 - j, P.trunk2); if (j < 5) sp.p(cx + 1, H - 1 - j, P.trunk); }
  for (var y = -r0; y <= r0; y++) for (var x = -r0 - 1; x <= r0 + 1; x++) {
    var d = (x * x) / ((r0 + 1) * (r0 + 1)) + (y * y) / (r0 * r0) + (vnoise(x / 2.2 + seed, y / 2.2, 6) - 0.5) * 0.7; if (d > 1) continue;
    var lit = (x - y * 1.2) > r0 * 0.4, dark = (y - x * 0.4) > r0 * 0.45; sp.p(cx + x, cy + y, lit ? P.leaf3 : (dark ? P.leaf2 : P.leaf));
  }
  SPR[key] = sp; return sp;
}
function lampSprite(double) {
  var key = 'lamp' + (double ? 2 : 1); if (SPR[key]) return SPR[key];
  var sp = new Spr(7, 14, 3, 13), iron = C('#3a3844');
  for (var j = 0; j < 12; j++) sp.p(3, 13 - j, iron);
  sp.p(4, 2, iron); sp.p(5, 2, C('#e9dbb5'), 3, P.sodium); sp.p(5, 3, C('#d9caa0'), 3, P.sodium);
  if (double) { sp.p(2, 2, iron); sp.p(1, 2, C('#e9dbb5'), 3, P.sodium); sp.p(1, 3, C('#d9caa0'), 3, P.sodium); }
  SPR[key] = sp; return sp;
}
function umbrellaSprite(c1, c2) {
  var sp = new Spr(9, 8, 4, 7);
  for (var j = 0; j < 4; j++) sp.p(4, 7 - j, C('#e8e2d4'));
  var rows = [[3, 5], [2, 6], [1, 7], [0, 8]];
  for (var r = 0; r < 4; r++) for (var x = rows[r][0]; x <= rows[r][1]; x++) sp.p(x, r, ((x >> 1) & 1) ? c1 : c2);
  return sp;
}
function walkerSprite(shirt, frame, skin) {
  var sp = new Spr(3, 6, 1, 5), legs = C('#2c2a3c');
  sp.p(1, 0, skin); sp.p(1, 1, shirt); sp.p(0, 2, shirt); sp.p(1, 2, shirt); sp.p(2, 2, shirt);
  if (frame) { sp.p(0, 3, legs); sp.p(2, 3, legs); sp.p(0, 4, legs); sp.p(2, 4, legs); } else { sp.p(1, 3, legs); sp.p(1, 4, legs); sp.p(1, 5, legs); }
  return sp;
}
function stringLights(len, sag, warm) {
  var sp = new Spr(len + 1, sag + 3, 0, 0);
  for (var x = 0; x <= len; x++) { var t = x / len, y = Math.round(sag * 4 * t * (1 - t)); sp.p(x, y, C('#2e2a36')); if (x % 3 === 1) sp.p(x, y + 1, C('#f3e3b8'), 4, warm || P.warm); }
  return sp;
}
function tapeSprite(len) {
  var sp = new Spr(len + 1, 6, 0, 5);
  for (var x = 0; x <= len; x++) { sp.p(x, 1 + (x >> 2 & 0), ((x >> 1) & 1) ? C('#ffd23a') : C('#26232e')); if (x % 8 === 0) for (var j = 1; j < 6; j++) sp.p(x, j, C('#c9c3b8')); }
  return sp;
}
function roosterSprite(frame) {
  var sp = new Spr(6, 6, 2, 5), red = C('#d8352e'), body = C('#b5562b'), tail = C('#24464a'), y = frame ? 1 : 0;
  sp.p(0, 1, tail); sp.p(0, 2, tail); sp.p(1, 2, body); sp.p(2, 2, body); sp.p(3, 2, body); sp.p(1, 3, body); sp.p(2, 3, body); sp.p(3, 3, body);
  sp.p(4, 1 + y, body); sp.p(4, 0 + y, red); sp.p(5, 1 + y, C('#f2c037')); sp.p(2, 4, C('#e6a23c')); sp.p(2, 5, C('#e6a23c'));
  return sp;
}

// ---- props ----
function addPalm(sc, X, Y, h, seed) { sc.palms.push({ X: X, Y: Y, h: h, lean: (seed % 3) - 1, seed: seed }); sc.blobs.push([X, Y, 5.5, h * 0.95]); }
function addTree(sc, X, Y, r0, seed, b) { sc.sprites.push({ sp: treeSprite(r0, seed), X: X, Y: Y, oid: b ? b.oid : 0 }); sc.blobs.push([X, Y, r0 * 0.9, r0 + 6]); }
function addLamp(sc, X, Y, dbl) { sc.sprites.push({ sp: lampSprite(dbl), X: X, Y: Y, key: hh(X, Y, 1) }); sc.lamps.push([X + 1, Y - 1, 26, 1]); }
function carMat(col, front, rear, lights, wreck) {
  return function (o, fc, u, v) {
    setA(o, wreck ? (hh(Math.floor(u), Math.floor(v), 4) < 0.3 ? P.soot : P.char) : col); if (!fc || fc.f === 'T') return;
    var end = (fc.f === front) ? 1 : (fc.f === rear ? 2 : 0);
    if (end && Math.floor(v) === 1 && (u < 1.6 || u > fc.Lu - 1.6)) { if (wreck) { setA(o, P.soot); return; } if (end === 1) { setA(o, C('#f4f0dc')); if (lights) setE(o, 6, C('#fff6d8'), 0); } else { setA(o, C('#b0302c')); if (lights) setE(o, 6, C('#ff3a30'), 0); } }
    if (Math.floor(v) === 0) setA(o, C('#26232e'));
  };
}
function cabinMat(col, wreck) { return function (o, fc, u, v) { if (!fc || fc.f === 'T') { setA(o, wreck ? P.soot : mul(col, 1.06)); return; } setA(o, wreck ? P.interior : (Math.floor(v) === 1 ? C('#9ec0de') : C('#3b4f6c'))); o.fl |= GLASS; }; }
function carParts(X, Y, axis, dir, col, opt) {
  opt = opt || {}; var L = opt.van ? 12 : 10, Wd = 6, out = [], b = opt.b || null, lights = opt.lights !== false && !opt.wreck;
  var x0, x1, y0, y1, front, rear;
  if (axis === 'X') { x0 = X - L / 2; x1 = X + L / 2; y0 = Y - Wd / 2; y1 = Y + Wd / 2; front = dir > 0 ? 'R' : 'none'; rear = dir > 0 ? 'none' : 'R'; }
  else { x0 = X - Wd / 2; x1 = X + Wd / 2; y0 = Y - L / 2; y1 = Y + L / 2; front = dir > 0 ? 'L' : 'none'; rear = dir > 0 ? 'none' : 'L'; }
  out.push(boxP(x0, y0, 1, x1, y1, opt.van ? 6 : 4, carMat(col, front, rear, lights, opt.wreck), b));
  out.push(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, 1, flat(C('#211f29')), b));
  if (!opt.van) { var cx0, cx1, cy0, cy1; if (axis === 'X') { var o2 = dir > 0 ? -1 : 1; cx0 = X - 3 + o2; cx1 = X + 2 + o2; cy0 = y0 + 0.5; cy1 = y1 - 0.5; } else { var o3 = dir > 0 ? -1 : 1; cy0 = Y - 3 + o3; cy1 = Y + 2 + o3; cx0 = x0 + 0.5; cx1 = x1 - 0.5; } out.push(boxP(cx0, cy0, 4, cx1, cy1, 6, cabinMat(col, opt.wreck), b)); }
  if (opt.police) { var mx = (x0 + x1) / 2, my = (y0 + y1) / 2; out.push(boxP(mx - 1, my - 2, 6, mx, my, 7, flat(C('#c03030'), 8, P.red, 0.2), b)); out.push(boxP(mx - 1, my, 6, mx, my + 2, 7, flat(C('#3050c0'), 8, P.blue, 0.8), b)); }
  return out;
}
function addParked(sc, X, Y, axis, dir, col, opt) { var ps = carParts(X, Y, axis, dir, col, opt); for (var i = 0; i < ps.length; i++) sc.add(ps[i]); }
function lifeguard(sc, X, Y, col, col2) {
  var legs = [[-3, -3], [2, -3], [-3, 2], [2, 2]];
  for (var i = 0; i < 4; i++) sc.add(boxP(X + legs[i][0], Y + legs[i][1], 0, X + legs[i][0] + 1, Y + legs[i][1] + 1, 6, flat(P.wood2)));
  sc.add(boxP(X - 4.5, Y - 4.5, 6, X + 4.5, Y + 4.5, 7, topSide(P.wood, P.wood2)));
  sc.add(boxP(X - 3, Y - 3, 7, X + 3, Y + 3, 13, function (o, fc, u, v) { var vi = Math.floor(v); setA(o, (vi % 3 === 1) ? col2 : col); if (fc && fc.f === 'R' && vi >= 2 && vi < 5 && u > 1.5 && u < 4.5) setA(o, P.glass); }));
  sc.add(hipP(X - 4, Y - 4, X + 4, Y + 4, 13, 0.6, undefined, flat(mul(col2, 0.95))));
  sc.add(shedX(X + 4.5, Y - 1.5, Y + 1.5, 6.5, 9, 0.7, 0.5, topSide(P.wood, P.wood2)));
  sc.flags.push([X, Y, 18]);
}
function table(sc, X, Y, c, b) { sc.add(boxP(X - 1.5, Y - 1.5, 0, X + 1.5, Y + 1.5, 3, topSide(c, mul(c, 0.8)), b)); }

// ---- buildings ----
var PASTEL = [C('#9fe3cf'), C('#f6aec4'), C('#f8cfa0'), C('#f2e29a'), C('#c9b8ea'), C('#a6dbe8'), C('#f4eee2'), C('#ffc4b0')];
var TRIM = [C('#f6f2ea'), C('#5fc6b4'), C('#e9799f'), C('#f2b35f'), C('#7fb7e6'), C('#b993e6')];
var NEONS = [P.pink, P.cyan, P.violet, P.mint];

function decoHotel(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Deco hotel' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 97);
  if (!b.wall) b.wall = PASTEL[Math.floor(r() * PASTEL.length)];
  if (!b.trim) b.trim = TRIM[Math.floor(r() * TRIM.length)];
  if (!b.accent) b.accent = b.trim;
  if (b.neon === undefined) b.neon = r() < 0.55 ? NEONS[Math.floor(r() * 4)] : null;
  b.nk = r(); var F = p.floors || 3, gh = 10, fh = 8, H = gh + (F - 1) * fh + 3, sb = p.setback === undefined ? 8 : p.setback;
  var fx = x1 - sb, bx0 = x0 + 1, by0 = y0 + 1, by1 = y1 - 1, yc = Math.round((by0 + by1) / 2), wr = p.state === 'destroyed';
  b.fire = wr ? (p.fire === undefined ? 0.14 : p.fire) : 0; b.H = H; b.fx = fx;
  var d = { gh: gh, fh: fh, H: H }, finW = p.fin ? (p.finW || 6) : 0;
  if (b.roof === undefined) b.roof = ['gravel', 'membrane', 'deck', 'pavers'][Math.floor(r() * 4)];
  if (b.wash === undefined) b.wash = r() < 0.6 ? [C('#ff7fc0'), C('#7fe8ff'), C('#c79bff'), C('#ffb8e0')][Math.floor(r() * 4)] : null;
  if (finW) { d.finA = by1 - (yc + finW / 2); d.finB = d.finA + finW; }
  var mat = decoMat(b, d); if (wr) mat = wreck(mat, b);
  var Hl = H;
  if (!wr) sc.add(bodyP(bx0, by0, 0, fx, by1, H, p.chamfer || 0, mat, b));
  else {
    Hl = H - fh - 3; sc.add(bodyP(bx0, by0, 0, fx, by1, Hl, p.chamfer || 0, mat, b));
    var fm2 = fragMat(mat, b, d, bx0, by0, fx, by1);
    for (var yy = by0; yy < by1 - 0.5; yy += 7) for (var xx = bx0; xx < fx - 0.5; xx += 7) { var q = r(); if (q < 0.4 || (xx > fx - 14 && yy > by1 - 16)) continue; sc.add(boxP(xx, yy, Hl, Math.min(fx, xx + 7), Math.min(by1, yy + 7), Hl + Math.round((H - Hl) * (0.35 + 0.65 * q)), fm2, b)); }
    rubble(sc, bx0 + 2, by0 + 2, fx - 2, by1 - 2, 12, [P.concrete, P.concrete2, P.char, b.wall], b.oid * 3, { oid: b.oid }); for (var rb = sc.parts.length - 12; rb < sc.parts.length; rb++) { var pp = sc.parts[rb]; pp.bb[2] += Hl; pp.bb[5] += Hl; for (var pq = 0; pq < pp.planes.length; pq++) { var pl2 = pp.planes[pq]; if (pl2[2] > 0.5) pl2[3] += Hl; else if (pl2[2] < -0.5) pl2[3] -= Hl; if (pl2[4] && pl2[4].O) pl2[4].O = [pl2[4].O[0], pl2[4].O[1], pl2[4].O[2] + Hl]; } }
    rubble(sc, fx, by0, x1 - 1, by1, 26, [b.wall, b.trim, P.concrete, P.concrete2, P.char], b.oid * 5, b);
    rubble(sc, bx0, by1, fx, y1, 10, [b.wall, P.concrete, P.char], b.oid * 7, b);
    sc.smokes.push({ X: (bx0 + fx) / 2, Y: (by0 + by1) / 2, Z: Hl + 4, seed: r() });
  }
  if (p.eyebrows !== false) for (var f = 1; f < F; f++) { var z = gh + (f - 1) * fh + 6; if (z >= Hl - 2) break; sc.add(boxP(fx, by0 + 2, z, fx + 2, by1 - 2, z + 1, topSide(mul(b.trim, 1.08), mul(b.trim, 0.95)), b)); }
  if (!wr && p.crown !== false) { sc.add(boxP(fx - 3, yc - 8, H, fx - 1, yc + 8, H + 3, flat(b.trim), b)); sc.add(boxP(fx - 3, yc - 4, H + 3, fx - 1, yc + 4, H + 6, flat(b.trim), b)); }
  if (finW) {
    var fy0 = yc - finW / 2, fy1 = yc + finW / 2, fm = finMat(b); if (wr) fm = wreck(fm, b);
    if (!wr) { sc.add(boxP(fx, fy0, gh, fx + 4, fy1, H + 15, fm, b)); sc.add(boxP(fx + 1, fy0 + 1, H + 15, fx + 3, fy1 - 1, H + 20, flat(b.trim), b)); }
    else { sc.add(boxP(fx, fy0, gh, fx + 4, fy1, H - 12, fm, b)); sc.add(boxP(fx + 2.5, yc - 14, 0, fx + 6.5, yc + 13, 4, fallenSignMat(b), b)); }
  }
  if (p.canopy !== false) {
    var cmat = function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? mul(b.trim, 1.06) : b.trim); if (fc && fc.f === 'R' && b.neon2 && !wr) setE(o, 2, b.neon2, (b.nk + 0.21) % 1); };
    if (!wr) sc.add(boxP(fx, yc - 7, gh - 2, fx + 6, yc + 7, gh - 1, cmat, b)); else sc.add(boxP(fx + 1, yc - 6, 0, fx + 6, yc + 4, 2, wreck(cmat, b), b));
  }
  // rooftop kit
  if (!wr) rooftop(sc, b, bx0, by0, fx - 4, by1, H, r, p.rooftop || (b.roof === 'deck' || b.roof === 'pavers' ? 'pool' : (r() < 0.4 ? 'garden' : 'plain')));
  // terrace
  sc.fill(fx, y0, x1, y1, 12);
  if (p.terrace !== false) {
    for (var t = 0; t < 2; t++) { var ty = by0 + 4 + t * (by1 - by0 - 8); if (Math.abs(ty - yc) < 8) continue; if (!wr) { table(sc, fx + 4, ty, C('#f2efe8'), b); sc.sprites.push({ sp: umbrellaSprite(b.trim, C('#f6f2ea')), X: fx + 4, Y: ty, Z: 3, oid: b.oid }); } else { sc.add(boxP(fx + 3, ty - 2, 0, fx + 7, ty + 1, 1, topSide(C('#f2efe8'), C('#cfc9c0')), b)); } }
  }
  if (wr && p.tape !== false) { sc.sprites.push({ sp: tapeSprite(Math.round(by1 - by0)), X: x1 - 1, Y: by1, Z: 0, oid: b.oid }); }
  return b;
}
function midTower(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Mid-century hotel' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 31), F = p.floors || 8, fh = 7, H = 6 + F * fh + 2;
  b.wall = b.wall || [C('#f3efe6'), C('#e9e2d6'), C('#dce8ea')][Math.floor(r() * 3)]; b.band = b.band || [C('#5aa7c4'), C('#79c6b8'), C('#e48aa8'), C('#7d8fd8')][Math.floor(r() * 4)];
  var mat = function (o, fc, u, v) {
    if (!fc) { setA(o, b.wall); return; } var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.wall); return; }
    if (vi < 6) { setA(o, vi < 1 ? mul(b.wall, 0.85) : (ui % 5 === 0 ? b.wall : P.glass)); if (vi >= 1 && ui % 5) { o.fl |= GLASS; setE(o, 7, P.warm, 0); } return; }
    if (vi >= H - 2) { setA(o, b.wall); return; }
    if (ui < 2 || ui >= Math.floor(fc.Lu) - 2) { setA(o, b.wall); return; }
    var fv = (vi - 6) % fh, f = Math.floor((vi - 6) / fh) + 1;
    if (fv === 0) { setA(o, fc.f === 'R' ? b.band : mul(b.band, 0.9)); return; }
    if (fv >= 2 && fv < 5 && ((ui - 2) % 4) < 3) { glassCell(o, b, f, ((ui - 2) / 4 | 0) + (fc.f === 'L' ? 40 : 0), fv - 2, 3); return; }
    setA(o, b.wall);
  };
  sc.add(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, H, mat, b));
  for (var f = 1; f <= F; f += 1) { var z = 6 + f * fh - fh; sc.add(boxP(x1 - 1, y0 + 3, z, x1 + 1, y1 - 3, z + 1, topSide(C('#fbf8f2'), b.wall), b)); }
  if (p.sign) {
    var sw = p.sign.length * 4 + 2, sy1 = (y0 + y1) / 2 + sw / 2, smat = function (o, fc, u, v) { setA(o, C('#2a2734')); if (fc && fc.f === 'R') { var lx = Math.floor(u) - 1, ly = Math.floor(fc.Lv - 1 - v); if (textPix(p.sign, lx, ly)) { setA(o, C('#f5efe2')); setE(o, 2, p.signNeon || P.cyan, (b.oid * 0.13) % 1); } } };
    sc.add(boxP(x1 - 4, sy1 - sw, H, x1 - 2, sy1, H + 7, smat, b));
  }
  sc.add(boxP((x0 + x1) / 2, (y0 + y1) / 2, H, (x0 + x1) / 2 + 1, (y0 + y1) / 2 + 1, H + 4, flat(C('#c03838'), 9, P.red, 0.5), b));
  return b;
}
// Little Havana: shops with tile skirts, houses with hip roofs, all stucco.
var HAVANA = [C('#f08a6c'), C('#5cc0b5'), C('#f2c75c'), C('#b9a1e6'), C('#8fd6a0'), C('#f4e6c8'), C('#f39fb4'), C('#7cc4ee')];
function shopMat(b, d) {
  return function (o, fc, u, v) {
    if (!fc) { setA(o, b.wall); return; } var ui = Math.floor(u), vi = Math.floor(v), Lu = Math.floor(fc.Lu), H = fc.Lv;
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, mul(b.wall, 0.92)); return; }
    if (vi >= H - 2) { setA(o, C('#f6efe2')); return; }
    if (vi < 1) { setA(o, mul(b.wall, 0.78)); return; }
    if (b.mural && fc.f === 'L') { muralPix(o, b, u, v, fc.Lu, H); return; }
    var front = fc.f === 'R';
    if (vi < d.gh) {
      if (front) {
        if (b.vent && u >= b.vent[0] && u < b.vent[1]) { if (vi >= 3 && vi < 8) { setA(o, vi === 3 ? C('#efe2c2') : C('#5a3a2a')); setE(o, 7, C('#ffcf86'), 0); o.fl |= GLASS; } else setA(o, vi === 2 ? C('#f6efe2') : b.wall); return; }
        if (b.door && u >= b.door[0] && u < b.door[1] && vi < 8) { setA(o, vi === 7 ? b.trim : C('#4a3a42')); return; }
        if (b.sign && vi >= d.gh - 6 && vi < d.gh - 1 && ui >= b.signU && ui < b.signU + b.sign.length * 4) { var lx = ui - b.signU, ly = d.gh - 2 - vi; if (textPix(b.sign, lx, ly)) { setA(o, b.signInk || C('#b3332e')); if (b.signNeon) setE(o, 2, b.signNeon, (b.oid * 0.37) % 1); } else setA(o, C('#f6efe2')); return; }
        if (vi >= 2 && vi < d.gh - 3 && (ui % 6) >= 1 && (ui % 6) < 5 && ui > 1 && ui < Lu - 2) { setA(o, vi === d.gh - 4 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); return; }
      } else if (vi >= 3 && vi < 7 && (ui % 8) >= 3 && (ui % 8) < 5 && ui > 2 && ui < Lu - 2) { glassCell(o, b, 0, (ui >> 3) + 60, vi - 3, 4); return; }
      setA(o, b.wall); return;
    }
    var vf = vi - d.gh, f = 1;
    if (vf >= 2 && vf < 6) { var cu = ui % 7; if (cu >= 2 && cu < 4 && ui > 1 && ui < Lu - 2) { glassCell(o, b, f, (ui / 7 | 0) + (front ? 0 : 30), vf - 2, 4); return; } if ((cu === 1 || cu === 4) && ui > 1 && ui < Lu - 2) { setA(o, b.shutter || C('#3f8f6a')); return; } }
    setA(o, b.wall);
  };
}
function muralPix(o, b, u, v, Lu, H) {
  var vi = Math.floor(v), hz = Math.floor(H * 0.36), c, sunX = Lu * 0.62;
  if (vi < 1) { setA(o, C('#2a1d40')); return; }
  if (vi < hz) { c = C('#26396c'); var sx = Math.abs(u - sunX); if (sx < (hz - vi) * 0.5 + 1.5 && ((vi + Math.floor(u)) % 2 === 0)) c = C('#ff9a55'); }
  else {
    var t = (vi - hz) / Math.max(1, H - 2 - hz), bands = ['#ffc24c', '#ff7c4a', '#e3507e', '#8b3c90', '#3c2b70']; c = C(bands[Math.min(4, Math.floor(t * 5))]);
    var d = Math.hypot(u - sunX, vi - hz); if (d < H * 0.34 && !((vi - hz) % 3 === 1 && vi - hz < 6)) c = d < H * 0.22 ? C('#ffe96e') : C('#ffb347');
  }
  var px = u - Lu * 0.2, tx = (v - 1) * 0.16, cy = H * 0.78, cx = tx + 0.2;
  if (Math.abs(px - tx) < 0.9 && v < cy) c = C('#1c1230');
  var cr = Math.hypot(px - cx, (v - cy) * 1.6), ang = Math.atan2(v - cy, px - cx);
  if (cr < 6 && (Math.abs(Math.sin(ang * 3)) > 0.5 || cr < 1.5)) c = C('#1c1230');
  setA(o, c);
}
function havanaShop(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Corner shop' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 13), F = p.floors || 1, gh = 11, fh = 9, H = gh + (F - 1) * fh + 2;
  if (!b.wall) b.wall = HAVANA[Math.floor(r() * HAVANA.length)]; if (!b.trim) b.trim = C('#f6efe2'); b.H = H;
  if (b.roof === undefined) b.roof = ['gravel', 'membrane', 'dark', 'gravel'][Math.floor(r() * 4)];
  var fx = x1 - (p.setback === undefined ? 4 : p.setback), wr = p.state === 'destroyed'; b.fire = wr ? (p.fire || 0) : 0;
  if (b.sign) b.signU = Math.max(2, Math.floor(((y1 - 1) - (y0 + 1) - b.sign.length * 4) / 2));
  var mat = shopMat(b, { gh: gh, fh: fh }); if (wr) mat = wreck(mat, b);
  sc.add(boxP(x0 + 1, y0 + 1, 0, fx, y1 - 1, H, mat, b));
  var skirt = tileMat(); if (wr) skirt = wreck(skirt, b);
  if (p.skirt !== false) sc.add(hipP(x0 + 0.5, y0 + 0.5, fx + 0.5, y1 - 0.5, H - 1, 0.75, H + 3, skirt, b));
  if (!wr) rooftop(sc, b, x0 + 4, y0 + 4, fx - 3, y1 - 4, p.skirt !== false ? H + 3 : H, r, p.rooftop || 'plain');
  if (p.awning) {
    var aw = p.awning, am = function (o, fc, u, v) { var ui = Math.floor(u); setA(o, ((ui >> 1) & 1) ? aw[0] : aw[1]); if (fc && fc.f === 'E') setA(o, ((ui >> 1) & 1) ? mul(aw[0], 0.85) : aw[1]); };
    var ay0 = p.awnY ? p.awnY[0] : y0 + 2, ay1 = p.awnY ? p.awnY[1] : y1 - 2;
    if (!wr) sc.add(shedX(fx, ay0, ay1, gh - 1, 5, 0.45, 1, am, b));
    else sc.add(shedX(fx, ay0 + 2, ay1 - 3, gh - 3, 4, 1.1, 1, wreck(function (o, fc, u, v) { if (hh(Math.floor(u), Math.floor(v), 3) < 0.35) { o.skip = true; return; } am(o, fc, u, v); }, b), b));
  }
  sc.fill(fx, y0, x1, y1, 4);
  return b;
}
function havanaHouse(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'House' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 7);
  if (!b.wall) b.wall = HAVANA[Math.floor(r() * HAVANA.length)];
  var hx0 = x0 + 4, hy0 = y0 + 4, hx1 = x1 - 10, hy1 = y1 - 4, H = 9 + (r() < 0.25 ? 2 : 0);
  var mat = function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    if (vi >= 3 && vi < 7 && (ui % 7) >= 2 && (ui % 7) < 5 && ui > 1 && ui < fc.Lu - 2) { glassCell(o, b, 0, (ui / 7 | 0) + (fc.f === 'L' ? 20 : 0), vi - 3, 4); return; }
    if (vi >= 3 && vi < 7 && ((ui % 7) === 1 || (ui % 7) === 5) && ui > 1 && ui < fc.Lu - 2) setA(o, b.shutter || C('#f6efe2'));
  };
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, mat, b));
  var tile = r() < 0.65, rm = tile ? tileMat() : tileMat(P.shingle, P.shingle2, mul(P.shingle, 1.04)); sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.42, undefined, rm, b));
  sc.add(shedX(hx1, hy0 + 3, hy1 - 3, H - 2, 4, 0.35, 1, rm, b));
  sc.add(boxP(hx1 + 3, hy0 + 3, 0, hx1 + 4, hy0 + 4, H - 3, flat(C('#f6efe2')), b)); sc.add(boxP(hx1 + 3, hy1 - 4, 0, hx1 + 4, hy1 - 3, H - 3, flat(C('#f6efe2')), b));
  sc.fill(x0, y0, x1, y1, 3); sc.fill(hx1, (hy0 + hy1) / 2 - 2, x1, (hy0 + hy1) / 2 + 2, 4); sc.fill(x1 - 9, hy0 - 1, x1 - 1, hy0 + 7, 9);
  if (r() < 0.55) addParked(sc, x1 - 2.5, hy0 + 3, 'X', 1, [C('#c94d4d'), C('#e8e1d2'), C('#4d78c9'), C('#3f9c7a'), C('#2f2c3a')][Math.floor(r() * 5)], { lights: false, b: b });
  if (r() < 0.8) addTree(sc, x0 + 3 + r() * 4, y1 - 2, 5 + Math.floor(r() * 3), Math.floor(r() * 100), b);
  // a little fence along the front
  sc.add(boxP(x1 - 1, y0 + 1, 0, x1 - 0.5, y1 - 1, 2, flat(C('#efe9dd')), b));
  return b;
}
