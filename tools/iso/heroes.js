// Miami Sweet: two slices of the map, and everything that moves in them.
var PIN = { sale: { color: C('#ff7a6b'), glyph: '$' }, meet: { color: C('#b48cff'), glyph: 'M' }, garage: { color: C('#f2c14e'), glyph: 'G' }, pickup: { color: C('#58e6b5'), glyph: 'P' } };
function tt(v) { return v * T; }
function roadX(sc, x0, x1, y0, y1) { sc.fill(x0, y0, x1, y1, 5); var c = (x0 + x1) / 2; for (var y = Math.floor(y0); y < y1; y++) if ((y % 12) < 6) sc.fill(c - 0.5, y, c + 0.5, y + 1, 6); }
function roadY(sc, y0, y1, x0, x1) { sc.fill(x0, y0, x1, y1, 5); var c = (y0 + y1) / 2; for (var x = Math.floor(x0); x < x1; x++) if ((x % 12) < 6) sc.fill(x, c - 0.5, x + 1, c + 0.5, 6); }
function zebraOnX(sc, xr0, xr1, y0, y1) { for (var x = Math.floor(xr0); x < xr1; x++) if (x % 4 < 2) sc.fill(x, y0, x + 1, y1, 7); }
function zebraOnY(sc, yr0, yr1, x0, x1) { for (var y = Math.floor(yr0); y < yr1; y++) if (y % 4 < 2) sc.fill(x0, y, x1, y + 1, 7); }

// ---- the two hero buildings ----
function clubAzul(sc, x0, y0, x1, y1, destroyed) {
  return decoHotel(sc, x0, y0, x1, y1, { name: 'Club Azul', place: { id: 'club_azul', title: 'Club Azul', kind: 'Sale', color: PIN.sale.color, glyph: '$' },
    floors: 4, fin: true, finW: 6, sign: 'AZUL', wall: C('#f6f1e6'), trim: C('#4fc3cf'), accent: C('#4fc3cf'), signDay: C('#f6f1e6'), signNeon: C('#a8f6ff'),
    neon: P.pink, neon2: P.cyan, neonBand: P.pink, chamfer: 8, seed: 4242, setback: 10, roof: 'deck', rooftop: 'pool', wash: C('#8fe8ff'), state: destroyed ? 'destroyed' : 'normal', tag: destroyed ? P.tag : null, fire: 0.16 });
}
function nightWindow(sc, x0, y0, x1, y1, destroyed) {
  var b = havanaShop(sc, x0, y0, x1, y1, { name: 'Night Window', place: { id: 'night_window', title: 'Night Window', kind: 'Meet', color: PIN.meet.color, glyph: 'M' },
    floors: 2, wall: C('#f2c45a'), trim: C('#f6efe2'), shutter: C('#3f8f6a'), sign: 'CAFE', signInk: C('#b3332e'), signNeon: C('#ff6fae'), vent: [4, 12], door: [26, 31], mural: true,
    awning: [C('#d8392f'), C('#f6efe2')], awnY: [y1 - 1 - 13, y1 - 1 - 3], seed: 777, setback: 5, state: destroyed ? 'destroyed' : 'normal', tag: destroyed ? P.tag : null, fire: 0 });
  var fx = x1 - 5;
  sc.add(boxP(fx, y1 - 1 - 12, 5, fx + 2, y1 - 1 - 4, 6, topSide(C('#efe6d2'), C('#cfc3a8')), b)); // the walk-up counter
  if (!destroyed) {
    table(sc, x1 - 1.5, y1 - 1 - 20, C('#2f6e5a'), b); table(sc, x1 - 1.5, y1 - 1 - 26, C('#2f6e5a'), b);
    sc.sprites.push({ sp: stringLights(20, 3), X: fx + 4, Y: y1 - 4, Z: 13, oid: b.oid, key: 0.31 });
    sc.shops.push([x1 + 1, y1 - 9, 15, 1.1]);
  } else {
    rubble(sc, fx, y0 + 2, x1, y1 - 1, 18, [C('#2f6e5a'), P.wood, P.concrete, C('#f2c45a'), P.char], 91, b);
    sc.add(boxP(x1 - 4, y1 - 20, 0, x1 - 1, y1 - 16, 1.2, topSide(C('#2f6e5a'), C('#24564a')), b)); // the domino table on its side
    sc.sprites.push({ sp: tapeSprite(26), X: x1 - 0.5, Y: y1 - 1, Z: 0, oid: b.oid });
    sc.smokes.push({ X: (x0 + fx) / 2, Y: (y0 + y1) / 2, Z: b.H + 2, seed: 0.4, light: true });
  }
  return b;
}

// ---- the other places: each tells its story with the same kit as the streets around it ----

// Everything added since a mark belongs to one building, so a place made of several pieces is
// one place: one outline, one pin.
function mark(sc) { return [sc.parts.length, sc.sprites.length]; }
function adopt(sc, b, m) {
  for (var i = m[0]; i < sc.parts.length; i++) { var pt = sc.parts[i]; pt.b = b; pt.oid = b.oid; if (pt.bb[5] > b.top) b.top = pt.bb[5]; }
  for (var j = m[1]; j < sc.sprites.length; j++) if (sc.sprites[j].oid) sc.sprites[j].oid = b.oid;
}
// A sign: a dark panel with letters in tubes on its +X ('R') or +Y ('L') face, cream by day and
// lit at night.
function signBox(sc, b, x0, y0, z0, x1, y1, z1, text, neon, face, panel) {
  panel = panel || C('#2a2534');
  return sc.add(boxP(x0, y0, z0, x1, y1, z1, function (o, fc, u, v) {
    setA(o, panel); if (!fc || fc.f !== face) return;
    var tw = text.length * 4 - 1, tx = Math.floor(u) - Math.floor((fc.Lu - tw) / 2), ty = Math.floor(fc.Lv) - 1 - Math.floor(v) - Math.floor((fc.Lv - 5) / 2);
    if (textPix(text, tx, ty)) { setA(o, C('#f6efe2')); setE(o, 2, neon, b.nk === undefined ? 0.5 : b.nk); }
  }, b));
}
function stripes(c1, c2) { return function (o, fc, u) { var ui = Math.floor(u); setA(o, ((ui >> 1) & 1) ? c1 : c2); if (fc && fc.f === 'E') setA(o, ((ui >> 1) & 1) ? mul(c1, 0.85) : mul(c2, 0.9)); }; }
var STALLS = [[C('#e8574a'), C('#f6efe2')], [C('#2f8f6a'), C('#f6efe2')], [C('#f2a13a'), C('#f6efe2')], [C('#3a6fb0'), C('#f6efe2')]];
var PALM_SIGN = ['...mm...', '.mmmmmm.', 'mm.mm.mm', 'm..tt..m', '...t....', '...t....', '....t...', '....t...', '....t...', '...t....', '...t....', '..tttt..'];

