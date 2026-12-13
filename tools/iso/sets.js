// Miami Sweet: district building sets. Every set is built from the same kit
// primitives and materials as the hero buildings, so the two never differ in look.

// ---- glass towers: Downtown, Brickell, Edgewater ----
var GLASS = [C('#3d6e9a'), C('#2f5e86'), C('#4a7fa6'), C('#35566f'), C('#5a7f9e'), C('#2c4a6e'), C('#46708a'), C('#3a5a7c')];
var FRAMES = [C('#d8dde3'), C('#b9c2cc'), C('#e8e4dc'), C('#9aa6b2'), C('#c9c0b2')];
function towerMat(b, base, fh, H) {
  return function (o, fc, u, v, X, Y, Z) {
    if (!fc) { setA(o, b.frame); return; }
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.frame); return; }
    var ui = Math.floor(u), vi = Math.floor(v), Lu = Math.floor(fc.Lu), top = Math.floor(fc.Lv);
    if (vi >= top - 2 || ui < 1 || ui >= Lu - 1) { setA(o, b.frame); return; }
    var f = Math.floor(vi / fh), vf = vi % fh;
    if (vf === 0) { setA(o, mul(b.frame, 0.82)); return; }
    if (ui % b.pitch === 0) { setA(o, b.frame); return; }
    var sky = ((ui + vi * 0.5 + b.oid * 7) % 46) < 5;
    setA(o, sky ? mix(b.glassC, P.glassHi, 0.55) : (vf === fh - 1 ? mix(b.glassC, P.glassHi, 0.25) : b.glassC)); o.fl |= GLASS;
    var col = Math.floor(ui / b.pitch) + (fc.f === 'L' ? 300 : 0), k = hh(b.oid * 11 + col, f, 21);
    setE(o, 1, hh(b.oid * 11 + col, f, 22) < 0.55 ? P.cool : P.warm, 0.22 + k * 0.78);
  };
}
function glassTower(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Tower' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 53);
  var F = p.floors || (8 + Math.floor(r() * 14)), fh = 6, base = 12, H = base + F * fh;
  b.glassC = b.glassC || GLASS[Math.floor(r() * GLASS.length)]; b.frame = b.frame || FRAMES[Math.floor(r() * FRAMES.length)];
  b.pitch = 3 + Math.floor(r() * 2); b.roof = r() < 0.5 ? 'membrane' : 'gravel'; b.nk = r();
  var podium = function (o, fc, u, v) {
    if (!fc) { setA(o, b.frame); return; } if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.frame); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (vi >= base - 2 || vi < 1) { setA(o, mul(b.frame, vi < 1 ? 0.8 : 1)); return; }
    if (ui % 5 === 0) { setA(o, b.frame); return; }
    setA(o, vi === base - 3 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, C('#fff1d6'), 0);
  };
  sc.add(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, base, podium, b));
  var ix0 = x0 + 5, iy0 = y0 + 5, ix1 = x1 - 5, iy1 = y1 - 5, setback = r() < 0.5 && F > 12;
  var mat = towerMat(b, base, fh, H);
  if (setback) {
    var Hm = base + Math.floor(F * 0.62) * fh;
    sc.add(boxP(ix0, iy0, base, ix1, iy1, Hm, mat, b));
    sc.add(boxP(ix0 + 5, iy0 + 5, Hm, ix1 - 5, iy1 - 5, H, mat, b));
    ix0 += 5; iy0 += 5; ix1 -= 5; iy1 -= 5;
  } else sc.add(boxP(ix0, iy0, base, ix1, iy1, H, mat, b));
  // a crown that lights up at night
  b.crownNeon = b.crownNeon || [P.cyan, P.pink, P.violet, P.mint, C('#ffffff'), C('#ffd27e')][Math.floor(r() * 6)];
  var crown = function (o, fc, u, v) {
    setA(o, b.frame); if (!fc || fc.f === 'T') return;
    var vi = Math.floor(v); if (vi === Math.floor(fc.Lv) - 2 || vi === 1) { setA(o, P.tube); setE(o, 2, b.crownNeon, b.nk); }
  };
  sc.add(boxP(ix0 + 2, iy0 + 2, H, ix1 - 2, iy1 - 2, H + 6, crown, b));
  var mx = (ix0 + ix1) / 2, my = (iy0 + iy1) / 2;
  sc.add(boxP(mx, my, H + 6, mx + 1, my + 1, H + 14, flat(C('#c8c8cc')), b));
  sc.add(boxP(mx, my, H + 14, mx + 1, my + 1, H + 15, flat(C('#c03838'), 9, P.red, b.nk), b));
  return b;
}

