// Miami Sweet: the big one-offs at their real locations: the ballpark in Little Havana, the arena
// on the bay, the Freedom Tower, the racetrack in Hialeah with its flamingo lake, the speedway at
// Homestead, the mall at Dadeland, two campuses, a hospital, the football stadium up in Miami
// Gardens, the Biltmore's tower, water towers, radio masts out in the Everglades, and the elevated
// Metrorail line. Scenery, not places: they claim their ground before the streets are laid.

// [width, depth] in iso units, the ground they stand on, and the builder.
function featureSpec(f) {
  switch (f.kind) {
    case 'ballpark': return { w: 168, d: 132, ground: 12, make: ballpark };
    case 'arena': return { w: 84, d: 78, ground: 12, make: arena };
    case 'freedom_tower': return { w: 34, d: 34, ground: 12, make: giraldaTower };
    case 'racetrack': return { w: 210, d: 144, ground: 3, make: racetrack };
    case 'speedway': return { w: 216, d: 150, ground: 3, make: speedway };
    case 'mall': return { w: 150, d: 120, ground: 9, make: mall };
    case 'campus': return { w: 138, d: 132, ground: 3, make: campus };
    case 'hospital': return { w: 90, d: 78, ground: 12, make: hospital };
    case 'football': return { w: 180, d: 150, ground: 9, make: footballStadium };
    case 'biltmore': return { w: 96, d: 78, ground: 3, make: biltmore };
    case 'water_tower': return { w: 18, d: 30, ground: 3, make: function (sc, x0, y0, x1, y1, f) { return waterTower(sc, (x0 + x1) / 2, (y0 + y1) / 2, f.name); } };
    case 'radio': return { w: 20, d: 20, ground: 23, free: 0.5, make: radioMast };
  }
  return null;
}

function ring(sc, cx, cy, rx, ry, inner, code, inside) {
  for (var y = Math.floor(cy - ry); y < cy + ry; y++) for (var x = Math.floor(cx - rx); x < cx + rx; x++) {
    var dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry, d = dx * dx + dy * dy;
    if (d < 1 && d >= inner) sc.g[y * sc.W + x] = code; else if (d < inner && inside !== undefined) sc.g[y * sc.W + x] = inside;
  }
}
function palmsRound(sc, x0, y0, x1, y1, gap, seed) {
  var r = rngf(seed);
  for (var x = x0 + 4; x < x1 - 2; x += gap) { addPalm(sc, x, y0 + 3, 20 + Math.floor(r() * 8), Math.floor(r() * 999)); addPalm(sc, x, y1 - 3, 20 + Math.floor(r() * 8), Math.floor(r() * 999)); }
  for (var y = y0 + 4 + gap; y < y1 - 2 - gap; y += gap) { addPalm(sc, x0 + 3, y, 20 + Math.floor(r() * 8), Math.floor(r() * 999)); addPalm(sc, x1 - 3, y, 20 + Math.floor(r() * 8), Math.floor(r() * 999)); }
}