// Palm Arcade: a covered market hall on a plaza. Stall awnings run along both open sides, and a
// sign tower with a neon palm marks it from across the city.
function palmArcade(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Palm Arcade' }, p), x0, y0, x1, y1);
  b.wall = C('#f3e3c6'); b.trim = C('#e2c99c'); b.roof = 'membrane'; b.nk = 0.37;
  var hx0 = x0 + 6, hy0 = y0 + 6, hx1 = x1 - 16, hy1 = y1 - 12, H = 13;
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return;
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.trim); return; }
    var ui = Math.floor(u), vi = Math.floor(v), Lu = Math.floor(fc.Lu);
    if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    if (vi >= H - 2) { setA(o, b.trim); return; }
    if (ui < 2 || ui > Lu - 3) return;
    var cu = (ui - 2) % 9, arch = cu >= 1 && cu <= 6 && (vi < 7 || (vi < 9 && cu >= 2 && cu <= 5) || (vi === 9 && cu >= 3 && cu <= 4));
    if (arch) { if (vi >= 7) { setA(o, P.glassHi); o.fl |= GLASS; } else { setA(o, C('#3a2a30')); setE(o, 7, P.warm, 0); } }
  }, b));
  // a barrel of turquoise roof with skylight ribs, and a fanlight in the gable end
  sc.add(gableP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.6, function (o, fc, u, v) {
    if (!fc) { setA(o, C('#2f9e93')); return; }
    if (fc.f === 'G') { setA(o, b.wall); var c = fc.Lu / 2, d2 = (u - c) * (u - c) / 4 + (v - 0.5) * (v - 0.5); if (d2 < 22 && v > 1) { setA(o, P.glassHi); o.fl |= GLASS; setE(o, 7, P.warm, 0); } else if (d2 < 30 && v > 1) setA(o, b.trim); return; }
    var ui = Math.floor(u); setA(o, ui % 6 === 0 ? C('#a6efe6') : (ui % 6 === 1 ? C('#247f77') : C('#35b3a6')));
  }, b));
  // stalls along both open sides, each under its own colour
  for (var k = 0, yy = hy0 + 2; yy + 7 <= hy1 - 1; yy += 9, k++) {
    var c = STALLS[k % 4]; sc.add(shedX(hx1, yy, yy + 7, 7, 5, 0.45, 1, stripes(c[0], c[1]), b));
    sc.add(boxP(hx1 + 1, yy + 1, 0, hx1 + 3, yy + 6, 3, topSide([C('#f2a13a'), C('#e8574a'), C('#9ccf5a'), C('#f5d34a')][(k + 1) % 4], P.wood2), b));
  }
  for (var k2 = 0, xx = hx0 + 2; xx + 7 <= hx1 - 1; xx += 9, k2++) {
    var c2 = STALLS[(k2 + 2) % 4]; sc.add(shedY(hy1, xx, xx + 7, 7, 5, 0.45, 1, stripes(c2[0], c2[1]), b));
    sc.add(boxP(xx + 1, hy1 + 1, 0, xx + 6, hy1 + 3, 3, topSide([C('#9ccf5a'), C('#f5d34a'), C('#f2a13a'), C('#e8574a')][k2 % 4], P.wood2), b));
  }
  // the sign tower on the corner of the plaza: ARCADE down one face, a palm in tubes on the other
  var tx0 = x1 - 13, ty0 = y1 - 13, tx1 = x1 - 4, ty1 = y1 - 4, TH = 40;
  sc.add(boxP(tx0, ty0, 0, tx1, ty1, TH, function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; if (fc.f === 'T') { setA(o, b.trim); return; }
    var ui = Math.floor(u), vi = Math.floor(v), top = Math.floor(fc.Lv) - 1 - vi;
    if (vi < 1 || top < 2) { setA(o, b.trim); return; }
    if (fc.f === 'R') { if (ui >= 2 && ui <= 6 && top >= 3 && top < 39) { setA(o, C('#2a2534')); if (vtextPix('ARCADE', ui - 3, top - 4)) { setA(o, C('#f6efe2')); setE(o, 2, P.pink, b.nk); } } return; }
    if (fc.f === 'L') { var row = PALM_SIGN[top - 4], ch = row && row[ui]; if (top >= 3 && top < 18 && ui >= 0 && ui < 9) setA(o, C('#2a2534')); if (ch === 'm') { setA(o, C('#bff5d8')); setE(o, 2, P.mint, (b.nk + 0.4) % 1); } else if (ch === 't') { setA(o, C('#f6dcb0')); setE(o, 2, P.warm, (b.nk + 0.4) % 1); } }
  }, b));
  sc.add(hipP(tx0 - 1, ty0 - 1, tx1 + 1, ty1 + 1, TH, 0.9, undefined, flat(C('#35b3a6')), b));
  // the plaza: palms, lamps and lights strung from the tower to the hall
  addPalm(sc, x1 - 4, y0 + 5, 22, 5); addPalm(sc, x0 + 5, y1 - 4, 20, 8); addPalm(sc, hx1 + 9, (hy0 + hy1) / 2, 24, 11);
  addLamp(sc, x1 - 3, (y0 + y1) / 2); addLamp(sc, (x0 + x1) / 2, y1 - 3);
  sc.sprites.push({ sp: stringLights(22, 4), X: hx1 + 1, Y: y1 - 13, Z: 16, oid: b.oid, key: 0.2 });
  sc.shops.push([hx1 + 4, (hy0 + hy1) / 2, 10, 1]); sc.shops.push([(hx0 + hx1) / 2, hy1 + 4, 10, 1]);
  // the vendors' van at the delivery door
  var m = mark(sc); addParked(sc, hx0 + 8, y1 - 5, 'X', 1, C('#f2f0ea'), { van: true }); adopt(sc, b, m);
  return b;
}