// ---- warehouses with murals: Wynwood, the Design District ----
var MURAL_SETS = [
  ['#2d1b4e', '#5b2a6e', '#a8326e', '#e85a5a', '#f59a45', '#ffe36e'],
  ['#0f3d5e', '#1c7c8c', '#3fc1c9', '#f5f5dc', '#fc5185', '#ffd23f'],
  ['#1b1b2f', '#e43f5a', '#f6c90e', '#2ec4b6', '#ffffff', '#ff8c42'],
  ['#3a0ca3', '#7209b7', '#f72585', '#4cc9f0', '#4361ee', '#fefae0']
];
function muralArt(o, b, u, v, Lu, H) {
  var pal = MURAL_SETS[b.muralSet % MURAL_SETS.length].map(C), kind = b.muralKind, ui = Math.floor(u), vi = Math.floor(v);
  if (vi < 1) { setA(o, pal[0]); return; }
  if (kind === 0) { muralPix(o, b, u, v, Lu, H); return; }
  if (kind === 1) { var s = Math.floor((u + v * 1.2 + b.oid * 5) / 5) % 5; setA(o, pal[1 + s]); if (((u - v * 1.2) % 11 + 11) % 11 < 1.2) setA(o, pal[0]); return; }
  if (kind === 2) { var cx = Math.floor(u / 9) + Math.floor(v / 7) * 3; setA(o, pal[1 + (hh(cx, b.oid, 3) * 5 | 0)]); if (ui % 9 === 0 || vi % 7 === 0) setA(o, pal[0]); return; }
  var w = Math.sin(u / 4 + b.oid) * 2.5, band = Math.floor((v + w) / 3.5); setA(o, pal[1 + ((band % 5) + 5) % 5]);
  var eye = Math.hypot(u - Lu * 0.5, (v - H * 0.55) * 1.4); if (eye < H * 0.28) setA(o, eye < H * 0.12 ? pal[0] : (eye < H * 0.18 ? pal[5] : pal[4]));
}
function warehouse(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Warehouse' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 29);
  var H = p.height || (13 + Math.floor(r() * 7)), wall = b.wall || [C('#9a8f86'), C('#b8aa98'), C('#8f9aa2'), C('#a89482'), C('#c2b6a6'), C('#7f8a90')][Math.floor(r() * 6)];
  b.wall = wall; b.muralSet = Math.floor(r() * 4); b.muralKind = Math.floor(r() * 4); b.mural = p.mural === undefined ? r() < 0.7 : p.mural; b.roof = 'gravel'; b.H = H;
  var doors = 1 + Math.floor(r() * 3);
  var mat = function (o, fc, u, v, X, Y, Z) {
    if (!fc) { setA(o, wall); return; } var ui = Math.floor(u), vi = Math.floor(v), Lu = fc.Lu;
    if (fc.f === 'T') { var sk = (Math.floor(u) % 12) < 2 && u > 3 && u < Lu - 3 && v > 3 && v < fc.Lv - 3; setA(o, sk ? C('#c9dbe6') : ((ui >> 1) % 2 ? ROOFS.gravel[1] : ROOFS.gravel[0])); if (sk) { o.fl |= GLASS; setE(o, 7, C('#ffe8b8'), 0); } return; }
    if (vi >= Math.floor(fc.Lv) - 1) { setA(o, mul(wall, 0.85)); return; }
    if (fc.f === 'L' && b.mural && vi < fc.Lv - 2 && ui > 1 && ui < Lu - 2) { muralArt(o, b, u - 2, v, Lu - 4, fc.Lv - 2); wash(o, b, v, fc.Lv, true); return; }
    setA(o, (ui & 1) ? wall : mul(wall, 0.9));
    if (fc.f === 'R') {
      var dw = Lu / doors, k = Math.floor(u / dw), du = u - k * dw;
      if (du > dw * 0.2 && du < dw * 0.8 && vi < 10) { setA(o, vi % 2 ? C('#c9c4ba') : C('#a9a39a')); if (p.lit) setE(o, 7, C('#ffe1a8'), 0); }
      if (vi >= H - 6 && vi < H - 4 && ui % 6 > 2) glassCell(o, b, 1, ui / 6 | 0, vi - (H - 6), 2);
    }
  };
  sc.add(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, H, mat, b));
  if (r() < 0.5) { var n = 1 + Math.floor(r() * 2); for (var i = 0; i < n; i++) { var ax = x0 + 6 + r() * (x1 - x0 - 16), ay = y0 + 6 + r() * (y1 - y0 - 14); sc.add(boxP(ax, ay, H, ax + 5, ay + 4, H + 3, topSide(C('#d8d4ce'), C('#b8b3ac')), b)); } }
  if (b.mural) b.wash = [C('#ff7fc0'), C('#7fe8ff'), C('#c79bff')][Math.floor(r() * 3)];
  return b;
}