// A ballpark with its roof closed: a great white hall, ribbed walls, a glass wall over left field.
function ballpark(sc, x0, y0, x1, y1) {
  var b = sc.bld({ name: 'Ballpark' }, x0 + 12, y0 + 12, x1 - 12, y1 - 12), H = 34, wall = C('#d9dde2');
  sc.add(boxP(x0 + 12, y0 + 12, 0, x1 - 12, y1 - 12, H, function (o, fc, u, v) {
    var ui = Math.floor(u), vi = Math.floor(v); setA(o, wall); if (!fc) return;
    if (fc.f === 'T') { var band = Math.floor(v / 18) % 3; setA(o, band === 1 ? C('#c7cdd3') : (ui % 9 === 0 ? C('#e6e9ec') : C('#f2f4f6'))); return; }
    if (vi < 2) { setA(o, mul(wall, 0.8)); return; }
    if (fc.f === 'R' && vi > 6 && vi < H - 4 && ui > fc.Lu * 0.55 && ui < fc.Lu - 6) { setA(o, (ui + vi) % 7 === 0 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 12, C('#d4ecff'), 0); return; }
    if (ui % 6 === 0) { setA(o, C('#b5bcc4')); return; }
    if (vi > H - 8 && vi < H - 4) { setA(o, C('#2f6fa8')); setE(o, 12, C('#7fd0ff'), 0); }
  }, b));
  sc.add(boxP(x0 + 6, y0 + 40, 0, x0 + 12, y1 - 40, 6, topSide(C('#e6e1d6'), C('#c9c3b8')), b));
  palmsRound(sc, x0, y0, x1, y1, 14, 3101);
  for (var n = 0; n < 6; n++) addLamp(sc, x0 + 4 + n * 30, y1 - 2);
  return b;
}
// The arena on the bay: a broad low hall under a curving white roof, a glass front and a big screen.
function arena(sc, x0, y0, x1, y1) {
  var b = sc.bld({ name: 'Arena' }, x0 + 6, y0 + 6, x1 - 6, y1 - 6), H = 18, wall = C('#3a4a6a');
  sc.add(boxP(x0 + 6, y0 + 6, 0, x1 - 6, y1 - 6, H, function (o, fc, u, v) {
    var ui = Math.floor(u), vi = Math.floor(v); setA(o, wall); if (!fc) return;
    if (vi < 8) { setA(o, P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); if (ui % 5 === 0) setA(o, C('#2a3550')); return; }
    if (fc.f === 'L' && vi >= 9 && vi < 16 && ui > fc.Lu * 0.3 && ui < fc.Lu * 0.7) { setA(o, [C('#ff4fa6'), C('#40f0ff'), C('#f2c14e')][((ui >> 2) + (vi >> 1)) % 3]); setE(o, 4, [P.pink, P.cyan, P.warm][((ui >> 2) + (vi >> 1)) % 3], hh(ui, vi, 5)); }
  }, b));
  sc.add(hipP(x0 + 4, y0 + 4, x1 - 4, y1 - 4, H, 0.28, undefined, function (o, fc, u) { setA(o, (Math.floor(u) % 8 === 0) ? C('#d9dde2') : C('#f4f6f8')); }, b));
  palmsRound(sc, x0, y0, x1, y1, 12, 3201);
  return b;
}
// A tall cream tower with a stepped top and a little domed lantern, after the Giralda.
function giraldaTower(sc, x0, y0, x1, y1, f, opt) {
  opt = opt || {};
  var b = sc.bld({ name: opt.name || 'Freedom Tower' }, x0 + 4, y0 + 4, x1 - 4, y1 - 4), wall = opt.wall || C('#efe0c4'), H = opt.height || 66;
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, base = opt.base || 14, half = 6;
  if (!opt.noBase) sc.add(boxP(x0 + 3, y0 + 3, 0, x1 - 3, y1 - 3, base, windowed(b, wall, 7, { cw: 5 }), b));
  sc.add(boxP(cx - half, cy - half, 0, cx + half, cy + half, H, windowed(b, wall, 7, { cw: 4, band: mul(wall, 0.9) }), b));
  sc.add(boxP(cx - half + 1.5, cy - half + 1.5, H, cx + half - 1.5, cy + half - 1.5, H + 9, function (o, fc, u, v) { setA(o, wall); if (fc && fc.f !== 'T' && Math.floor(v) % 9 >= 3 && Math.floor(v) % 9 < 7 && Math.floor(u) % 3 === 1) setA(o, C('#5a4a3a')); }, b));
  sc.add(boxP(cx - 2.5, cy - 2.5, H + 9, cx + 2.5, cy + 2.5, H + 15, flat(wall), b));
  sc.add(hipP(cx - 3, cy - 3, cx + 3, cy + 3, H + 15, 1.3, undefined, tileMat(), b));
  sc.add(boxP(cx - 0.4, cy - 0.4, H + 18.5, cx + 0.4, cy + 0.4, H + 23, flat(C('#d9b860'), 11, C('#ffe9a8'), 0), b));
  return b;
}
// The racetrack: a dirt oval round the turf, a lake in the infield with flamingos, a grandstand.
var FLAMINGO = null;
function flamingoSprite() { if (FLAMINGO) return FLAMINGO; var sp = new Spr(3, 5, 1, 4), pk = C('#ff8fb3'); sp.p(1, 0, pk); sp.p(0, 1, pk); sp.p(1, 1, pk); sp.p(2, 1, pk); sp.p(1, 2, C('#e86f98')); sp.p(1, 3, C('#d06a8a')); sp.p(1, 4, C('#d06a8a')); FLAMINGO = sp; return sp; }
function racetrack(sc, x0, y0, x1, y1) {
  var cx = (x0 + x1) / 2 + 12, cy = (y0 + y1) / 2, rx = (x1 - x0) / 2 - 30, ry = (y1 - y0) / 2 - 10;
  ring(sc, cx, cy, rx, ry, 0.78, 30, 28);
  ring(sc, cx, cy, rx * 0.86, ry * 0.86, 0.88, 3);
  ring(sc, cx + 6, cy, rx * 0.45, ry * 0.4, -1, 0);
  var b = sc.bld({ name: 'Racetrack' }, x0 + 2, y0 + 10, x0 + 26, y1 - 10), wall = C('#f4f1ea');
  for (var t = 0; t < 4; t++) sc.add(boxP(x0 + 4 + t * 4, y0 + 14, 0, x0 + 26, y1 - 14, 4 + t * 4, topSide(t === 3 ? C('#2f8f6a') : C('#c9c3b8'), wall), b));
  sc.add(shedX(x0 + 2, y0 + 12, y1 - 12, 24, 22, -0.1, 1.2, topSide(C('#2f8f6a'), C('#3f9c7a')), b));
  for (var k = 0; k < 9; k++) { var a = k / 9 * Math.PI * 2, X = cx + 6 + Math.cos(a) * rx * 0.47, Y = cy + Math.sin(a) * ry * 0.42; sc.sprites.push({ sp: flamingoSprite(), X: X, Y: Y, oid: b.oid }); }
  for (var p = 0; p < 10; p++) addPalm(sc, x1 - 4, y0 + 8 + p * 13, 22 + (p % 4) * 2, 3300 + p);
  return b;
}
// The speedway: a banked asphalt oval, grandstands along the back straight, garages in the infield.
function speedway(sc, x0, y0, x1, y1) {
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2 + 10, rx = (x1 - x0) / 2 - 8, ry = (y1 - y0) / 2 - 26;
  ring(sc, cx, cy, rx, ry, 0.8, 5, 28);
  ring(sc, cx, cy, rx * 0.9, ry * 0.9, 0.985, 10);
  var b = sc.bld({ name: 'Speedway' }, x0 + 30, y0 + 2, x1 - 30, y0 + 24), seats = C('#9aa0a8');
  for (var t = 0; t < 5; t++) sc.add(boxP(x0 + 30, y0 + 4 + t * 3, 0, x1 - 30, y0 + 20, 4 + t * 4, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? (Math.floor(u) % 3 ? seats : C('#d8392f')) : C('#c9c3b8')); }, b));
  sc.add(boxP(x0 + 30, y0 + 2, 24, x1 - 30, y0 + 10, 25, topSide(C('#f4f2ee'), C('#d9d4c8')), b));
  for (var g = 0; g < 8; g++) sc.add(boxP(cx - 50 + g * 13, cy - 6, 0, cx - 40 + g * 13, cy + 6, 7, windowed(b, C('#e6e1d6'), 7, { cw: 3 }), b));
  for (var n = 0; n < 5; n++) addLamp(sc, x0 + 40 + n * 34, y0 + 26);
  return b;
}
// A mall: three department-store anchors joined by a skylit concourse, with garages and car parks.
function mall(sc, x0, y0, x1, y1) {
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, b = sc.bld({ name: 'Mall' }, cx - 50, cy - 36, cx + 50, cy + 36);
  var anchors = [[cx - 54, cy - 34, cx - 22, cy - 4, C('#d9c8b4')], [cx + 14, cy - 34, cx + 50, cy - 2, C('#c9d6e0')], [cx - 20, cy + 8, cx + 18, cy + 38, C('#e6d6c8')]];
  anchors.forEach(function (a, n) { sc.add(boxP(a[0], a[1], 0, a[2], a[3], 20, function (o, fc, u, v) { setA(o, a[4]); if (!fc) return; if (fc.f === 'T') { setA(o, C('#cfc8bc')); return; } if (Math.floor(v) >= 15 && Math.floor(v) < 18) setA(o, [C('#b8423c'), C('#2f6fa8'), C('#2f8f6a')][n]); if (Math.floor(v) < 6 && Math.abs(u - fc.Lu / 2) < 4) { setA(o, P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); } }, b)); });
  sc.add(boxP(cx - 22, cy - 14, 0, cx + 14, cy + 8, 13, function (o, fc, u, v) { setA(o, C('#efe9dd')); if (fc && fc.f === 'T' && Math.floor(v) % 6 < 2) { setA(o, P.glassHi); o.fl |= GLASS; } }, b));
  parkingGarage(sc, x0 + 4, y0 + 4, x0 + 34, y0 + 40, { seed: 3401 });
  parkingGarage(sc, x1 - 34, y1 - 40, x1 - 4, y1 - 4, { seed: 3402 });
  for (var y = y0 + 6; y < y1 - 6; y += 13) for (var x = x0 + 4; x < x1 - 4; x += 7) { var i = (y | 0) * sc.W + (x | 0); if (sc.g[i] !== 9 || x > cx - 58 && x < cx + 54 && y > cy - 38 && y < cy + 42 || x < x0 + 36 && y < y0 + 42 || x > x1 - 36 && y > y1 - 42) continue; sc.fill(x, y, x + 1, y + 6, 10); if (hh(x, y, 35) < 0.5) addParked(sc, x + 3.5, y + 3, 'Y', 1, CARS[(hh(x, y, 36) * CARS.length) | 0], { lights: false }); }
  return b;
}
// A university campus: modern halls round a green quad, a lake, a field and a garage.
function campus(sc, x0, y0, x1, y1) {
  var b = sc.bld({ name: 'Campus' }, x0, y0, x1, y1), r = rngf((x0 * 7 + y0) | 0), cx = (x0 + x1) / 2, cy = (y0 + y1) / 2;
  sc.fill(cx - 24, cy - 20, cx + 24, cy + 20, 14);
  var halls = [[x0 + 6, y0 + 6, x0 + 48, y0 + 30], [x0 + 56, y0 + 6, x0 + 96, y0 + 28], [x0 + 6, y0 + 38, x0 + 30, y0 + 86], [x1 - 34, y0 + 36, x1 - 6, y0 + 80], [x0 + 40, y1 - 34, x0 + 86, y1 - 8]];
  halls.forEach(function (h, n) {
    if (n === 1) glassTower(sc, h[0], h[1], h[2], h[3], { floors: 8, seed: 3500 + n });
    else apartment(sc, h[0], h[1], h[2], h[3], { seed: 3500 + n, floors: 3 + (n % 3), wall: [C('#e9d8c0'), C('#d9e2e6'), C('#e6dccb'), C('#efe4d0'), C('#d6dde6')][n] });
  });
  ring(sc, x1 - 30, y1 - 26, 24, 18, -1, 0);
  parkingGarage(sc, x1 - 40, y0 + 4, x1 - 4, y0 + 30, { seed: 3510 });
  for (var k = 0; k < 14; k++) addTree(sc, cx - 22 + r() * 44, cy - 18 + r() * 36, 5 + Math.floor(r() * 3), Math.floor(r() * 99));
  return b;
}
// A hospital: a white tower with blue bands, a lower wing, a helipad on the roof.
function hospital(sc, x0, y0, x1, y1) {
  var b = sc.bld({ name: 'Hospital' }, x0 + 4, y0 + 4, x1 - 4, y1 - 4), wall = C('#f2f4f6'), band = C('#3a7fc0');
  sc.add(boxP(x0 + 4, y0 + 30, 0, x1 - 30, y1 - 4, 22, windowed(b, wall, 7, { band: band, cw: 5 }), b));
  sc.add(boxP(x0 + 4, y0 + 4, 0, x0 + 40, y0 + 32, 62, windowed(b, wall, 7, { band: band, cw: 4 }), b));
  sc.add(boxP(x0 + 12, y0 + 10, 62, x0 + 32, y0 + 26, 62.4, function (o, fc, u, v) { var ui = Math.floor(u), vi = Math.floor(v); setA(o, C('#5a6070')); var hx = ui - 6, hy = vi - 4; if (hx >= 0 && hx < 8 && hy >= 0 && hy < 8 && (hx < 2 || hx > 5 || (hy >= 3 && hy < 5))) setA(o, C('#f4f2ee')); }, b));
  parkingGarage(sc, x1 - 28, y0 + 4, x1 - 4, y1 - 4, { seed: 3601 });
  return b;
}
// The football stadium: stands all round the field under a ring of white canopy, car parks beyond.
function footballStadium(sc, x0, y0, x1, y1) {
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, b = sc.bld({ name: 'Stadium' }, cx - 70, cy - 56, cx + 70, cy + 56), stand = C('#e8574a'), conc = C('#ece8e0');
  sc.fill(cx - 34, cy - 22, cx + 34, cy + 22, 28);
  for (var x = cx - 30; x <= cx + 30; x += 6) sc.fill(x, cy - 22, x + 0.6, cy + 22, 10);
  var t, th = 5;
  for (t = 0; t < 6; t++) {
    var o = 4 + t * th, h = 4 + t * 5, mat = topSide(t % 2 ? stand : mul(stand, 0.85), conc);
    sc.add(boxP(cx - 34 - o, cy - 22 - o, 0, cx + 34 + o, cy - 22 - o + th, h, mat, b));
    sc.add(boxP(cx - 34 - o, cy + 22 + o - th, 0, cx + 34 + o, cy + 22 + o, h, mat, b));
    sc.add(boxP(cx - 34 - o, cy - 22 - o, 0, cx - 34 - o + th, cy + 22 + o, h, mat, b));
    sc.add(boxP(cx + 34 + o - th, cy - 22 - o, 0, cx + 34 + o, cy + 22 + o, h, mat, b));
  }
  var oc = 4 + 6 * th, top = 36;
  [[cx - 34 - oc, cy - 22 - oc, cx + 34 + oc, cy - 22 - oc + 10], [cx - 34 - oc, cy + 22 + oc - 10, cx + 34 + oc, cy + 22 + oc], [cx - 34 - oc, cy - 22 - oc, cx - 34 - oc + 10, cy + 22 + oc], [cx + 34 + oc - 10, cy - 22 - oc, cx + 34 + oc, cy + 22 + oc]].forEach(function (c) { sc.add(boxP(c[0], c[1], top, c[2], c[3], top + 1.5, topSide(C('#f4f6f8'), C('#d9dde2')), b)); });
  for (var k = 0; k < 8; k++) { var a = k / 8 * Math.PI * 2; sc.add(boxP(cx + Math.cos(a) * (34 + oc) - 1, cy + Math.sin(a) * (22 + oc) - 1, 0, cx + Math.cos(a) * (34 + oc) + 1, cy + Math.sin(a) * (22 + oc) + 1, top, flat(C('#c9ccd1')), b)); }
  return b;
}
// The Biltmore: a long hotel under barrel tile, its Giralda tower over the middle, the pool in front.
function biltmore(sc, x0, y0, x1, y1) {
  var wall = C('#f0d8b8'), b = sc.bld({ name: 'Biltmore' }, x0 + 6, y0 + 6, x1 - 30, y1 - 6);
  sc.add(boxP(x0 + 6, y0 + 6, 0, x1 - 30, y0 + 26, 30, windowed(b, wall, 7, { cw: 5 }), b));
  sc.add(hipP(x0 + 5, y0 + 5, x1 - 29, y0 + 27, 30, 0.45, undefined, tileMat(), b));
  sc.add(boxP(x0 + 6, y0 + 26, 0, x0 + 26, y1 - 6, 22, windowed(b, wall, 7, { cw: 5 }), b));
  sc.add(hipP(x0 + 5, y0 + 25, x0 + 27, y1 - 5, 22, 0.45, undefined, tileMat(), b));
  giraldaTower(sc, x0 + 30, y0 + 4, x0 + 64, y0 + 30, null, { name: 'Biltmore tower', wall: wall, height: 70, noBase: true });
  sc.add(boxP(x1 - 26, y0 + 30, 0, x1 - 6, y1 - 10, 0.5, poolMat, b));
  palmsRound(sc, x0, y0, x1, y1, 11, 3701);
  return b;
}
// A radio mast in the sawgrass: a lattice in red and white bands, lights blinking at the top.
function radioMast(sc, x0, y0, x1, y1) {
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, b = sc.bld({ name: 'Radio mast' }, cx - 2, cy - 2, cx + 2, cy + 2), H = 110;
  sc.add(boxP(cx - 1.5, cy - 1.5, 0, cx + 1.5, cy + 1.5, H, function (o, fc, u, v) { var vi = Math.floor(v); setA(o, Math.floor(vi / 11) % 2 ? C('#e8574a') : C('#f4f2ee')); if (fc && fc.f !== 'T' && (Math.floor(u) + vi) % 2) setA(o, mul([o.r, o.g, o.b], 0.7)); }, b));
  sc.add(boxP(cx - 1, cy - 1, H, cx + 1, cy + 1, H + 2, flat(C('#ff3b3b'), 9, P.red, 0.4), b));
  sc.add(boxP(cx - 1, cy - 1, H / 2, cx + 1, cy + 1, H / 2 + 1, flat(C('#ff3b3b'), 9, P.red, 0.9), b));
  sc.add(boxP(cx - 5, cy + 5, 0, cx + 3, cy + 11, 6, windowed(b, C('#d9d4c8'), 6, { cw: 4 }), b));
  return b;
}
// The elevated railway: a concrete deck on piers along its line, stations with canopies, a train.
// The ground under it is kept as a strip of grass and path, as under the real line.
function viaduct(sc, path, stations, g, bar, W, H) {
  var b = sc.bld({ name: 'Metrorail' }, 0, 0, 1, 1), deck = C('#c9c4bb'), side = C('#b3ada3'), cum = [0];
  for (var k = 1; k < path.length; k++) cum.push(cum[k - 1] + Math.hypot(path[k][0] - path[k - 1][0], path[k][1] - path[k - 1][1]));
  var total = cum[cum.length - 1];
  function at(s) { var i = 1; while (i < cum.length - 1 && cum[i] < s) i++; var t = (s - cum[i - 1]) / Math.max(0.001, cum[i] - cum[i - 1]); return [path[i - 1][0] + (path[i][0] - path[i - 1][0]) * t, path[i - 1][1] + (path[i][1] - path[i - 1][1]) * t, path[i][0] - path[i - 1][0], path[i][1] - path[i - 1][1]]; }
  strokePath(g, W, H, path, 12, 14, function (i) { return g[i] >= 2 && g[i] !== 5 && g[i] !== 6; }, bar);
  for (var s = 0; s < total; s += 2) { var p = at(s); sc.add(boxP(p[0] - 2.5, p[1] - 2.5, 13, p[0] + 2.5, p[1] + 2.5, 15, topSide(deck, side), b)); }
  for (var s2 = 0; s2 < total; s2 += 16) { var q = at(s2); sc.add(boxP(q[0] - 1, q[1] - 1, 0, q[0] + 1, q[1] + 1, 13, flat(C('#a9a39a')), b)); }
  (stations || []).forEach(function (f, n) {
    var st = at(f * total), along = Math.abs(st[2]) >= Math.abs(st[3]), hx = along ? 14 : 5, hy = along ? 5 : 14;
    sc.add(boxP(st[0] - hx, st[1] - hy, 12, st[0] + hx, st[1] + hy, 15, topSide(C('#e6e1d6'), C('#cfc8bc')), b));
    sc.add(boxP(st[0] - hx, st[1] - hy, 20, st[0] + hx, st[1] + hy, 21, topSide(C('#f4f2ee'), C('#2f8f6a')), b));
    [[-1, -1], [1, -1], [-1, 1], [1, 1]].forEach(function (c) { sc.add(boxP(st[0] + c[0] * (hx - 1) - 0.5, st[1] + c[1] * (hy - 1) - 0.5, 15, st[0] + c[0] * (hx - 1) + 0.5, st[1] + c[1] * (hy - 1) + 0.5, 20, flat(C('#d9d4c8')), b)); });
    sc.add(boxP(st[0] - 2, st[1] - 2, 0, st[0] + 2, st[1] + 2, 12, windowed(b, C('#e6e1d6'), 6, { cw: 3 }), b));
    if (n === 4) for (var c2 = 0; c2 < 4; c2++) { var cs = at(f * total + (c2 - 1.5) * 9); sc.add(boxP(cs[0] - 3.5, cs[1] - 3.5, 15, cs[0] + 3.5, cs[1] + 3.5, 20, function (o, fc, u, v) { setA(o, C('#d9dde2')); if (fc && fc.f !== 'T' && Math.floor(v) === 3) { setA(o, P.glass); o.fl |= GLASS; setE(o, 1, P.cool, hh(u, v, 9)); } if (fc && fc.f !== 'T' && Math.floor(v) === 1) setA(o, C('#2f8f6a')); }, b)); }
  });
  return b;
}