// Halo Lobby: a Brickell office tower with a tall glass lobby under a canopy, its name over the
// doors and a ring of light around its crown.
function haloTower(sc, x0, y0, x1, y1, p) {
  var F = 12, b = glassTower(sc, x0, y0, x1, y1, Object.assign({ floors: F, seed: 5151, glassC: C('#2c4a6e'), frame: C('#ece7dc'), crownNeon: C('#ffe9a8') }, p));
  var H = 12 + F * 6, ix0 = x0 + 5, iy0 = y0 + 5, ix1 = x1 - 5, iy1 = y1 - 5, zr = H + 10, gold = C('#ffe9a8');
  var ring = function (o, fc) { setA(o, C('#f4efe2')); if (fc && fc.f !== 'T') { setA(o, P.tube); setE(o, 2, gold, 0.15); } };
  sc.add(boxP(ix0 - 2, iy0 - 2, zr, ix1 + 2, iy0, zr + 2, ring, b)); sc.add(boxP(ix0 - 2, iy1, zr, ix1 + 2, iy1 + 2, zr + 2, ring, b));
  sc.add(boxP(ix0 - 2, iy0, zr, ix0, iy1, zr + 2, ring, b)); sc.add(boxP(ix1, iy0, zr, ix1 + 2, iy1, zr + 2, ring, b));
  [[ix0 - 1, iy0 - 1], [ix1, iy0 - 1], [ix0 - 1, iy1], [ix1, iy1]].forEach(function (q) { sc.add(boxP(q[0], q[1], H, q[0] + 1, q[1] + 1, zr, flat(C('#d9d4c8')), b)); });
  var cy = (y0 + y1) / 2;
  sc.add(shedX(x1 - 1, cy - 10, cy + 10, 11, 7, 0.08, 1.5, topSide(C('#ece7dc'), C('#cfc6b6')), b));
  signBox(sc, b, x1 - 1.5, cy - 9, 12.5, x1 - 0.5, cy + 9, 19, 'HALO', gold, 'R');
  sc.shops.push([x1 + 3, cy, 12, 1.2]);
  table(sc, x1 + 5, cy - 13, C('#4f8a4a'), b); table(sc, x1 + 5, cy + 13, C('#4f8a4a'), b);
  return b;
}

// Marco Wharf: a freight office beside a warehouse, a covered loading bay with a lorry backed in
// and a striped gate on the service road.
function freightDepot(sc, x0, y0, x1, y1, p) {
  var b = warehouse(sc, x0 + 2, y0 + 2, x1 - 26, y1 - 18, Object.assign({ seed: 3131, mural: false, height: 18, lit: true }, p)), m = mark(sc);
  havanaShop(sc, x1 - 24, y0 + 2, x1 - 4, y0 + 24, { floors: 2, sign: 'MARCO', wall: C('#d5dce2'), trim: C('#f2a13a'), signInk: C('#2a2534'), signNeon: C('#ffb15c'), seed: 3132, setback: 3, skirt: false });
  // the loading bay: a canopy along the warehouse's front with a lorry under it
  var ly = y1 - 18;
  sc.add(shedY(ly, x0 + 6, x1 - 30, 12, 9, 0.1, 1.5, function (o, fc, u) { setA(o, Math.floor(u) % 8 === 0 ? C('#f2a13a') : C('#e3ddd2')); if (fc && fc.f === 'E') setA(o, Math.floor(u / 2) % 2 ? C('#f2a13a') : C('#2a2534')); }, b));
  for (var px = x0 + 8; px <= x1 - 32; px += 20) sc.add(boxP(px, ly + 8, 0, px + 1, ly + 9, 11, flat(C('#9a9aa2')), b));
  sc.add(boxP(x0 + 14, ly + 1, 0, x0 + 42, ly + 8, 9, function (o, fc, u, v) { setA(o, Math.floor(u) % 4 === 0 ? C('#c9cfd6') : C('#e6e9ec')); if (fc && fc.f === 'L' && Math.floor(v) < 1) setA(o, C('#26232e')); }, b));
  sc.add(boxP(x0 + 42, ly + 1, 0, x0 + 50, ly + 8, 7, carMat(C('#2f6fa8'), 'R', 'none', true), b));
  sc.add(boxP(x0 + 43, ly + 1.5, 7, x0 + 48, ly + 7.5, 8, cabinMat(C('#2f6fa8')), b));
  // the gate onto the service road
  sc.add(boxP(x1 - 3, y1 - 12, 0, x1 - 2, y1 - 11, 5, flat(C('#2a2534')), b));
  sc.add(boxP(x1 - 3, y1 - 11, 3.5, x1 - 2, y1 - 1, 4.5, function (o, fc, u) { setA(o, Math.floor(u / 2) % 2 ? C('#e8574a') : C('#f6efe2')); }, b));
  addLamp(sc, x1 - 6, y1 - 14); sc.lamps.push([x0 + 30, ly + 6, 12, 0.8]);
  adopt(sc, b, m); b.name = (p && p.name) || 'Marco Wharf';
  return b;
}

// Body Shop: a workshop with its roll-up doors open onto a forecourt of cars waiting for work,
// tyres by the wall and its name on a pole sign for the road.
function bodyShop(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Body Shop' }, p), x0, y0, x1, y1);
  b.wall = C('#c6ccd6'); b.trim = C('#e8574a'); b.roof = 'gravel'; b.nk = 0.61;
  var wx0 = x0 + 4, wy0 = y0 + 4, wx1 = x1 - 24, wy1 = y1 - 4, H = 13, Lu = wy1 - wy0;
  sc.add(boxP(wx0, wy0, 0, wx1, wy1, H, function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.trim); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (vi >= H - 3) { setA(o, vi === H - 2 ? b.trim : C('#f6efe2')); return; }
    if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    if (fc.f === 'R') { var du = (ui - 3) % 12; if (ui >= 3 && ui < Lu - 3 && du < 9 && vi < 9) { var open = Math.floor((ui - 3) / 12) !== 1; if (open) { setA(o, vi === 8 ? C('#6a6470') : C('#2c2832')); if (vi < 7 && du > 1 && du < 7) setE(o, 7, C('#fff1d6'), 0); } else setA(o, vi % 2 ? C('#e98a3a') : C('#cf7430')); } }
    if (fc.f === 'L' && vi >= 4 && vi < 9) { if (textPix('BODY SHOP', ui - Math.floor((fc.Lu - 35) / 2), 8 - vi)) { setA(o, b.trim); setE(o, 2, P.red, b.nk); } }
  }, b));
  // cars waiting on the forecourt, and tyres stacked by the wall
  var m = mark(sc);
  addParked(sc, wx1 + 9, wy0 + 9, 'X', -1, C('#c94d4d'), { lights: false }); addParked(sc, wx1 + 9, wy0 + 21, 'X', -1, C('#e8e1d2'), { lights: false }); addParked(sc, wx1 + 13, wy1 - 8, 'Y', 1, C('#4d78c9'), { lights: false });
  adopt(sc, b, m);
  for (var t = 0; t < 3; t++) sc.add(boxP(wx1 + 1, wy1 - 3 - t * 3, 0, wx1 + 3, wy1 - 1 - t * 3, 2 + (t % 2), topSide(C('#3a3640'), C('#24212b')), b));
  // the pole sign by the road
  sc.add(boxP(x1 - 4, y1 - 4, 0, x1 - 3, y1 - 3, 20, flat(C('#5a5560')), b));
  signBox(sc, b, x1 - 4.5, y1 - 14, 20, x1 - 2.5, y1 + 1, 27, 'AUTO', P.red, 'R', C('#f6efe2'));
  addLamp(sc, x1 - 3, wy0 + 2); sc.shops.push([wx1 + 2, (wy0 + wy1) / 2, 12, 1]);
  return b;
}