// ---- apartments: Overtown, North Bay Village ----
function apartment(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Apartments' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 41);
  var F = p.floors || (3 + Math.floor(r() * 4)), fh = 8, H = F * fh + 2;
  b.wall = b.wall || [C('#e7d3b5'), C('#d9b99b'), C('#c9d6c3'), C('#e6c4c4'), C('#cfd8e6'), C('#f0e2c6'), C('#d6c2e6')][Math.floor(r() * 7)];
  b.trim = b.trim || C('#f4efe6'); b.roof = 'gravel'; b.H = H;
  var mat = function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.trim); return; }
    if (vi >= H - 2) { setA(o, b.trim); return; } if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    var f = Math.floor(vi / fh), vf = vi % fh, cu = ui % 6;
    if (vf >= 3 && vf < 6 && cu >= 2 && cu < 4 && ui > 1 && ui < fc.Lu - 2) { glassCell(o, b, f, (ui / 6 | 0) + (fc.f === 'L' ? 40 : 0), vf - 3, 3); return; }
    if (vf === 2 && cu >= 2 && cu < 4 && hh(ui / 6 | 0, f, b.oid) < 0.3) { setA(o, C('#d5d2cc')); return; }
    if (vf === 1) setA(o, mul(b.wall, 0.94));
  };
  sc.add(boxP(x0 + 2, y0 + 2, 0, x1 - 2, y1 - 2, H, mat, b));
  for (var f = 1; f < F; f++) if (r() < 0.7) { var z = f * fh; sc.add(boxP(x1 - 2, y0 + 5, z, x1, y1 - 5, z + 1, topSide(b.trim, mul(b.trim, 0.9)), b)); }
  if (r() < 0.6) { var tx = x0 + 5 + r() * (x1 - x0 - 16), ty = y0 + 5 + r() * (y1 - y0 - 16); sc.add(boxP(tx, ty, H, tx + 5, ty + 5, H + 6, topSide(C('#9a8f86'), C('#b9a99a')), b)); sc.add(hipP(tx - 0.5, ty - 0.5, tx + 5.5, ty + 5.5, H + 6, 0.6, undefined, flat(C('#8a7f76')), b)); }
  return b;
}