// The Lock-Up: two rows of storage units with roll-up doors either side of a driveway, and the
// name lit on the end of the near row.
function lockupYard(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Lock-Up' }, p), x0, y0, x1, y1);
  b.wall = C('#d7d1c6'); b.trim = C('#f2a13a'); b.roof = 'membrane'; b.nk = 0.83;
  var units = function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.trim); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (vi >= 8) { setA(o, b.trim); return; } if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    if (fc.f === 'L') { var du = ui % 8; if (du >= 1 && du <= 6 && vi < 7) setA(o, vi % 2 ? C('#e98a3a') : C('#d27630')); if (du === 0) setA(o, mul(b.wall, 0.9)); }
  };
  var mid = (y0 + y1) / 2;
  sc.add(boxP(x0 + 4, y0 + 4, 0, x1 - 6, mid - 7, 10, units, b));
  sc.add(boxP(x0 + 4, mid + 7, 0, x1 - 6, y1 - 4, 10, units, b));
  signBox(sc, b, x1 - 6, mid + 9, 10, x1 - 5, y1 - 6, 17, 'LOCK-UP', P.warm, 'R');
  for (var lx = x0 + 10; lx < x1 - 6; lx += 22) addLamp(sc, lx, mid + 6);
  return b;
}

// Hotel Mirage: a tall Mid-Beach hotel with a lit porte-cochere over the drive, palms either side.
function mirageHotel(sc, x0, y0, x1, y1, p) {
  var b = midTower(sc, x0, y0, x1 - 12, y1, Object.assign({ floors: 10, sign: 'MIRAGE', seed: 8181 }, p));
  var cy = (y0 + y1) / 2, fx = x1 - 12;
  sc.add(boxP(fx, cy - 10, 9, x1 - 2, cy + 10, 11, function (o, fc, u, v) { setA(o, C('#f6efe2')); if (fc && fc.f !== 'T' && Math.floor(v) === 1) { setA(o, P.tube); setE(o, 2, P.pink, 0.72); } }, b));
  [[x1 - 3, cy - 10], [x1 - 3, cy + 9]].forEach(function (q) { sc.add(boxP(q[0], q[1], 0, q[0] + 1, q[1] + 1, 9, flat(C('#e2d8c6')), b)); });
  addPalm(sc, x1 - 3, cy - 15, 24, 4); addPalm(sc, x1 - 3, cy + 15, 22, 9);
  sc.shops.push([x1 - 6, cy, 10, 1.2]);
  return b;
}

// Starling Estate: a villa on its island with a striped marquee on the lawn for the showcase,
// strung with lights.
function starlingEstate(sc, x0, y0, x1, y1, p) {
  var b = villa(sc, x0, y0, x1, y1, Object.assign({ seed: 6006, big: true }, p));
  var tx0 = x1 - 22, ty0 = y1 - 16, tx1 = x1 - 4, ty1 = y1 - 3;
  sc.add(boxP(tx0, ty0, 0, tx1, ty1, 5, function (o, fc, u, v) { setA(o, C('#f6efe2')); if (fc && fc.f !== 'T' && Math.floor(v) < 4 && (Math.floor(u) % 4) > 0) { setA(o, C('#3a2a30')); setE(o, 7, P.warm, 0); } }, b));
  sc.add(gableP(tx0 - 0.5, ty0 - 0.5, tx1 + 0.5, ty1 + 0.5, 5, 0.7, function (o, fc, u) { if (!fc || fc.f === 'G') { setA(o, C('#f6efe2')); return; } setA(o, (Math.floor(u / 2) & 1) ? C('#f6efe2') : C('#ff8fb3')); }, b));
  sc.sprites.push({ sp: stringLights(18, 3), X: tx0, Y: ty1 + 1, Z: 9, oid: b.oid, key: 0.6 });
  sc.shops.push([(tx0 + tx1) / 2, ty1 + 2, 8, 1.1]);
  return b;
}

// ---- South Beach: Ocean Drive, Lummus Park and the beach ----
function southBeach(opt) {
  opt = opt || {}; var sc = new Scene(28, 26, 'South Beach'), r = rngf(7); sc.birds = 4;
  sc.fill(0, 0, tt(23), tt(26), 4);
  sc.fill(tt(18), 0, tt(23), tt(26), 2);
  sc.fill(tt(23), 0, tt(24.8), tt(26), 1);
  roadX(sc, tt(14), tt(15), 0, tt(26));
  sc.fill(tt(15), 0, tt(15.4), tt(26), 4);
  sc.fill(tt(15.4), 0, tt(18), tt(26), 3);
  for (var y = 0; y < tt(26); y++) { var cx = tt(16.75) + Math.sin(y / 26) * 7; sc.fill(cx - 3, y, cx + 3, y + 1, 8); }
  sc.fill(tt(7), 0, tt(7.75), tt(26), 13);
  [8, 17].forEach(function (yy) { roadY(sc, tt(yy), tt(yy + 1), 0, tt(14)); zebraOnY(sc, tt(yy) - 7, tt(yy) - 2, tt(14), tt(15)); zebraOnX(sc, tt(13.2), tt(13.75), tt(yy), tt(yy + 1)); });
  // Ocean Drive hotels: deco, three to five floors, facing the sea
  var blocksY = [[0.25, 7.75], [9.25, 16.75], [18.25, 25.75]];
  var splits = [[0.25, 2.75, 5.1, 7.75], [9.25, 11.5, 14.5, 16.75], [18.25, 21, 23.4, 25.75]];
  for (var bi = 0; bi < 3; bi++) {
    var s = splits[bi];
    for (var k = 0; k < s.length - 1; k++) {
      var x0 = tt(8), x1 = tt(13.75), y0 = tt(s[k]), y1 = tt(s[k + 1]);
      if (bi === 1 && k === 1) { clubAzul(sc, x0, y0, x1, y1, opt.takeover); continue; }
      decoHotel(sc, x0, y0, x1, y1, { floors: 3 + Math.floor(r() * 3), fin: r() < 0.45, sign: ['SOL', 'MAR', 'LUNA', 'PALMA', 'BREEZE', 'TIDE'][Math.floor(r() * 6)], chamfer: r() < 0.5 ? 6 : 0, setback: 6 + Math.floor(r() * 4), seed: 100 + bi * 10 + k });
    }
  }
  // Collins Avenue backs: taller mid-century hotels and a few deco walk-ups
  var splitsA = [[0.25, 3.6, 7.75], [9.25, 12.9, 16.75], [18.25, 21.8, 25.75]], names = ['TIDES', 'SURF', 'CORAL', 'ATLAS', 'NOVA', 'PEARL'];
  for (var bj = 0; bj < 3; bj++) {
    var sa = splitsA[bj];
    for (var kk = 0; kk < sa.length - 1; kk++) {
      var ax0 = tt(0.25), ax1 = tt(6.75), ay0 = tt(sa[kk]), ay1 = tt(sa[kk + 1]);
      if ((bj + kk) % 3 === 1) decoHotel(sc, ax0, ay0, ax1, ay1, { floors: 4, setback: 4, seed: 300 + bj * 7 + kk, terrace: false, canopy: false });
      else midTower(sc, ax0, ay0, ax1, ay1, { floors: 7 + Math.floor(r() * 6), sign: names[(bj * 2 + kk) % names.length], seed: 500 + bj * 3 + kk });
    }
  }
  // Lummus Park palms and the beach
  for (var py = 0.6; py < 26; py += 1.25) { addPalm(sc, tt(15.9) + r() * 4, tt(py) + r() * 6, 22 + Math.floor(r() * 8), Math.floor(r() * 1000)); if (r() < 0.8) addPalm(sc, tt(17.5) + r() * 5, tt(py + 0.6) + r() * 6, 20 + Math.floor(r() * 9), Math.floor(r() * 1000)); }
  for (var ly = 1; ly < 26; ly += 1.8) { addLamp(sc, tt(15.2), tt(ly) + 4); addLamp(sc, tt(13.85), tt(ly) + 18); }
  for (var ly3 = 1.5; ly3 < 26; ly3 += 3.2) { sc.sprites.push({ sp: lampSprite(false), X: tt(18.15), Y: tt(ly3), key: 0.3 }); sc.lamps.push([tt(18.15) + 1, tt(ly3) - 1, 17, 0.7]); }
  [8, 17].forEach(function (yy) { for (var lx = 1; lx < 14; lx += 2.4) addLamp(sc, tt(lx), tt(yy) - 1); });
  lifeguard(sc, tt(20.4), tt(4.6), C('#ff8fb3'), C('#ffe27a'));
  lifeguard(sc, tt(20.8), tt(13.4), C('#5fd3e0'), C('#f6f1e6'));
  lifeguard(sc, tt(20.3), tt(21.8), C('#ffb15c'), C('#c3a6f2'));
  var uc = [[C('#ff5f7e'), C('#f6f1e6')], [C('#3fb8d6'), C('#f6f1e6')], [C('#ffd23f'), C('#ff7a3f')], [C('#7fe08a'), C('#f6f1e6')]];
  for (var u = 0; u < 22; u++) { var ux = tt(18.7) + r() * tt(3.6), uy = tt(0.5) + r() * tt(25); if (Math.abs(uy - tt(4.6)) < 12 || Math.abs(uy - tt(13.4)) < 12 || Math.abs(uy - tt(21.8)) < 12) continue; var c2 = uc[Math.floor(r() * uc.length)]; sc.sprites.push({ sp: umbrellaSprite(c2[0], c2[1]), X: ux, Y: uy }); sc.add(boxP(ux + 2, uy - 4, 0, ux + 5, uy + 2, 0.4, flat(c2[0]))); }
  // traffic, people, boats
  for (var c = 0; c < 4; c++) sc.cars.push({ axis: 'Y', at: tt(14.28), from: -10, to: tt(26) + 10, dir: -1, speed: 9 + c, phase: c * 110, col: [C('#e8e1d2'), C('#ff6f91'), C('#4fc3cf'), C('#f2c14e')][c] });
  for (var c3 = 0; c3 < 4; c3++) sc.cars.push({ axis: 'Y', at: tt(14.72), from: -10, to: tt(26) + 10, dir: 1, speed: 8 + c3, phase: c3 * 120 + 50, col: [C('#2f2c3a'), C('#c94d4d'), C('#f6f1e6'), C('#7d8fd8')][c3] });
  [8, 17].forEach(function (yy, n) { sc.cars.push({ axis: 'X', at: tt(yy + 0.3), from: -10, to: tt(14), dir: -1, speed: 7, phase: n * 80, col: C('#9fe3cf') }); sc.cars.push({ axis: 'X', at: tt(yy + 0.7), from: -10, to: tt(14), dir: 1, speed: 8, phase: n * 60 + 40, col: C('#ffb15c') }); });
  for (var w = 0; w < 12; w++) sc.walkers.push({ axis: 'Y', at: tt(15.2) + (w % 2) * 2, from: 0, to: tt(26), speed: 3 + r() * 2, phase: r() * 400, dir: w % 2 ? 1 : -1, shirt: [C('#ff6f91'), C('#f6f1e6'), C('#4fc3cf'), C('#f2c14e'), C('#7fe08a')][w % 5], skin: [C('#e8b48a'), C('#a8724c'), C('#f2cfae'), C('#6e4a33')][w % 4] });
  for (var w2 = 0; w2 < 6; w2++) sc.walkers.push({ axis: 'Y', at: tt(19) + r() * tt(3), from: 0, to: tt(26), speed: 1.5 + r(), phase: r() * 400, dir: w2 % 2 ? 1 : -1, shirt: [C('#ff5f7e'), C('#3fb8d6'), C('#ffd23f')][w2 % 3], skin: C('#c98d64') });
  sc.boats.push({ X: tt(26.2), from: -20, to: tt(26) + 20, speed: 4, phase: 120, dir: -1, col: C('#f6f1e6') });
  sc.boats.push({ X: tt(25.3), from: -20, to: tt(26) + 20, speed: 2.5, phase: 300, dir: 1, col: C('#ff8fb3') });
  if (opt.takeover) addParked(sc, tt(14.72), tt(14.6), 'Y', 1, C('#f2f2f2'), { police: true, lights: true });
  return sc;
}