// ---- villas and estates: the islands, Coral Gables, Coconut Grove, Key Biscayne ----
function villa(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Villa' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 19), big = p.big;
  b.wall = b.wall || [C('#f4efe8'), C('#fae6c8'), C('#f0d8e0'), C('#e8f0ea'), C('#f6e3c0')][Math.floor(r() * 5)];
  var w = x1 - x0, d = y1 - y0, hx0 = x0 + 4, hy0 = y0 + 4, hx1 = x0 + 4 + w * (big ? 0.55 : 0.5), hy1 = y1 - 4, H = big ? 14 : 10;
  var mat = function (o, fc, u, v) { setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v); if (vi < 1) { setA(o, mul(b.wall, 0.82)); return; } var fv = vi % 7; if (fv >= 2 && fv < 5 && (ui % 7) >= 2 && (ui % 7) < 5 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, vi / 7 | 0, (ui / 7 | 0) + (fc.f === 'L' ? 20 : 0), fv - 2, 3); };
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, mat, b));
  sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.45, undefined, tileMat(), b));
  sc.fill(x0, y0, x1, y1, 3);
  if (r() < (big ? 0.95 : 0.55)) { var px0 = hx1 + 4, py0 = hy0 + 2, px1 = Math.min(x1 - 3, px0 + w * 0.28), py1 = Math.min(y1 - 3, py0 + d * 0.45); if (px1 - px0 > 6) { sc.add(boxP(px0 - 1, py0 - 1, 0, px1 + 1, py1 + 1, 0.3, flat(C('#f2efe8')), b)); sc.add(boxP(px0, py0, 0, px1, py1, 0.5, poolMat, b)); } }
  var palms = big ? 4 : 2; for (var i = 0; i < palms; i++) addPalm(sc, x1 - 3 - r() * (w * 0.4), y0 + 3 + r() * (d - 6), 20 + Math.floor(r() * 8), Math.floor(r() * 1000));
  sc.add(boxP(x1 - 1, y0 + 1, 0, x1, y1 - 1, 2, topSide(C('#4f8f44'), C('#3c7536')), b));
  return b;
}