// ---- Little Havana: Calle Ocho, a domino park, a church and a car lot ----
function sunsetMotors(sc, x0, y0, x1, y1) {
  var b = sc.bld({ name: 'Sunset Motors', place: { id: 'sunset_motors', title: 'Sunset Motors', kind: 'Garage', color: PIN.garage.color, glyph: 'G' }, wall: C('#f6f1e6') }, x0, y0, x1, y1);
  sc.fill(x0, y0, x1, y1, 9);
  for (var x = x0 + 4; x < x1 - 30; x += 9) { sc.fill(x, y0 + 4, x + 1, y0 + 14, 10); sc.fill(x, y1 - 30, x + 1, y1 - 20, 10); }
  var ox0 = x1 - 26, oy0 = y0 + 3, ox1 = x1 - 3, oy1 = y0 + 30;
  sc.add(boxP(ox0, oy0, 0, ox1, oy1, 11, function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; var vi = Math.floor(v), ui = Math.floor(u);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, C('#ff9a3c')); return; }
    if (vi >= 9) { setA(o, C('#ff9a3c')); return; }
    if (vi >= 1 && vi < 8 && ui % 6 !== 0) { setA(o, vi === 7 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, C('#fff1cf'), 0); }
  }, b));
  // the pylon sign: a sunset over the word, lit at night
  var px = x0 + 5, py = y1 - 6;
  sc.add(boxP(px, py, 0, px + 2, py + 2, 28, flat(C('#5a5664')), b));
  // a sign board facing the cross street, carrying the sunset and the word
  sc.add(boxP(px - 12, py + 2, 28, px + 14, py + 3, 40, function (o, fc, u, v) {
    setA(o, C('#2a2338')); if (!fc || fc.f !== 'L') return;
    var ui = Math.floor(u), vi = Math.floor(v), d = Math.hypot(u - 13, (v - 5) * 1.25);
    if (vi < 5 && d < 8 && !(vi % 2 === 0 && vi < 4)) { var c = vi < 2 ? C('#ff4f7a') : vi < 4 ? C('#ff8a3c') : C('#ffc84a'); setA(o, c); setE(o, 2, c, 0.27); return; }
    var lx = ui - 1, ly = 10 - vi; if (textPix('SUNSET', lx, ly)) { setA(o, C('#ffe9c2')); setE(o, 2, C('#ffd48a'), 0.61); }
  }, b));
  var cols = [C('#c94d4d'), C('#e8e1d2'), C('#4d78c9'), C('#3f9c7a'), C('#f2c14e'), C('#2f2c3a'), C('#ff8fb3')];
  for (var i = 0; i < 4; i++) { addParked(sc, x0 + 9 + i * 9, y0 + 9, 'Y', 1, cols[i], { lights: false, b: b }); addParked(sc, x0 + 9 + i * 9, y1 - 25, 'Y', 1, cols[(i + 3) % cols.length], { lights: false, b: b }); }
  // bunting between the pylon and the office
  var bl = new Spr(46, 10, 0, 0), bc = [C('#ff4f7a'), C('#ffd23f'), C('#3fb8d6'), C('#7fe08a')];
  for (var k = 0; k <= 44; k++) { var yy = Math.round(4 * (k / 44) * (1 - k / 44) * 4); bl.p(k, yy, C('#3a3644')); if (k % 3 === 0) { var cc = bc[(k / 3) % 4]; bl.p(k, yy + 1, cc); bl.p(k + 1, yy + 1, cc); bl.p(k, yy + 2, cc); } }
  sc.sprites.push({ sp: bl, X: px + 2, Y: py - 1, Z: 25, oid: b.oid });
  sc.shops.push([x0 + 22, y0 + 18, 30, 1.2]);
  sc.add(boxP(px + 18, y0 + 4, 0, px + 19, y0 + 5, 22, flat(C('#5a5664')), b)); sc.add(boxP(px + 17, y0 + 3, 22, px + 20, y0 + 6, 23, flat(C('#e8e4d8'), 7, C('#fff3d6'), 0), b));
  return b;
}
function littleHavana(opt) {
  opt = opt || {}; var sc = new Scene(24, 24, 'Little Havana'), r = rngf(19); sc.birds = 3;
  sc.fill(0, 0, sc.W, sc.H, 4);
  roadX(sc, tt(12), tt(13.25), 0, sc.H);
  roadX(sc, tt(5), tt(5.8), 0, sc.H);
  [6, 15].forEach(function (yy) { roadY(sc, tt(yy), tt(yy + 1), 0, sc.W); zebraOnY(sc, tt(yy) - 7, tt(yy) - 2, tt(12), tt(13.25)); zebraOnX(sc, tt(11.2), tt(11.8), tt(yy), tt(yy + 1)); });
  // Calle Ocho west side: shops facing the street
  var signs = ['FRUTAS', 'BARBER', 'TIENDA', 'SALSA', 'PAN', 'CIGARS', 'FLORES'], sx0 = tt(6), sx1 = tt(12);
  var rows = [[0.25, 2.6], [2.6, 5.75], [7.25, 9.6], [9.6, 12.4], [16.25, 18.8], [18.8, 21.3], [21.3, 23.75]], si = 0;
  for (var k = 0; k < rows.length; k++) {
    var y0 = tt(rows[k][0]), y1 = tt(rows[k][1]);
    havanaShop(sc, sx0, y0, sx1, y1, { floors: 1 + (r() < 0.45 ? 1 : 0), sign: signs[si++ % signs.length], awning: r() < 0.6 ? [[C('#2f8f6a'), C('#d8392f'), C('#3a6fb0'), C('#f2a13a')][Math.floor(r() * 4)], C('#f6efe2')] : null, seed: 40 + k, skirt: r() < 0.7 });
  }
  nightWindow(sc, tt(9.4), tt(12.4), sx1, tt(14.85), opt.takeover);
  // houses on the residential street
  var hy = [[0.25, 2.9], [2.9, 5.75], [7.25, 10], [10, 12.6], [12.6, 14.75], [16.25, 19], [19, 21.4], [21.4, 23.75]];
  for (var h = 0; h < hy.length; h++) havanaHouse(sc, tt(0.25), tt(hy[h][0]), tt(4.75), tt(hy[h][1]), { seed: 60 + h });
  // east side: the car lot, Domino Park, the church and more houses
  sunsetMotors(sc, tt(13.6), tt(0.3), tt(19.4), tt(5.7));
  sc.fill(tt(13.6), tt(7.3), tt(18.4), tt(14.7), 12);
  var pg = { oid: 0 }, pb = sc.bld({ name: 'Domino Park' }, tt(13.6), tt(7.3), tt(18.4), tt(14.7));
  for (var gx = 0; gx < 3; gx++) for (var gy = 0; gy < 2; gy++) { var X = tt(14.4) + gx * 22, Y = tt(8.4) + gy * 40; sc.add(boxP(X, Y, 0, X + 1, Y + 1, 14, flat(C('#f6efe2')), pb)); }
  for (var sl = 0; sl < 12; sl++) { var sly = tt(8.2) + sl * 4; sc.add(boxP(tt(14.2), sly, 14, tt(17.9), sly + 1.2, 15, topSide(C('#efe4cf'), C('#cdbd9e')), pb)); }
  sc.add(boxP(tt(14.2), tt(8.2), 13, tt(14.2) + 1.5, tt(11.2), 14, flat(C('#d9c9a8')), pb)); sc.add(boxP(tt(17.9) - 1.5, tt(8.2), 13, tt(17.9), tt(11.2), 14, flat(C('#d9c9a8')), pb));
  for (var bn = 0; bn < 3; bn++) sc.add(boxP(tt(14) + bn * 24, tt(14.2), 0, tt(14) + bn * 24 + 8, tt(14.2) + 2, 2, topSide(C('#a8794e'), C('#7d5a3a')), pb));
  for (var pt2 = 0; pt2 < 2; pt2++) { var plx = tt(14.4) + pt2 * 50, ply = tt(12.6); sc.add(boxP(plx - 3, ply - 3, 0, plx + 3, ply + 3, 2, topSide(C('#7a5a3e'), C('#d9cfc0')), pb)); addTree(sc, plx, ply, 6, 40 + pt2, pb); }
  for (var tx = 0; tx < 3; tx++) for (var ty = 0; ty < 2; ty++) table(sc, tt(14.9) + tx * 18, tt(8.9) + ty * 22, C('#2f6e5a'), pb);
  sc.sprites.push({ sp: stringLights(40, 4), X: tt(14.3), Y: tt(12.4), Z: 15, oid: pb.oid, key: 0.12 });
  sc.sprites.push({ sp: stringLights(40, 4), X: tt(14.3), Y: tt(13.6), Z: 15, oid: pb.oid, key: 0.55 });
  addPalm(sc, tt(17.6), tt(13.8), 24, 31); addPalm(sc, tt(14.2), tt(14.2), 21, 77); addTree(sc, tt(17.8), tt(8), 7, 3, pb);
  sc.shops.push([tt(16), tt(10), 34, 0.9]);
  // the church: a white nave, terracotta roof and a bell tower
  var cb = sc.bld({ name: 'Church', wall: C('#f4ecdc') }, tt(14), tt(16.3), tt(20), tt(23.5));
  var cm = function (o, fc, u, v) { setA(o, cb.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v); if (fc.f === 'T') { roofTop(o, fc, u, v, cb, cb.wall); return; } if (vi < 1) { setA(o, C('#d6ccb8')); return; } if (vi >= 4 && vi < 12 && (ui % 8) >= 3 && (ui % 8) < 5 && ui > 3 && ui < fc.Lu - 3) { setA(o, vi > 9 ? C('#ff9a6a') : C('#7a4ab0')); o.fl |= GLASS; setE(o, 1, vi > 9 ? C('#ffcf7a') : C('#c79aff'), 0.05); } };
  sc.add(boxP(tt(15), tt(18), 0, tt(20), tt(22.6), 16, cm, cb));
  sc.add(gableP(tt(15) - 1, tt(18) - 1, tt(20) + 1, tt(22.6) + 1, 16, 0.55, tileMat(), cb));
  sc.add(boxP(tt(14.2), tt(16.6), 0, tt(16.6), tt(19), 36, function (o, fc, u, v) { cm(o, fc, u, v); if (fc && fc.f !== 'T' && Math.floor(v) >= 28 && Math.floor(v) < 33 && Math.floor(u) > 3 && Math.floor(u) < fc.Lu - 4) { setA(o, C('#3a2f38')); } }, cb));
  sc.add(hipP(tt(14.2) - 1, tt(16.6) - 1, tt(16.6) + 1, tt(19) + 1, 36, 1.5, undefined, tileMat(), cb));
  var cross = new Spr(5, 8, 2, 7); for (var j = 0; j < 8; j++) cross.p(2, j, C('#f2e6c8')); cross.p(1, 2, C('#f2e6c8')); cross.p(3, 2, C('#f2e6c8'));
  sc.sprites.push({ sp: cross, X: tt(15.4), Y: tt(17.8), Z: 54, oid: cb.oid });
  sc.fill(tt(14), tt(16.3), tt(20), tt(23.5), 12);
  addPalm(sc, tt(19.6), tt(17), 26, 12); addTree(sc, tt(14.6), tt(22.8), 6, 9, cb);
  var ey = [[7.3, 10.2], [10.2, 12.4], [12.4, 14.7], [16.3, 19.4], [19.4, 21.6], [21.6, 23.75], [0.3, 3], [3, 5.7]];
  for (var e = 0; e < ey.length; e++) havanaHouse(sc, tt(e < 6 ? 20.2 : 19.7), tt(ey[e][0]), tt(23.8), tt(ey[e][1]), { seed: 80 + e });
  // street life
  for (var ly = 0.8; ly < 24; ly += 1.9) { addLamp(sc, tt(11.85), tt(ly)); addLamp(sc, tt(13.4), tt(ly) + 15); }
  for (var ly2 = 1.5; ly2 < 24; ly2 += 3) addLamp(sc, tt(5.9), tt(ly2));
  [6, 15].forEach(function (yy) { for (var lx = 1.2; lx < 24; lx += 2.4) addLamp(sc, tt(lx), tt(yy - 0.15)); });
  addPalm(sc, tt(11.75), tt(15.3) - 4, 24, 501); addPalm(sc, tt(11.8), tt(7.6), 22, 502); addPalm(sc, tt(13.5), tt(6.3) - 6, 23, 503);
  for (var pc = 0; pc < 5; pc++) addParked(sc, tt(12.3), tt(1.3 + pc * 4.4) + 6, 'Y', -1, [C('#c94d4d'), C('#4d78c9'), C('#e8e1d2'), C('#3f9c7a'), C('#f2c14e')][pc], { lights: false });
  for (var c = 0; c < 3; c++) sc.cars.push({ axis: 'Y', at: tt(12.95), from: -10, to: tt(24) + 10, dir: 1, speed: 8 + c * 1.5, phase: c * 130, col: [C('#ff8fb3'), C('#2f2c3a'), C('#f6f1e6')][c] });
  [6, 15].forEach(function (yy, n) { sc.cars.push({ axis: 'X', at: tt(yy + 0.3), from: -10, to: tt(24) + 10, dir: -1, speed: 7, phase: n * 90, col: C('#7d8fd8') }); sc.cars.push({ axis: 'X', at: tt(yy + 0.7), from: -10, to: tt(24) + 10, dir: 1, speed: 6.5, phase: n * 70 + 30, col: C('#e8e1d2'), van: n === 1 }); });
  for (var w = 0; w < 10; w++) sc.walkers.push({ axis: 'Y', at: tt(11.7) + (w % 2) * 1.5, from: 0, to: tt(24), speed: 2.5 + r() * 2, phase: r() * 400, dir: w % 2 ? 1 : -1, shirt: [C('#f6f1e6'), C('#ff6f91'), C('#4fc3cf'), C('#f2c14e'), C('#7fe08a')][w % 5], skin: [C('#d9a77e'), C('#8a5a3c'), C('#f0c8a0')][w % 3] });
  sc.rooster = { X: tt(11.6), Y: tt(13.2) };
  if (opt.takeover) addParked(sc, tt(12.95), tt(13.4), 'Y', 1, C('#f2f2f2'), { police: true, lights: true });
  return sc;
}

// A building alone on its lot (the same lot it has on the map), for the reference sheet.
function heroScene(which, destroyed) {
  var club = which === 'club', sc = new Scene(club ? 7.6 : 4.6, club ? 4.6 : 4.4, which); sc.outside = 14; sc.OY = club ? 84 : 64; sc.SH = Math.ceil((sc.W + sc.H) / 2 + sc.OY + 8);
  sc.fill(0, 0, sc.W, sc.H, 4);
  if (club) {
    roadX(sc, tt(6), tt(7), 0, sc.H); sc.fill(tt(7), 0, sc.W, sc.H, 3);
    clubAzul(sc, tt(0.25), tt(0.8), tt(6), tt(3.8), destroyed);
    addPalm(sc, tt(7.25), tt(1.2), 24, 7); addPalm(sc, tt(7.3), tt(3.6), 27, 9); addLamp(sc, tt(5.85), tt(4.2)); addLamp(sc, tt(7.1), tt(2.4));
    if (destroyed) addParked(sc, tt(6.72), tt(2.6), 'Y', 1, C('#f2f2f2'), { police: true });
    else addParked(sc, tt(6.28), tt(3.2), 'Y', -1, C('#ff6f91'), {});
  } else {
    roadX(sc, tt(3.2), tt(4.45), 0, tt(3.25)); roadY(sc, tt(3.25), tt(4.25), 0, sc.W); sc.fill(tt(3.2), tt(3.25), tt(4.45), tt(4.25), 5);
    nightWindow(sc, tt(0.6), tt(0.6), tt(3.2), tt(3.05), destroyed);
    addLamp(sc, tt(3.1), tt(3.15)); addPalm(sc, tt(3.05), tt(0.55), 22, 3); sc.rooster = { X: tt(2.95), Y: tt(2.75) };
    if (destroyed) addParked(sc, tt(3.95), tt(1.6), 'Y', 1, C('#f2f2f2'), { police: true });
    else addParked(sc, tt(3.5), tt(1.4), 'Y', -1, C('#4d78c9'), { lights: false });
  }
  return sc;
}