// ---- the port: containers, gantry cranes, a cruise ship ----
var BOXES = [C('#d9643a'), C('#2f6fa8'), C('#b8423c'), C('#3f9c8a'), C('#8a8f96'), C('#e0b03a'), C('#4c6b3a'), C('#7a3f7a')];
function containerMat(c) { return function (o, fc, u, v) { setA(o, c); if (fc && fc.f !== 'T' && (Math.floor(u) % 2 === 0)) setA(o, mul(c, 0.84)); if (fc && fc.f === 'T') setA(o, mul(c, 1.08)); }; }
function containerYard(sc, x0, y0, x1, y1, seed) {
  var r = rngf(seed); sc.fill(x0, y0, x1, y1, 9);
  for (var x = x0 + 2; x + 14 <= x1 - 2; x += 18) for (var y = y0 + 2; y + 6 <= y1 - 2; y += 7) {
    if (r() < 0.12) continue; var n = 1 + Math.floor(r() * 3);
    for (var k = 0; k < n; k++) sc.add(boxP(x, y, k * 5, x + 14, y + 6, k * 5 + 5, containerMat(BOXES[Math.floor(r() * BOXES.length)])));
  }
}
function crane(sc, X, Y, reach) {
  var red = C('#c8423a'), white = C('#eceae4'), legs = [[0, 0], [10, 0], [0, 8], [10, 8]];
  for (var i = 0; i < 4; i++) sc.add(boxP(X + legs[i][0], Y + legs[i][1], 0, X + legs[i][0] + 2, Y + legs[i][1] + 2, 44, flat(i % 2 ? red : white)));
  sc.add(boxP(X - 2, Y - 1, 44, X + 14, Y + 11, 50, topSide(white, red)));
  sc.add(boxP(X + 14, Y + 3, 46, X + 14 + reach, Y + 7, 49, topSide(white, red)));
  sc.add(boxP(X - 14, Y + 3, 46, X - 2, Y + 7, 49, topSide(white, red)));
  sc.add(boxP(X + 4, Y + 4, 50, X + 6, Y + 6, 56, flat(red, 9, P.red, (X * 0.013) % 1)));
}
function cruiseShip(sc, X, Y, L, seed) {
  var r = rngf(seed), hull = C('#f4f2ec'), band = C('#2a3f6e');
  var hm = function (o, fc, u, v) { setA(o, hull); if (!fc || fc.f === 'T') { setA(o, C('#c9b28e')); return; } var vi = Math.floor(v + 2); if (vi < 3) setA(o, band); else if (vi % 3 === 1 && Math.floor(u) % 2 === 0) glassCell(o, { oid: seed }, vi, Math.floor(u / 2), 0, 1); };
  sc.add(boxP(X - 12, Y - L / 2, -WD, X + 12, Y + L / 2, 8, hm));
  for (var k = 0; k < 4; k++) { var inset = 2 + k * 2; sc.add(boxP(X - 12 + inset, Y - L / 2 + 6 + k * 4, 8 + k * 5, X + 12 - inset, Y + L / 2 - 10 - k * 3, 13 + k * 5, function (o, fc, u, v) { setA(o, hull); if (!fc || fc.f === 'T') { setA(o, C('#e6e1d6')); return; } if (Math.floor(v) % 5 >= 2 && Math.floor(v) % 5 < 4 && Math.floor(u) % 3) glassCell(o, { oid: seed + 7 }, Math.floor(v / 5) + k * 3, Math.floor(u / 3), Math.floor(v) % 5 - 2, 2); })); }
  sc.add(boxP(X - 4, Y + L / 2 - 26, 33, X + 4, Y + L / 2 - 18, 44, function (o, fc, u, v) { setA(o, Math.floor(v) > 7 ? C('#1e2a44') : C('#d8392f')); }));
  for (var s = 0; s < 3; s++) sc.add(boxP(X - 2, Y - L / 2 + 20 + s * 26, 28, X + 2, Y - L / 2 + 24 + s * 26, 29, poolMat));
}
// Octagonal lighthouse with a lit lamp room.
function lighthouse(sc, X, Y) {
  var R = 5, s = Math.SQRT1_2;
  function oct(z0, z1, r0, mat) {
    var p = boxP(X - r0, Y - r0, z0, X + r0, Y + r0, z1, mat), c = r0 * 0.6;
    p.planes.push([s, s, 0, (X + Y + 2 * r0 - c) * s, { f: 'C', O: [X + r0 - c, Y + r0, z0], U: [s, -s, 0], V: [0, 0, 1], Lu: c * Math.SQRT2, Lv: z1 - z0 }]);
    p.planes.push([-s, s, 0, (-X + Y + 2 * r0 - c) * s, null]); p.planes.push([s, -s, 0, (X - Y + 2 * r0 - c) * s, null]); p.planes.push([-s, -s, 0, (-X - Y + 2 * r0 - c) * s, null]);
    sc.add(p);
  }
  oct(0, 40, R, function (o, fc, u, v) { setA(o, C('#f4f1ea')); if (fc && Math.floor(v) % 9 === 4 && fc.f !== 'T') setA(o, C('#2a2734')); });
  oct(40, 46, R - 1, function (o, fc) { setA(o, C('#c9e8f2')); o.fl |= GLASS; setE(o, 11, C('#fff2b0'), 0.5); });
  sc.add(hipP(X - R, Y - R, X + R, Y + R, 46, 0.9, undefined, flat(C('#c8423a'))));
  sc.lamps.push([X, Y, 30, 0.6]);
  (sc.beacons = sc.beacons || []).push([X, Y, 43]);
}
// A landing off an island's shore: stone steps down to a plank deck on posts over the water,
// lanterns down both sides and a boathouse with a lit door at the end.
function landing(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Landing' }, p), x0, y0, x1, y1), mx = (x0 + x1) / 2, dy0 = y0 + 8;
  for (var k = 0; k < 4; k++) sc.add(boxP(mx - 5, y0 + k * 2, -WD, mx + 5, y0 + k * 2 + 2, 2.5 - k * 0.5, topSide(k & 1 ? P.concrete2 : P.concrete, P.concrete2), b));
  sc.add(boxP(x0 + 2, dy0, 0.5, x1 - 2, y1, 1.5, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? (Math.floor(v) % 3 === 0 ? P.wood2 : P.wood) : P.wood2); }, b));
  for (var px = x0 + 2; px <= x1 - 3; px += 9) for (var py = dy0; py <= y1 - 1; py += y1 - 1 - dy0) sc.add(boxP(px, py, -WD, px + 1, py + 1, 0.5, flat(P.wood2), b));
  var hx0 = x0 + 6, hx1 = x1 - 6, hy0 = y1 - 11, hy1 = y1 - 2, wall = C('#e8dcc8');
  sc.add(boxP(hx0, hy0, 1.5, hx1, hy1, 10, function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if ((ui % 4) === 0) setA(o, mul(wall, 0.9));
    if (fc.f === 'R' && vi < 6 && Math.abs(u - fc.Lu / 2) < 2) setE(o, 7, P.warm, 0.4); else if (fc.f === 'R' && vi < 6 && Math.abs(u - fc.Lu / 2) < 3) setA(o, P.wood2);
  }, b));
  sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, 10, 0.6, undefined, tileMat(), b));
  for (var ly = y0 + 1; ly < y1 - 12; ly += 6) { addLamp(sc, mx - 7, ly); addLamp(sc, mx + 6, ly); }
  return b;
}
function pierDeck(sc, a, b2, wide) {
  var x0 = Math.min(a[0], b2[0]) - wide / 2, x1 = Math.max(a[0], b2[0]) + wide / 2, y0 = Math.min(a[1], b2[1]) - wide / 2, y1 = Math.max(a[1], b2[1]) + wide / 2;
  sc.add(boxP(x0, y0, 0, x1, y1, 1, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? ((Math.floor(fc.f === 'T' ? (x1 - x0 > y1 - y0 ? u : v) : u) % 3 === 0) ? P.wood2 : P.wood) : P.wood2); }));
  var len = Math.max(x1 - x0, y1 - y0);
  for (var k = 0; k <= len; k += 10) { var px = x1 - x0 > y1 - y0 ? x0 + k : x0, py = x1 - x0 > y1 - y0 ? y0 : y0 + k; sc.add(boxP(px, py, -WD, px + 1, py + 1, 0, flat(P.wood2))); sc.add(boxP(px + (x1 - x0 > y1 - y0 ? 0 : x1 - x0 - 1), py + (x1 - x0 > y1 - y0 ? y1 - y0 - 1 : 0), -WD, px + 1 + (x1 - x0 > y1 - y0 ? 0 : x1 - x0 - 1), py + 1 + (x1 - x0 > y1 - y0 ? y1 - y0 - 1 : 0), 0, flat(P.wood2))); }
}
function plane(sc, X, Y, along) {
  var white = C('#f2f2f4'), blue = C('#3b5fa8');
  if (along === 'X') { sc.add(boxP(X - 14, Y - 2, 2, X + 14, Y + 2, 6, function (o, fc, u, v) { setA(o, white); if (fc && fc.f === 'L' && Math.floor(v) === 2 && Math.floor(u) % 2) setA(o, C('#9fb7d6')); })); sc.add(boxP(X - 4, Y - 14, 3, X + 2, Y + 14, 4, flat(white))); sc.add(boxP(X - 14, Y - 1, 6, X - 9, Y + 1, 12, flat(blue))); }
  else { sc.add(boxP(X - 2, Y - 14, 2, X + 2, Y + 14, 6, function (o, fc, u, v) { setA(o, white); if (fc && fc.f === 'R' && Math.floor(v) === 2 && Math.floor(u) % 2) setA(o, C('#9fb7d6')); })); sc.add(boxP(X - 14, Y - 4, 3, X + 14, Y + 2, 4, flat(white))); sc.add(boxP(X - 1, Y - 14, 6, X + 1, Y - 9, 12, flat(blue))); }
}
function hangar(sc, x0, y0, x1, y1, seed) {
  var b = sc.bld({ name: 'Terminal' }, x0, y0, x1, y1), H = 16;
  sc.add(boxP(x0, y0, 0, x1, y1, H, function (o, fc, u, v) { setA(o, C('#dcd8d0')); if (!fc) return; if (fc.f === 'T') { roofTop(o, fc, u, v, b, C('#eceae4')); return; } var vi = Math.floor(v); if (vi >= 3 && vi < 12 && Math.floor(u) % 6) { setA(o, vi === 11 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, C('#fff1d6'), 0); } }, b));
  return b;
}