// ---- things that move ----
function boatParts(X, Y, dir, col) {
  var out = [], L = 14, y0 = Y - L / 2, y1 = Y + L / 2;
  out.push(boxP(X - 3, y0, -WD, X + 3, y1, 0.5, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#d9d2c4') : col); if (fc && fc.f !== 'T' && Math.floor(v) === 0) setA(o, C('#2b4a7a')); }));
  out.push(boxP(X - 2, Y - 2 - dir * 2, 0.5, X + 2, Y + 2 - dir * 2, 3, cabinMat(C('#f6f1e6'))));
  out.push(boxP(X - 0.5, Y - dir * 2, 3, X + 0.5, Y + 1 - dir * 2, 4, flat(C('#f6f1e6'), 6, C('#ffeccc'), 0)));
  return out;
}
function dynamicThings(sc, t, L, parts, sprites) {
  for (var i = 0; i < sc.palms.length; i++) { var p = sc.palms[i], s = Math.sin(t * 0.85 + p.seed * 1.7); sprites.push({ sp: palmSprite(p.h, p.lean, s > 0.55 ? 1 : (s < -0.55 ? 2 : 0), p.seed), X: p.X, Y: p.Y, Z: 0 }); }
  for (var c = 0; c < sc.cars.length; c++) {
    var k = sc.cars[c], len = k.to - k.from, pos = (((k.phase + k.speed * t) % len) + len) % len, v = k.dir > 0 ? k.from + pos : k.to - pos;
    var ps = carParts(k.axis === 'X' ? v : k.at, k.axis === 'X' ? k.at : v, k.axis, k.dir, k.col, { van: k.van }); for (var j = 0; j < ps.length; j++) parts.push(ps[j]);
  }
  for (var b = 0; b < sc.boats.length; b++) {
    var bt = sc.boats[b], bl = bt.to - bt.from, bp = (((bt.phase + bt.speed * t) % bl) + bl) % bl, by = bt.dir > 0 ? bt.from + bp : bt.to - bp;
    var bps = boatParts(bt.X, by, bt.dir, bt.col); for (var m = 0; m < bps.length; m++) parts.push(bps[m]);
    var wk = new Spr(13, 9, 6, 4); for (var q = 0; q < 6; q++) { var off = q + 1; wk.p(6 - off, 4 - (bt.dir > 0 ? -off : off) * 0.5, C('#e9f6ff')); wk.p(6 + off * 0.5, 4 - (bt.dir > 0 ? -off : off) * 0.5 + (q & 1), C('#cfeaf6')); }
    sprites.push({ sp: wk, X: bt.X, Y: by - bt.dir * 9, Z: -WD + 0.1 });
  }
  for (var w = 0; w < sc.walkers.length; w++) {
    var wa = sc.walkers[w], wl = wa.to - wa.from, wp = (((wa.phase + wa.speed * t) % wl) + wl) % wl, wv = wa.dir > 0 ? wa.from + wp : wa.to - wp;
    sprites.push({ sp: walkerSprite(wa.shirt, Math.floor(t * 4 + wa.phase) & 1, wa.skin), X: wa.at, Y: wv, Z: 0 });
  }
  for (var f = 0; f < sc.flags.length; f++) {
    var fl = sc.flags[f], fs = new Spr(6, 8, 0, 7), fr = Math.floor(t * 3 + f) & 1;
    for (var y = 0; y < 8; y++) fs.p(0, y, C('#e8e2d4')); for (var x = 1; x < 5; x++) { fs.p(x, (fr && x > 2) ? 1 : 0, C('#ff4a3a')); fs.p(x, (fr && x > 2) ? 2 : 1, C('#ffd23a')); }
    sprites.push({ sp: fs, X: fl[0] + 3, Y: fl[1] - 3, Z: fl[2] });
  }
  if (sc.rooster) { var rt = Math.floor(t * 1.4) % 5; sprites.push({ sp: roosterSprite(rt === 1 || rt === 3 ? 1 : 0), X: sc.rooster.X + Math.round(Math.sin(t * 0.3) * 3), Y: sc.rooster.Y, Z: 0 }); }
}

