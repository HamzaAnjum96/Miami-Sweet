// Miami Sweet: the parts of Greater Miami around the old city. Each style here lays out its own
// streets and lots instead of the block grid in city.js: curving subdivisions with cul-de-sacs,
// strip malls and lakes in Kendall and Cutler Bay, big wooded lots in Pinecrest, section roads
// and fields in the Redland, sawgrass with tree islands in the Everglades, and mangroves where
// the land runs out into the bay.

// The ground each style starts from, before streets and lots.
var BASE_GROUND = { suburb: 3, estate: 3, farm: 3, wetland: 21, keys: 20 };
var GEN = { suburb: subdivisions, estate: subdivisions, farm: farmland, wetland: wetland, keys: hammock };
var RANCH = [C('#f3ede2'), C('#f2e2c4'), C('#e9d6c8'), C('#dfe8e0'), C('#f0e6d0'), C('#e2dccf'), C('#f4d9c4'), C('#d9e2ec')];
var CARS = [C('#c94d4d'), C('#e8e1d2'), C('#4d78c9'), C('#3f9c7a'), C('#2f2c3a'), C('#f2c14e'), C('#8a8f96')];

function greaterMiami(ctx) {
  ctx.city.districts.forEach(function (d, k) {
    var gen = GEN[STYLE[d.id]];
    if (gen) gen(ctx, d, k, STYLE[d.id], rngf(k * 104729 + 7));
  });
  // where a main road or a canal cut a street plan short: houses backing onto the water, and
  // trees over any stretch of ground still bare
  ctx.city.districts.forEach(function (d, k) {
    var st = STYLE[d.id]; if (st !== 'suburb' && st !== 'estate') return;
    var r = rngf(k * 7349 + 11), est = st === 'estate', box = dBox(ctx, d);
    var build = function (x0, y0, x1, y1) { if (est) estateHouse(ctx, k, x0, y0, x1, y1, r); else suburbHouse(ctx, k, x0, y0, x1, y1, r); };
    ctx.city.waterways.forEach(function (w) { lotsAlong(ctx, k, w.path.map(function (p) { return [p[0] * S, p[1] * S]; }), w.width * S / 2 + 3, est ? 40 : 26, est ? 46 : 30, build, r); });
    for (var y = box[1]; y < box[3]; y += 14) for (var x = box[0]; x < box[2]; x += 14) {
      var X = x + r() * 11, Y = y + r() * 11;
      if (r() > (est ? 0.55 : 0.4) || !openRect(ctx, k, X - 12, Y - 12, X + 12, Y + 12)) continue;
      var gi = ctx.g[(Y | 0) * ctx.W + (X | 0)]; if (gi !== 3 && gi !== 4 && gi !== 20) continue;
      if (r() < 0.25) addPalm(ctx.sc, X, Y, 18 + Math.floor(r() * 9), Math.floor(r() * 1000)); else addTree(ctx.sc, X, Y, 4 + Math.floor(r() * 4), Math.floor(r() * 100));
    }
  });
  mangroves(ctx);
}

// ---- shared helpers ----
function dBox(ctx, d) {
  var xs = d.outline.map(function (p) { return p[0] * S; }), ys = d.outline.map(function (p) { return p[1] * S; });
  return [Math.max(0, Math.floor(Math.min.apply(null, xs))), Math.max(0, Math.floor(Math.min.apply(null, ys))),
    Math.min(ctx.W - 1, Math.ceil(Math.max.apply(null, xs))), Math.min(ctx.H - 1, Math.ceil(Math.max.apply(null, ys)))];
}
// True when every cell of the rect is open ground of district k: no road, water, park, place or lot.
function openRect(ctx, k, x0, y0, x1, y1) {
  var g = ctx.g, bar = ctx.bar, dmap = ctx.dmap, W = ctx.W;
  x0 = Math.floor(x0); y0 = Math.floor(y0); x1 = Math.ceil(x1); y1 = Math.ceil(y1);
  if (x0 < 0 || y0 < 0 || x1 > ctx.W || y1 > ctx.H) return false;
  for (var y = y0; y < y1; y++) for (var x = x0, i = y * W + x0; x < x1; x++, i++) if (dmap[i] !== k || g[i] < 2 || bar[i]) return false;
  return true;
}
function claim(ctx, x0, y0, x1, y1) {
  for (var y = Math.max(0, Math.floor(y0)); y < Math.min(ctx.H, Math.ceil(y1)); y++)
    for (var x = Math.max(0, Math.floor(x0)); x < Math.min(ctx.W, Math.ceil(x1)); x++) ctx.bar[y * ctx.W + x] = 1;
}
// Paints a ground code over the open cells of district k inside a rect.
function paint(ctx, k, x0, y0, x1, y1, code, mark) {
  var g = ctx.g, bar = ctx.bar, dmap = ctx.dmap, W = ctx.W;
  for (var y = Math.max(0, Math.floor(y0)); y < Math.min(ctx.H, Math.ceil(y1)); y++)
    for (var x = Math.max(0, Math.floor(x0)), i = y * W + x; x < Math.min(W, Math.ceil(x1)); x++, i++)
      if (dmap[i] === k && g[i] >= 2 && !bar[i]) { g[i] = code; if (mark) bar[i] = 1; }
}
// A street inside district k, over open ground only, marked so lots keep off it.
function street(ctx, k, path, width, code) {
  var g = ctx.g, bar = ctx.bar, dmap = ctx.dmap;
  strokePath(g, ctx.W, ctx.H, path, width, code === undefined ? 5 : code, function (i) { return dmap[i] === k && g[i] >= 2 && !bar[i]; }, bar);
}
// Rounded rectangle as a closed polyline.
function roundRect(x0, y0, x1, y1, rad) {
  var out = [], c = [[x1 - rad, y0 + rad, -Math.PI / 2], [x1 - rad, y1 - rad, 0], [x0 + rad, y1 - rad, Math.PI / 2], [x0 + rad, y0 + rad, Math.PI]];
  for (var q = 0; q < 4; q++) for (var s = 0; s <= 4; s++) { var a = c[q][2] + s / 4 * Math.PI / 2; out.push([c[q][0] + Math.cos(a) * rad, c[q][1] + Math.sin(a) * rad]); }
  out.push(out[0].slice());
  return out;
}
// Lots either side of a street, front to the street, every `gap` along it.
function lotsAlong(ctx, k, path, half, lot, gap, build, r, sides) {
  var placed = 0, carry = gap * (0.3 + r() * 0.4);
  for (var s = 0; s + 1 < path.length; s++) {
    var a = path[s], b = path[s + 1], dx = b[0] - a[0], dy = b[1] - a[1], L = Math.hypot(dx, dy); if (L < 1) continue;
    var ux = dx / L, uy = dy / L;
    for (var t = carry; t < L; t += gap) {
      var px = a[0] + ux * t, py = a[1] + uy * t;
      for (var side = -1; side <= 1; side += 2) {
        if (sides && sides !== side) continue;
        var nx = -uy * side, ny = ux * side, d = half + 3 + lot / 2, cx = px + nx * d, cy = py + ny * d;
        var x0 = Math.round(cx - lot / 2), y0 = Math.round(cy - lot / 2), x1 = x0 + lot, y1 = y0 + lot + (Math.abs(ny) > Math.abs(nx) ? 0 : 4);
        if (!openRect(ctx, k, x0 - 1, y0 - 1, x1 + 1, y1 + 1)) continue;
        claim(ctx, x0, y0, x1, y1); build(x0, y0, x1, y1, nx, ny); placed++;
      }
    }
    carry = (t - L);
  }
  return placed;
}
// Trees and palms over whatever open ground is left in a rect.
function greenery(ctx, k, x0, y0, x1, y1, step, chance, r, palms) {
  for (var y = y0; y < y1; y += step) for (var x = x0; x < x1; x += step) {
    var X = x + r() * step * 0.8, Y = y + r() * step * 0.8, i = (Y | 0) * ctx.W + (X | 0);
    if (X < 0 || Y < 0 || X >= ctx.W || Y >= ctx.H || ctx.dmap[i] !== k || ctx.g[i] < 2 || ctx.bar[i] || r() > chance) continue;
    if (ctx.g[i] !== 3 && ctx.g[i] !== 20 && ctx.g[i] !== 4) continue;
    if (palms && r() < palms) addPalm(ctx.sc, X, Y, 18 + Math.floor(r() * 9), Math.floor(r() * 1000));
    else addTree(ctx.sc, X, Y, 4 + Math.floor(r() * 4), Math.floor(r() * 100));
  }
}

// ---- suburbs: Kendall, Cutler Bay; estates: Pinecrest ----
// The city is cut into pods between the main roads; each pod is a subdivision of its own: a loop
// round a lake or green, a spine with cul-de-sacs, a curving street, or a strip mall on its parking lot.
function subdivisions(ctx, d, k, st, r) {
  var box = dBox(ctx, d), est = st === 'estate', P = est ? 232 : 184, lot = est ? 40 : 26, gap = est ? 46 : 30;
  for (var py = Math.floor(box[1] / P) * P; py < box[3]; py += P) for (var px = Math.floor(box[0] / P) * P; px < box[2]; px += P) {
    var pr = rngf(hh(px, py, k) * 1e9 | 0), cx = px + P / 2, cy = py + P / 2, ci = (cy | 0) * ctx.W + (cx | 0);
    if (cx < 0 || cy < 0 || cx >= ctx.W || cy >= ctx.H || ctx.dmap[ci] !== k) continue;
    var roadSide = edgeRoad(ctx, px, py, P), t = pr();
    var build = function (x0, y0, x1, y1) { if (est) estateHouse(ctx, k, x0, y0, x1, y1, pr); else suburbHouse(ctx, k, x0, y0, x1, y1, pr); };
    if (!est && roadSide >= 0 && t < 0.14) stripMall(ctx, k, px, py, P, roadSide, pr);
    else if (!est && roadSide >= 0 && t < 0.24) { commercePod(ctx, k, px, py, P, roadSide, pr); var loop0 = roundRect(px + 70, py + 70, px + P - 30, py + P - 30, 12); street(ctx, k, loop0, 9); lotsAlong(ctx, k, loop0, 4.5, lot, gap, build, pr); }
    else if (!est && t > 0.95) civicPod(ctx, k, px, py, P, pr);
    else if (!est && t > 0.86) townPod(ctx, k, px, py, P, pr);
    else if (t < 0.5) {
      var m = est ? 46 : 36, loop = roundRect(px + m, py + m, px + P - m, py + P - m, 16);
      street(ctx, k, loop, est ? 8 : 9);
      var mid = [[px + P / 2, py + m], [px + P / 2, py]], side = pr() < 0.5 ? 0 : 1;
      if (side) mid = [[px + m, py + P / 2], [px, py + P / 2]];
      street(ctx, k, mid, est ? 8 : 9);
      var inner = [px + m + lot + 6, py + m + lot + 6, px + P - m - lot - 6, py + P - m - lot - 6];
      if (!est && pr() < 0.45 && inner[2] - inner[0] > 24) lake(ctx, k, inner[0] + 4, inner[1] + 4, inner[2] - 4, inner[3] - 4, pr);
      lotsAlong(ctx, k, loop, 4.5, lot, gap, build, pr);
    } else if (t < 0.8) {
      var cy2 = py + P * (0.35 + pr() * 0.3), spine = [[px, cy2], [px + P * 0.8, cy2 + (pr() - 0.5) * 20]];
      street(ctx, k, spine, est ? 8 : 9);
      var ends = [];
      for (var bx = px + 44; bx < px + P * 0.75; bx += est ? 76 : 58) for (var dir = -1; dir <= 1; dir += 2) {
        var by = cy2 + dir * (est ? 70 : 54), br = [[bx, cy2], [bx + (pr() - 0.5) * 12, by]];
        street(ctx, k, br, est ? 8 : 9); ends.push([br[1][0], br[1][1]]);
        lotsAlong(ctx, k, br, 4.5, lot, gap, build, pr);
      }
      ends.forEach(function (e) { strokePath(ctx.g, ctx.W, ctx.H, [[e[0] - 0.1, e[1]], [e[0] + 0.1, e[1]]], est ? 20 : 18, 5, function (i) { return ctx.dmap[i] === k && ctx.g[i] >= 2 && !ctx.bar[i]; }, ctx.bar); });
      lotsAlong(ctx, k, spine, 4.5, lot, gap, build, pr);
    } else {
      var curve = [], amp = 16 + pr() * 18, ph = pr() * 6;
      for (var s = 0; s <= 12; s++) curve.push([px + s / 12 * P, py + P * 0.5 + Math.sin(ph + s / 12 * Math.PI * 1.6) * amp]);
      street(ctx, k, curve, est ? 8 : 9);
      var c2 = curve.map(function (p) { return [p[0], p[1] - P * 0.3]; }), c3 = curve.map(function (p) { return [p[0], p[1] + P * 0.3]; });
      street(ctx, k, c2, est ? 8 : 9); street(ctx, k, c3, est ? 8 : 9);
      [curve, c2, c3].forEach(function (c) { lotsAlong(ctx, k, c, 4.5, lot, gap, build, pr); });
    }
    greenery(ctx, k, px, py, px + P, py + P, est ? 9 : 13, est ? 0.75 : 0.42, pr, est ? 0.2 : 0.3);
    if (!est) for (var q = 0; q < 3; q++) { var lx = px + 20 + pr() * (P - 40), ly = py + 20 + pr() * (P - 40), li = (ly | 0) * ctx.W + (lx | 0); if (ctx.g[li] === 5) ctx.lampAt(lx + 6, ly + 6); }
  }
}
// Which edge of a pod has a main road running along it: 0 west, 1 north, 2 east, 3 south, or -1.
function edgeRoad(ctx, px, py, P) {
  var sides = [[px - 6, py + P / 2], [px + P / 2, py - 6], [px + P + 6, py + P / 2], [px + P / 2, py + P + 6]];
  for (var s = 0; s < 4; s++) { var x = sides[s][0] | 0, y = sides[s][1] | 0; if (x >= 0 && y >= 0 && x < ctx.W && y < ctx.H && ctx.g[y * ctx.W + x] === 5) return s; }
  return -1;
}
function lake(ctx, k, x0, y0, x1, y1, r) {
  var cx = (x0 + x1) / 2, cy = (y0 + y1) / 2, rx = (x1 - x0) / 2, ry = (y1 - y0) / 2, g = ctx.g, W = ctx.W;
  for (var y = Math.floor(y0); y < y1; y++) for (var x = Math.floor(x0); x < x1; x++) {
    var dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry, wob = (vnoise(x / 9, y / 9, 5) - 0.5) * 0.5, i = y * W + x;
    if (dx * dx + dy * dy < 0.8 + wob && ctx.dmap[i] === k && g[i] >= 2 && !ctx.bar[i]) { g[i] = 0; ctx.bar[i] = 1; }
  }
}
function suburbHouse(ctx, k, x0, y0, x1, y1, r) {
  var sc = ctx.sc, seed = Math.floor(r() * 1e6), t = r();
  if (t < 0.45) ranchHouse(sc, x0, y0, x1, y1, { seed: seed, pool: r() < 0.35 });
  else if (t < 0.65) mimo(sc, x0, y0, x1, y1, { seed: seed });
  else if (t < 0.8) bungalow(sc, x0, y0, x1, y1, { seed: seed, palette: SOFT });
  else havanaHouse(sc, x0, y0, x1, y1, { seed: seed, wall: RANCH[Math.floor(r() * RANCH.length)] });
}
function estateHouse(ctx, k, x0, y0, x1, y1, r) {
  var sc = ctx.sc;
  if (r() < 0.5) villa(sc, x0, y0, x1, y1, { seed: Math.floor(r() * 1e6), big: r() < 0.6 });
  else medHouse(sc, x0, y0, x1, y1, { seed: Math.floor(r() * 1e6) });
  for (var n = 0; n < 3; n++) addTree(sc, x0 + 2 + r() * 6, y0 + 3 + r() * (y1 - y0 - 6), 6 + Math.floor(r() * 3), Math.floor(r() * 100));
}
// A pod of townhouse rows along short parallel streets.
function townPod(ctx, k, px, py, P, r) {
  for (var y = py + 20; y < py + P - 30; y += 62) {
    street(ctx, k, [[px, y], [px + P, y]], 9);
    lotsAlong(ctx, k, [[px, y], [px + P, y]], 4.5, 30, 36, function (x0, y0, x1, y1) { townhouses(ctx.sc, x0, y0, x1 + 8, y1, { seed: Math.floor(r() * 1e6) }); }, r);
  }
}
// A pod given over to a school and a church, with a field between.
function civicPod(ctx, k, px, py, P, r) {
  var m = 12;
  if (openRect(ctx, k, px + m, py + m, px + P - m, py + P * 0.62)) { school(ctx.sc, px + m, py + m, px + P - m, py + P * 0.62, { seed: Math.floor(r() * 1e6) }); claim(ctx, px + m, py + m, px + P - m, py + P * 0.62); }
  if (openRect(ctx, k, px + m, py + P * 0.66, px + P * 0.5, py + P - m)) { church(ctx.sc, px + m, py + P * 0.66, px + P * 0.5, py + P - m, { seed: Math.floor(r() * 1e6) }); claim(ctx, px + m, py + P * 0.66, px + P * 0.5, py + P - m); }
}
// A commercial corner on a main road: a gas station, fast food and a store.
function commercePod(ctx, k, px, py, P, side, r) {
  var sc = ctx.sc, m = 8, slots = side === 0 || side === 2 ? [[px + m, py + m, px + 60, py + 52], [px + m, py + 60, px + 60, py + 100], [px + m, py + 108, px + 74, py + P - m]]
    : [[px + m, py + m, px + 52, py + 60], [px + 60, py + m, px + 100, py + 60], [px + 108, py + m, px + P - m, py + 74]];
  if (side === 2) slots = slots.map(function (s) { return [px + P - (s[2] - px), s[1], px + P - (s[0] - px), s[3]]; });
  if (side === 3) slots = slots.map(function (s) { return [s[0], py + P - (s[3] - py), s[2], py + P - (s[1] - py)]; });
  [gasStation, fastFood, bigBox].forEach(function (fn, n) { var s = slots[n]; if (openRect(ctx, k, s[0], s[1], s[2], s[3])) { fn(sc, s[0], s[1], s[2], s[3], { seed: Math.floor(r() * 1e6) }); claim(ctx, s[0], s[1], s[2], s[3]); } });
}
// A one-storey Florida ranch house: stucco, a tiled hip roof, a garage, sometimes a pool under a screen cage.
function ranchHouse(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'House' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 23);
  b.wall = b.wall || RANCH[Math.floor(r() * RANCH.length)];
  var pool = p.pool && (y1 - y0) >= 26, hx0 = x0 + 3, hy0 = y0 + 3, hx1 = x1 - 8, hy1 = y1 - (pool ? 12 : 3), H = 7 + (r() < 0.2 ? 1 : 0);
  var garage = r() < 0.7, gy0 = hy1 - 8;
  var mat = function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(b.wall, 0.8)); return; }
    if (fc.f === 'R' && garage && u < 8 && u > 1 && vi < 5) { setA(o, (vi & 1) ? C('#eae5dc') : C('#d7d0c4')); return; }
    if (vi >= 2 && vi < 5 && (ui % 6) >= 2 && (ui % 6) < 4 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, 0, (ui / 6 | 0) + (fc.f === 'L' ? 20 : 0), vi - 2, 3);
  };
  sc.fill(x0, y0, x1, y1, 3);
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, mat, b));
  var white = r() < 0.4, rm = white ? tileMat(P.shingle, P.shingle2, mul(P.shingle, 1.04)) : tileMat();
  sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.38, undefined, rm, b));
  sc.fill(hx1, hy1 - 8, x1, hy1, 9);
  if (r() < 0.6) addParked(sc, x1 - 3, hy1 - 4, 'X', 1, CARS[Math.floor(r() * CARS.length)], { lights: false, b: b });
  if (pool) {
    var qx0 = hx0 + 1, qx1 = Math.min(hx1 - 1, qx0 + 13), qy0 = hy1 + 2, qy1 = y1 - 2;
    sc.add(boxP(qx0 - 1, qy0 - 1, 0, qx1 + 1, qy1 + 1, 0.3, flat(C('#ece8df')), b));
    sc.add(boxP(qx0 + 1, qy0 + 1, 0, qx1 - 1, qy1 - 1, 0.5, poolMat, b));
    // the screen cage over it: a fine frame you can see the water through
    sc.add(boxP(qx0 - 1, qy0 - 1, 0.6, qx1 + 1, qy1 + 1, 6, function (o, fc, u, v) { var ui = Math.floor(u), vi = Math.floor(v); if (fc && fc.f !== 'T' ? (ui % 3 && vi % 3 && vi < Math.floor(fc.Lv)) : (ui % 3 && vi % 3)) { o.skip = true; return; } setA(o, C('#c9ccd1')); }, b));
  }
  if (r() < 0.55) addTree(sc, x0 + 2 + r() * 3, y0 + 3, 4 + Math.floor(r() * 3), Math.floor(r() * 100), b);
  else if (r() < 0.5) addPalm(sc, x1 - 2, y0 + 3, 16 + Math.floor(r() * 6), Math.floor(r() * 1000));
  return b;
}
// A strip mall on its parking lot, the shops along the back and the cars out front.
var STRIP = ['NAILS', 'PIZZA', 'LAUNDRY', 'PHARMACY', 'TACOS', 'CAFE', 'BARBER', 'MARKET', 'PETS', 'DENTIST', 'TAXES', 'PHONES', 'GYM', 'SUSHI'];
function stripMall(ctx, k, px, py, P, side, r) {
  var sc = ctx.sc, m = 10, x0 = px + m, y0 = py + m, x1 = px + P - m, y1 = py + P - m;
  if (!openRect(ctx, k, x0 + 20, y0 + 20, x1 - 20, y1 - 20)) return;
  paint(ctx, k, x0, y0, x1, y1, 9, false);
  // the shops face the road: along the far side of the lot from it
  var depth = 26, shops = [];
  if (side === 0 || side === 2) { var bx0 = side === 0 ? x1 - depth : x0, bx1 = bx0 + depth; for (var y = y0 + 6; y + 22 <= y1 - 6; y += 24) shops.push([bx0, y, bx1, y + 22]); }
  else { var by0 = side === 1 ? y1 - depth : y0, by1 = by0 + depth; for (var x = x0 + 6; x + 22 <= x1 - 6; x += 24) shops.push([x, by0, x + 22, by1]); }
  shops.forEach(function (s, n) {
    if (!openRect(ctx, k, s[0], s[1], s[2], s[3]) && ctx.g[(s[1] + 2) * ctx.W + s[0] + 2] !== 9) return;
    havanaShop(sc, s[0], s[1], s[2], s[3], { floors: 1, sign: STRIP[Math.floor(r() * STRIP.length)], seed: Math.floor(r() * 1e6), setback: 3,
      wall: [C('#efe7da'), C('#e8dccb'), C('#dde3e6')][n % 3], awning: [[C('#2f6fa8'), C('#f6efe2')], [C('#b8423c'), C('#f6efe2')], [C('#3f9c7a'), C('#f6efe2')]][Math.floor(r() * 3)], skirt: false });
    claim(ctx, s[0], s[1], s[2], s[3]);
  });
  // stalls and cars
  for (var yy = y0 + 4; yy < y1 - 4; yy += 14) for (var xx = x0 + 4; xx < x1 - 4; xx += 7) {
    var i = (yy | 0) * ctx.W + (xx | 0); if (ctx.g[i] !== 9 || ctx.bar[i]) continue;
    sc.fill(xx, yy, xx + 1, yy + 6, 10);
    if (r() < 0.45) addParked(sc, xx + 3.5, yy + 3, 'Y', r() < 0.5 ? 1 : -1, CARS[Math.floor(r() * CARS.length)], { lights: false });
  }
  claim(ctx, x0, y0, x1, y1);
  ctx.lampAt(x0 + 4, y0 + 4); ctx.lampAt(x1 - 4, y1 - 4);
}

// ---- the Redland: section roads, farmsteads and fields ----
function farmland(ctx, d, k, st, r) {
  var box = dBox(ctx, d), SEC = 236;
  for (var x = Math.ceil(box[0] / SEC) * SEC; x <= box[2]; x += SEC) street(ctx, k, [[x, box[1]], [x, box[3]]], 8);
  for (var y = Math.ceil(box[1] / SEC) * SEC; y <= box[3]; y += SEC) street(ctx, k, [[box[0], y], [box[2], y]], 8);
  for (var sy = Math.floor(box[1] / SEC) * SEC; sy < box[3]; sy += SEC) for (var sx = Math.floor(box[0] / SEC) * SEC; sx < box[2]; sx += SEC) {
    var sr = rngf(hh(sx, sy, 41) * 1e9 | 0), cell = [sx + 6, sy + 6, sx + SEC - 6, sy + SEC - 6];
    if (sr() < 0.55) farmstead(ctx, k, sr() < 0.5 ? cell[0] : cell[2] - 64, sr() < 0.5 ? cell[1] : cell[3] - 58, sr);
    fields(ctx, k, cell, sr, 0);
  }
}
function fields(ctx, k, c, r, depth) {
  var w = c[2] - c[0], h = c[3] - c[1];
  if (depth > 3 || (w < 150 && h < 150 && r() < 0.55) || w < 70 || h < 70) { field(ctx, k, c, r); return; }
  var along = w > h ? 0 : 1, f = 0.35 + r() * 0.3;
  if (along === 0) { var xm = Math.round(c[0] + w * f); paint(ctx, k, xm - 2, c[1], xm + 2, c[3], 23, false); fields(ctx, k, [c[0], c[1], xm - 2, c[3]], r, depth + 1); fields(ctx, k, [xm + 2, c[1], c[2], c[3]], r, depth + 1); }
  else { var ym = Math.round(c[1] + h * f); paint(ctx, k, c[0], ym - 2, c[2], ym + 2, 23, false); fields(ctx, k, [c[0], c[1], c[2], ym - 2], r, depth + 1); fields(ctx, k, [c[0], ym + 2, c[2], c[3]], r, depth + 1); }
}
function field(ctx, k, c, r) {
  var t = r(), sc = ctx.sc;
  if (t < 0.2) paint(ctx, k, c[0], c[1], c[2], c[3], 16);
  else if (t < 0.34) paint(ctx, k, c[0], c[1], c[2], c[3], 17);
  else if (t < 0.44) paint(ctx, k, c[0], c[1], c[2], c[3], 26);
  else if (t < 0.52) paint(ctx, k, c[0], c[1], c[2], c[3], 27);
  else if (t < 0.62) paint(ctx, k, c[0], c[1], c[2], c[3], 18);
  else if (t < 0.74) {
    paint(ctx, k, c[0], c[1], c[2], c[3], 19);
    // shade houses: long low frames with a cloth roof over the nursery rows
    if (r() < 0.6) for (var y = c[1] + 6; y + 18 < c[3] - 4; y += 24) if (openRect(ctx, k, c[0] + 6, y, c[2] - 6, y + 16)) { shadeHouse(sc, c[0] + 6, y, Math.min(c[2] - 6, c[0] + 6 + 40 + r() * 60), y + 16, Math.floor(r() * 1e6)); claim(ctx, c[0] + 6, y, c[2] - 6, y + 16); }
  } else if (t < 0.88) {
    paint(ctx, k, c[0], c[1], c[2], c[3], 20);
    // a grove: fruit trees in rows
    var gap = 8 + Math.floor(r() * 3), rr = 3 + Math.floor(r() * 2), seed = Math.floor(r() * 100);
    for (var yy = c[1] + 5; yy < c[3] - 3; yy += gap) for (var xx = c[0] + 5; xx < c[2] - 3; xx += gap) {
      var i = (yy | 0) * ctx.W + (xx | 0); if (ctx.dmap[i] === k && ctx.g[i] === 20 && !ctx.bar[i]) addTree(sc, xx, yy, rr, seed + (xx + yy) % 3);
    }
  } else {
    // pasture with a few shade trees
    for (var n = 0; n < 3; n++) { var X = c[0] + 8 + r() * (c[2] - c[0] - 16), Y = c[1] + 8 + r() * (c[3] - c[1] - 16), j = (Y | 0) * ctx.W + (X | 0); if (ctx.dmap[j] === k && ctx.g[j] === 3 && !ctx.bar[j]) addTree(sc, X, Y, 6 + Math.floor(r() * 3), Math.floor(r() * 100)); }
  }
}
// A farmhouse, a barn and a yard, on a corner of the section.
function farmstead(ctx, k, x0, y0, r) {
  if (!openRect(ctx, k, x0, y0, x0 + 64, y0 + 58)) return;
  var sc = ctx.sc;
  paint(ctx, k, x0, y0, x0 + 64, y0 + 58, 23, false);
  havanaHouse(sc, x0 + 34, y0 + 4, x0 + 62, y0 + 30, { seed: Math.floor(r() * 1e6), wall: RANCH[Math.floor(r() * RANCH.length)] });
  barn(sc, x0 + 4, y0 + 26, x0 + 32, y0 + 54, { seed: Math.floor(r() * 1e6) });
  if (r() < 0.5) silo(sc, x0 + 8, y0 + 6, 6, 22 + Math.floor(r() * 8));
  for (var n = 0; n < 4; n++) addTree(sc, x0 + 36 + r() * 24, y0 + 36 + r() * 18, 5 + Math.floor(r() * 3), Math.floor(r() * 100));
  claim(ctx, x0, y0, x0 + 64, y0 + 58);
}
function barn(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Barn' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 31), H = p.height || 11;
  b.wall = b.wall || [C('#a8432f'), C('#9a3b2c'), C('#e9e2d6'), C('#8f949a')][Math.floor(r() * 4)];
  var trim = C('#f2ece0'), mat = function (o, fc, u, v) {
    setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(b.wall, 0.78)); return; }
    if ((ui & 1) === 0) setA(o, mul(b.wall, 0.92));
    if (fc.f === 'R') { var mid = fc.Lu / 2; if (Math.abs(u - mid) < 5 && vi < 8) { setA(o, (Math.abs(Math.abs(u - mid) - (vi * 5 / 8)) < 0.8 || vi === 0 || vi === 7 || Math.abs(u - mid) > 4.2) ? trim : mul(b.wall, 0.85)); } }
  };
  sc.add(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, H, mat, b));
  sc.add(gableP(x0, y0 + 0.5, x1, y1 - 0.5, H, 0.62, function (o, fc, u, v) { setA(o, fc && fc.f === 'G' ? b.wall : ((Math.floor(u) & 1) ? C('#6f7378') : C('#7d8186'))); }, b));
  return b;
}
function silo(sc, X, Y, w, H) {
  var mat = function (o, fc, u, v) { setA(o, (Math.floor(v) % 6 === 0) ? C('#b9bcc0') : C('#d3d6d9')); if (fc && fc.f === 'L') setA(o, mul([o.r, o.g, o.b], 0.9)); };
  sc.add(boxP(X, Y, 0, X + w, Y + w, H, mat));
  sc.add(hipP(X - 0.5, Y - 0.5, X + w + 0.5, Y + w + 0.5, H, 0.9, undefined, flat(C('#9aa0a6'))));
}
// A nursery's shade house: posts and a dark cloth roof, the rows showing through the gaps.
function shadeHouse(sc, x0, y0, x1, y1, seed) {
  var b = sc.bld({ name: 'Shade house' }, x0, y0, x1, y1), cloth = C('#3e4a3c');
  sc.add(boxP(x0, y0, 5, x1, y1, 5.6, function (o, fc, u, v) { setA(o, cloth); if (fc && fc.f === 'T' && ((Math.floor(u) + Math.floor(v)) % 5 === 0)) setA(o, C('#56684f')); }, b));
  for (var x = x0; x <= x1; x += 8) { sc.add(boxP(x, y1 - 0.6, 0, x + 0.6, y1, 5, flat(C('#c9c3b8')), b)); sc.add(boxP(x, y0, 0, x + 0.6, y0 + 0.6, 5, flat(C('#c9c3b8')), b)); }
  return b;
}

// ---- the Everglades: sawgrass, tree islands along the flow, ponds ----
function wetland(ctx, d, k, st, r) {
  var box = dBox(ctx, d), STEP = 104;
  for (var y = box[1]; y < box[3]; y += STEP) for (var x = box[0]; x < box[2]; x += STEP) {
    var t = r();
    if (t < 0.5) island(ctx, k, x + r() * STEP, y + r() * STEP, 16 + r() * 36, 6 + r() * 9, r);
    else if (t < 0.62) pond(ctx, k, x + r() * STEP, y + r() * STEP, 4 + r() * 10, 3 + r() * 5);
    else if (t < 0.8) paintBlob(ctx, k, x + r() * STEP, y + r() * STEP, 20 + r() * 30, 10 + r() * 14, 22);
  }
}
// A teardrop of hardwood hammock, blunt end upstream, lying along the water's slow flow south-southwest.
function island(ctx, k, cx, cy, L, Wd, r) {
  var ax = -0.26, ay = 0.966, g = ctx.g, W = ctx.W, cells = [];
  var x0 = Math.max(0, Math.floor(cx - L - Wd)), x1 = Math.min(ctx.W, Math.ceil(cx + L + Wd)), y0 = Math.max(0, Math.floor(cy - L - Wd)), y1 = Math.min(ctx.H, Math.ceil(cy + L + Wd));
  for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) {
    var dx = x + 0.5 - cx, dy = y + 0.5 - cy, u = (dx * ax + dy * ay) / L, v = (-dx * ay + dy * ax), half = Wd * (u < 0 ? Math.sqrt(Math.max(0, 1 - u * u)) : Math.max(0, 1 - u)), i = y * W + x;
    if (u > -1 && u < 1 && Math.abs(v) < half && ctx.dmap[i] === k && g[i] === 21 && !ctx.bar[i]) { g[i] = 20; cells.push(x, y); }
  }
  for (var n = 0; n < cells.length; n += 2) if (hh(cells[n], cells[n + 1], 17) < 0.045) {
    if (r() < 0.18) addPalm(ctx.sc, cells[n], cells[n + 1], 14 + Math.floor(r() * 6), Math.floor(r() * 1000));
    else addTree(ctx.sc, cells[n], cells[n + 1], 3 + Math.floor(r() * 3), Math.floor(r() * 100));
  }
}
function pond(ctx, k, cx, cy, rx, ry) {
  for (var y = Math.floor(cy - ry); y < cy + ry; y++) for (var x = Math.floor(cx - rx); x < cx + rx; x++) {
    if (x < 0 || y < 0 || x >= ctx.W || y >= ctx.H) continue; var dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry, i = y * ctx.W + x;
    if (dx * dx + dy * dy < 1 && ctx.dmap[i] === k && ctx.g[i] === 21) ctx.g[i] = 0;
  }
}
function paintBlob(ctx, k, cx, cy, rx, ry, code) {
  for (var y = Math.floor(cy - ry); y < cy + ry; y++) for (var x = Math.floor(cx - rx); x < cx + rx; x++) {
    if (x < 0 || y < 0 || x >= ctx.W || y >= ctx.H) continue; var dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry, i = y * ctx.W + x;
    if (dx * dx + dy * dy < 0.75 + vnoise(x / 6, y / 6, 9) * 0.5 && ctx.dmap[i] === k && ctx.g[i] === 21) ctx.g[i] = code;
  }
}

// ---- the bay keys: hardwood hammock under a canopy, a trail down the middle ----
function hammock(ctx, d, k, st, r) {
  var box = dBox(ctx, d);
  greenery(ctx, k, box[0], box[1], box[2], box[3], 6, 0.8, r, 0.12);
}

// ---- mangroves: dark, dense and low along the shore ----
function mangroveSprite(r0, seed) {
  var key = 'mangrove' + r0 + '_' + (seed % 4); if (SPR[key]) return SPR[key];
  var w = r0 * 2 + 3, H = r0 + 5, sp = new Spr(w, H, w >> 1, H - 1), cx = w >> 1, cy = H - 3;
  for (var j = 0; j < 2; j++) { sp.p(cx - 1, H - 1 - j, C('#5b4630')); sp.p(cx + 1, H - 1 - j, C('#5b4630')); }
  for (var y = -r0; y <= 1; y++) for (var x = -r0 - 1; x <= r0 + 1; x++) {
    var d = (x * x) / ((r0 + 1) * (r0 + 1)) + (y * y) / (r0 * r0 * 0.6) + (vnoise(x / 1.8 + seed, y / 1.8, 4) - 0.5) * 0.8; if (d > 1) continue;
    var lit = (x - y * 1.3) > r0 * 0.5, dark = y > -1 || (x + y * 0.4) < -r0 * 0.5; sp.p(cx + x, cy + y, lit ? G2.mangrove3 : (dark ? G2.mangrove : G2.mangrove2));
  }
  SPR[key] = sp; return sp;
}
function mangroves(ctx) {
  var g = ctx.g, W = ctx.W, H = ctx.H, sc = ctx.sc;
  for (var y = 2; y < H - 2; y += 5) for (var x = 2; x < W - 2; x += 5) {
    var X = x + hh(x, y, 21) * 4, Y = y + hh(x, y, 22) * 4, i = (Y | 0) * W + (X | 0);
    if (g[i] !== 25 || hh(x, y, 23) < 0.12) continue;
    sc.sprites.push({ sp: mangroveSprite(3 + Math.floor(hh(x, y, 24) * 3), Math.floor(hh(x, y, 25) * 100)), X: X, Y: Y });
  }
}

// ---- industry: Doral and Medley ----
var VANS = [C('#f2f0ea'), C('#e8574a'), C('#d9d4c8'), C('#3a5f8c')];
function industrialLot(sc, x0, y0, x1, y1, r, seed) {
  var t = r();
  if (t < 0.64) {
    // a distribution warehouse with its loading bays and vans along the front
    var b = warehouse(sc, x0, y0, x1 - 12, y1, { seed: seed, mural: r() < 0.12, height: 13 + Math.floor(r() * 8) });
    sc.fill(x1 - 12, y0, x1, y1, 9);
    for (var y = y0 + 4; y < y1 - 8; y += 9) if (r() < 0.6) addParked(sc, x1 - 6, y + 4, 'X', -1, VANS[Math.floor(r() * VANS.length)], { van: true, lights: false });
    return b;
  }
  if (t < 0.86) {
    // an office block on its car park
    var mid = x0 + Math.round((x1 - x0) * 0.5), o = apartment(sc, x0, y0, mid, y1, { seed: seed, floors: 2 + Math.floor(r() * 3), wall: [C('#d9d6d0'), C('#cfd8e6'), C('#e6e1d6')][Math.floor(r() * 3)] });
    sc.fill(mid, y0, x1, y1, 9);
    for (var yy = y0 + 4; yy < y1 - 4; yy += 7) for (var xx = mid + 5; xx < x1 - 4; xx += 13) if (r() < 0.5) addParked(sc, xx + 3, yy + 3, 'X', r() < 0.5 ? 1 : -1, CARS[Math.floor(r() * CARS.length)], { lights: false });
    return o;
  }
  truckYard(sc, x0, y0, x1, y1, r);
  return null;
}
// A truck yard: tarmac, rows of trailers and a small office.
function truckYard(sc, x0, y0, x1, y1, r) {
  sc.fill(x0, y0, x1, y1, 9);
  for (var x = x0 + 4; x + 7 < x1 - 2; x += 9) {
    if (r() < 0.25) continue;
    var len = 18 + Math.floor(r() * 8), col = VANS[Math.floor(r() * VANS.length)];
    for (var y = y0 + 4; y + len < y1 - 4; y += len + 6) if (r() < 0.75) sc.add(boxP(x, y, 1, x + 6, y + len, 8, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? mul(col, 1.05) : col); if (fc && fc.f !== 'T' && Math.floor(v) === 0) setA(o, C('#26232e')); }));
  }
  if (x1 - x0 > 30 && y1 - y0 > 30) havanaShop(sc, x1 - 20, y0 + 3, x1 - 3, y0 + 18, { floors: 1, seed: Math.floor(r() * 1e6), setback: 2, skirt: false });
}

// ---- the placeholder sites: a building that says what each one is to the public ----
// Hidden trades never show: the importer's mansion is just a mansion, the inventor's workshop
// says INVENTIONS. Legal suppliers and shops carry ordinary signs.
var HERO_SIGNS = { nut_merchant: 'NUTS', cold_storage: 'COLD STORAGE', catering_wholesale: 'CATERING', grocery_depot: 'GROCERY',
  flour_mill: 'FLOUR', water_plant: 'SPRING WATER', design_showroom: 'SHOWROOM', inventor_workshop: 'INVENTIONS', spice_merchant: 'SPICES',
  chip_shop: 'TAKEAWAY', tea_room: 'TEA ROOM', juice_bar: 'JUICE', brunch_diner: 'BRUNCH', bookshop: 'BOOKS', city_office: 'PERMITS',
  beach_cafe: 'BEACH CAFE', truck_yard: 'TRUCKS', used_car_lot: 'SELECT MOTORS', boat_dealer: 'BOATS', bait_shop: 'BAIT', cinema: 'CINEMA',
  brickell_club: 'ORBIT', deco_hotel: 'LUMIERE', boutique_hotel: 'VELVET', dairy_farm: 'DAIRY', egg_farm: 'EGGS', produce_stand: 'FRUIT',
  doral_warehouse: null, hialeah_unit: null, kendall_unit: null };
function greaterHero(pl, title) {
  var id = pl.id, sign = HERO_SIGNS[id];
  function spec(w, d, ground, make, extra) { return Object.assign({ w: w, d: d, ground: ground, make: function (sc, x0, y0, x1, y1) { var m = mark(sc), b = make(sc, x0, y0, x1, y1); adopt(sc, b, m); return b; } }, extra || {}); }
  if (/^stack_/.test(id)) return spec(64, 54, 9, function (sc, x0, y0, x1, y1) { return stackShack(sc, x0, y0, x1, y1, title); });
  if (/^scout_/.test(id)) return spec(id === 'scout_hq' ? 60 : 46, 42, 3, function (sc, x0, y0, x1, y1) { return scoutHall(sc, x0, y0, x1, y1, title, id === 'scout_hq'); });
  switch (id) {
    case 'dairy_farm': return spec(100, 84, 23, function (sc, x0, y0, x1, y1) { return dairy(sc, x0, y0, x1, y1, title); });
    case 'egg_farm': return spec(96, 76, 23, function (sc, x0, y0, x1, y1) { return eggFarm(sc, x0, y0, x1, y1, title); });
    case 'produce_stand': return spec(56, 44, 23, function (sc, x0, y0, x1, y1) { return fruitStand(sc, x0, y0, x1, y1, title); });
    case 'farm_barn': return spec(66, 58, 23, function (sc, x0, y0, x1, y1) { var b = barn(sc, x0 + 4, y0 + 6, x0 + 40, y1 - 6, { name: title, seed: 8100, height: 13 }); silo(sc, x0 + 46, y0 + 8, 7, 26); silo(sc, x0 + 46, y0 + 20, 7, 22); for (var n = 0; n < 3; n++) addTree(sc, x1 - 6 - n * 5, y1 - 4, 5, 20 + n); return b; });
    case 'flour_mill': case 'water_plant': case 'nut_merchant': case 'cold_storage': case 'catering_wholesale': case 'grocery_depot': case 'doral_warehouse': case 'hialeah_unit':
      return spec(84, 62, 9, function (sc, x0, y0, x1, y1) { return depot(sc, x0, y0, x1, y1, title, sign, id); });
    case 'truck_yard': return spec(100, 76, 9, function (sc, x0, y0, x1, y1) { var r = rngf(8300); truckYard(sc, x0, y0, x1 - 22, y1, r); return shopSign(sc, x1 - 22, y0 + 4, x1 - 2, y0 + 26, title, sign, C('#d9d4c8'), P.warm); });
    case 'used_car_lot': return spec(92, 66, 9, function (sc, x0, y0, x1, y1) { return carLot(sc, x0, y0, x1, y1, title, sign); });
    case 'cocoplum_mansion': return spec(64, 50, 3, function (sc, x0, y0, x1, y1) { return mansion(sc, x0, y0, x1, y1, title); }, { free: 0.8 });
    case 'office_block': return spec(52, 46, 12, function (sc, x0, y0, x1, y1) { return plainOffice(sc, x0, y0, x1, y1, title); });
    case 'city_office': return spec(60, 50, 12, function (sc, x0, y0, x1, y1) { return civic(sc, x0, y0, x1, y1, title, sign); });
    case 'cinema': return spec(88, 70, 9, function (sc, x0, y0, x1, y1) { return cinema(sc, x0, y0, x1, y1, title, sign); });
    case 'boat_dealer': return spec(70, 50, 9, function (sc, x0, y0, x1, y1) { return boatYard(sc, x0, y0, x1, y1, title, sign); }, { free: 0.8 });
    case 'bait_shop': return spec(40, 34, 8, function (sc, x0, y0, x1, y1) { return shopSign(sc, x0 + 8, y0 + 6, x1 - 6, y1 - 6, title, sign, C('#c9a27a'), C('#7ff3ff')); }, { free: 0.8 });
    case 'stiltsville': return spec(40, 34, -1, function (sc, x0, y0, x1, y1) { return stilts(sc, x0, y0, x1, y1, title); }, { water: true });
    case 'elliott_key': return spec(52, 30, -1, function (sc, x0, y0, x1, y1) { return keyDock(sc, x0, y0, x1, y1, title); }, { water: true, dx: -8 });
    case 'beach_kiosk': return spec(36, 30, 2, function (sc, x0, y0, x1, y1) { return kiosk(sc, x0, y0, x1, y1, title); });
    case 'deco_hotel': case 'boutique_hotel': return spec(64, 54, 4, function (sc, x0, y0, x1, y1) { return decoHotel(sc, x0, y0, x1, y1, { floors: 4 + (id === 'deco_hotel' ? 1 : 0), fin: true, sign: sign, chamfer: 6, setback: 6, seed: id.length * 977, terrace: true, name: title }); });
    case 'brickell_club': return spec(56, 46, 12, function (sc, x0, y0, x1, y1) { return havanaShop(sc, x0, y0, x1, y1, { floors: 2, sign: sign, signInk: C('#2a1640'), signNeon: P.pink, wall: C('#3b2a52'), seed: 8800, setback: 3, name: title, awning: [C('#ff4fa6'), C('#2a1640')] }); });
    case 'kendall_unit': return spec(56, 44, 9, function (sc, x0, y0, x1, y1) { return warehouse(sc, x0 + 2, y0 + 2, x1 - 10, y1 - 2, { seed: 8900, mural: false, height: 12, name: title, wall: C('#c9c3b8') }); });
  }
  return null;
}
// A small shop with its sign over the door, for the yards and docks.
function shopSign(sc, x0, y0, x1, y1, title, sign, wall, neon) {
  return havanaShop(sc, x0, y0, x1, y1, { floors: 1, sign: sign, signNeon: neon, wall: wall, seed: (x0 * 31 + y0) | 0, setback: 2, name: title, skirt: false });
}
// A Stack Shack: a red and cream burger bar, its name on a pole by the road, a drive-through
// lane round the back and cars on the lot.
function stackShack(sc, x0, y0, x1, y1, title) {
  var bx0 = x0 + 24, bx1 = x1 - 10, by0 = y0 + 6, by1 = y1 - 8, red = C('#c8352e'), cream = C('#f4ead6');
  var b = sc.bld({ name: title }, bx0, by0, bx1, by1), H = 11;
  sc.add(boxP(bx0, by0, 0, bx1, by1, H, function (o, fc, u, v) {
    var vi = Math.floor(v), ui = Math.floor(u); if (!fc) { setA(o, red); return; }
    if (fc.f === 'T') { setA(o, (ui % 10 === 0 || Math.floor(v) % 10 === 0) ? C('#d6d0c4') : C('#e9e4da')); return; }
    setA(o, vi >= H - 3 ? cream : (vi < 1 ? mul(red, 0.8) : red));
    if (vi >= 2 && vi < 6 && ui % 6 > 0 && ui % 6 < 5 && ui > 1 && ui < fc.Lu - 2) { glassCell(o, b, 0, ui / 6 | 0, vi - 2, 4); }
  }, b));
  sc.fill(bx1, y0, x1, y1, 5); sc.fill(bx0, by1, x1, y1, 5);
  sc.add(boxP(bx1 + 1, by1 - 10, 6, bx1 + 6, by1 - 2, 7, flat(C('#f2c14e')), b));
  // the pole sign
  var px = x0 + 6, py = y0 + 4;
  sc.add(boxP(px, py + 22, 0, px + 1, py + 23, 24, flat(C('#4a4652')), b));
  signBox(sc, b, px - 0.5, py, 24, px + 1.5, py + 49, 32, 'STACK SHACK', C('#ffd23a'), 'R', red);
  for (var y = y0 + 34; y < y1 - 4; y += 7) for (var x = x0 + 4; x < bx0 - 6; x += 9) if (hh(x, y, 61) < 0.55) addParked(sc, x + 4, y + 3, 'X', hh(x, y, 62) < 0.5 ? 1 : -1, CARS[Math.floor(hh(x, y, 63) * CARS.length)], { lights: false, b: b });
  addLamp(sc, x0 + 2, y1 - 2); addPalm(sc, x0 + 2, y0 + 2, 20, 301);
  return b;
}
// A scout hall: a timber hut on a lawn with a flagpole, a picnic table and trees.
function scoutHall(sc, x0, y0, x1, y1, title, hq) {
  var b = havanaShop(sc, x0 + 4, y0 + 6, x1 - 12, y1 - 6, { floors: hq ? 2 : 1, sign: 'SCOUTS', signNeon: P.mint, wall: C('#b98a5e'), seed: (x0 + y0) | 0, setback: 3, name: title, awning: [C('#2f8f6a'), C('#f6efe2')] });
  var fx = x1 - 6, fy = y0 + 6;
  sc.add(boxP(fx, fy, 0, fx + 0.8, fy + 0.8, 26, flat(C('#e6e1d6')), b));
  sc.add(boxP(fx + 0.8, fy, 21, fx + 1.2, fy + 7, 26, function (o, fc, u, v) { setA(o, Math.floor(v) % 2 ? C('#2f8f6a') : C('#f2c14e')); }, b));
  table(sc, x1 - 8, y1 - 10, P.wood, b);
  addTree(sc, x0 + 3, y1 - 3, 6, 33); addTree(sc, x1 - 3, y1 - 2, 5, 34);
  return b;
}
var COW = null;
function cowSprite() { if (COW) return COW; var sp = new Spr(5, 4, 2, 3), w = C('#f2efe8'), k = C('#2a2630'); [[0, 0, w], [1, 0, k], [2, 0, w], [3, 0, w], [4, 0, k], [0, 1, w], [1, 1, w], [2, 1, k], [3, 1, w], [4, 1, w], [0, 2, k], [4, 2, k], [0, 3, k], [4, 3, k]].forEach(function (p) { sp.p(p[0], p[1], p[2]); }); COW = sp; return sp; }
function dairy(sc, x0, y0, x1, y1, title) {
  var b = barn(sc, x0 + 4, y0 + 6, x0 + 44, y0 + 40, { name: title, seed: 8200, height: 13 });
  barn(sc, x0 + 4, y0 + 46, x0 + 64, y0 + 64, { seed: 8201, height: 8, wall: C('#e9e2d6') });
  silo(sc, x0 + 50, y0 + 8, 8, 30); silo(sc, x0 + 50, y0 + 22, 8, 26);
  // a pasture with a white fence and the herd
  var px0 = x0 + 66, py0 = y0 + 4, px1 = x1 - 2, py1 = y1 - 2;
  sc.fill(px0, py0, px1, py1, 3);
  for (var x = px0; x < px1; x += 1) { sc.add(boxP(x, py1 - 0.5, 1.5, x + 1, py1, 2, flat(C('#f4f1ea')), b)); }
  for (var y = py0; y < py1; y += 1) { sc.add(boxP(px1 - 0.5, y, 1.5, px1, y + 1, 2, flat(C('#f4f1ea')), b)); }
  for (var n = 0; n < 7; n++) sc.sprites.push({ sp: cowSprite(), X: px0 + 4 + hh(n, 1, 71) * (px1 - px0 - 8), Y: py0 + 4 + hh(n, 2, 71) * (py1 - py0 - 8), oid: b.oid });
  signBox(sc, b, x0 + 66, y0 + 56, 4, x0 + 67, y0 + 56 + 25, 10, 'DAIRY', C('#ffe8b8'), 'R', C('#2f6fa8'));
  return b;
}
function eggFarm(sc, x0, y0, x1, y1, title) {
  var b = null;
  for (var k = 0; k < 3; k++) { var yy = y0 + 4 + k * 20, h = barn(sc, x0 + 4, yy, x1 - 26, yy + 14, { seed: 8400 + k, height: 6, wall: C('#e6e1d6') }); if (!b) b = h; }
  b.name = title;
  silo(sc, x1 - 20, y0 + 6, 6, 18); silo(sc, x1 - 20, y0 + 26, 6, 18);
  signBox(sc, b, x1 - 6, y0 + 46, 4, x1 - 5, y0 + 46 + 21, 10, 'EGGS', C('#ffe8b8'), 'R', C('#b8423c'));
  return b;
}
// A roadside fruit stand: a striped roof on posts over crates of fruit.
function fruitStand(sc, x0, y0, x1, y1, title) {
  var bx0 = x0 + 10, bx1 = x1 - 12, by0 = y0 + 6, by1 = y1 - 10, b = sc.bld({ name: title }, bx0, by0, bx1, by1);
  [[bx0, by0], [bx1 - 1, by0], [bx0, by1 - 1], [bx1 - 1, by1 - 1]].forEach(function (p) { sc.add(boxP(p[0], p[1], 0, p[0] + 1, p[1] + 1, 9, flat(P.wood2), b)); });
  sc.add(hipP(bx0 - 2, by0 - 2, bx1 + 2, by1 + 2, 9, 0.35, undefined, stripes(C('#e8574a'), C('#f6efe2')), b));
  var fruit = [C('#f2a13a'), C('#e8574a'), C('#f2d14e'), C('#7fbf4a'), C('#b8423c')];
  for (var y = by0 + 2; y < by1 - 2; y += 4) for (var x = bx0 + 2; x < bx1 - 2; x += 5) sc.add(boxP(x, y, 0, x + 4, y + 3, 2, topSide(fruit[(x + y) % 5], P.wood), b));
  signBox(sc, b, bx1 + 3, by0, 2, bx1 + 4, by0 + 25, 8, 'FRUIT', C('#ffe8b8'), 'R', C('#2f8f6a'));
  addParked(sc, x1 - 5, y1 - 4, 'Y', 1, CARS[2], { lights: false, b: b });
  return b;
}
// A wholesaler's warehouse with its name on the roof and vans at the loading bays.
function depot(sc, x0, y0, x1, y1, title, sign, id) {
  var b = warehouse(sc, x0 + 2, y0 + 2, x1 - 16, y1 - 2, { seed: 9000 + id.length * 37, mural: false, height: 16, name: title, lit: true, wall: id === 'cold_storage' ? C('#dfe6ea') : undefined });
  if (sign) roofSign(sc, b, sign, id === 'cold_storage' ? P.cool : P.warm);
  for (var y = y0 + 6; y < y1 - 8; y += 10) addParked(sc, x1 - 8, y + 4, 'X', -1, VANS[Math.floor(hh(x0, y, 81) * VANS.length)], { van: true, lights: false, b: b });
  if (id === 'flour_mill') for (var k = 0; k < 3; k++) silo(sc, x0 + 6 + k * 10, y0 - 10, 8, 34);
  if (id === 'water_plant') for (var t = 0; t < 3; t++) { var tx = x0 + 6 + t * 12; sc.add(boxP(tx, y0 - 12, 0, tx + 9, y0 - 3, 14, function (o, fc, u, v) { setA(o, Math.floor(v) % 5 === 0 ? C('#5fa9d6') : C('#7fc3e8')); }, b)); sc.add(hipP(tx - 0.5, y0 - 12.5, tx + 9.5, y0 - 2.5, 14, 0.5, undefined, flat(C('#4f8fb8')), b)); }
  return b;
}
function carLot(sc, x0, y0, x1, y1, title, sign) {
  var b = shopSign(sc, x1 - 26, y0 + 4, x1 - 2, y0 + 30, title, 'MOTORS', C('#f4f1ea'), P.cyan);
  for (var y = y0 + 6; y < y1 - 6; y += 9) for (var x = x0 + 6; x < x1 - 30; x += 12) addParked(sc, x + 5, y + 3, 'X', 1, CARS[Math.floor(hh(x, y, 91) * CARS.length)], { lights: false, b: b });
  sc.sprites.push({ sp: stringLights(Math.round(x1 - x0 - 34), 3, P.warm), X: x0 + 4, Y: y0 + 3, Z: 9, oid: b.oid });
  sc.sprites.push({ sp: stringLights(Math.round(x1 - x0 - 34), 3, P.pink), X: x0 + 4, Y: y1 - 4, Z: 9, oid: b.oid });
  signBox(sc, b, x0 + 1, y0 + 8, 22, x0 + 3, y0 + 57, 30, 'SELECT CARS', C('#ffd23a'), 'R', C('#2f6fa8'));
  sc.add(boxP(x0 + 1.5, y0 + 32, 0, x0 + 2.5, y0 + 33, 22, flat(C('#4a4652')), b));
  return b;
}
// The importer's house: a big waterfront villa, a pool and a dock with a yacht. Nothing more.
function mansion(sc, x0, y0, x1, y1, title) {
  var b = villa(sc, x0, y0, x1 - 12, y1, { seed: 8600, big: true, name: title, wall: C('#f6efe6') });
  pierDeck(sc, [x1 - 12, (y0 + y1) / 2], [x1 + 10, (y0 + y1) / 2], 5);
  sc.add(boxP(x1 + 2, (y0 + y1) / 2 + 4, -WD, x1 + 24, (y0 + y1) / 2 + 11, 1, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#e9e4da') : C('#f6f3ec')); if (fc && fc.f !== 'T' && Math.floor(v) <= 0) setA(o, C('#1d3f6e')); }, b));
  sc.add(boxP(x1 + 8, (y0 + y1) / 2 + 5, 1, x1 + 18, (y0 + y1) / 2 + 10, 4, cabinMat(C('#f6f1e6')), b));
  for (var n = 0; n < 3; n++) addPalm(sc, x0 + 4 + n * 8, y0 + 3, 24 + n * 2, 640 + n);
  return b;
}
// Boring & Associates: five floors of beige, grey windows, nothing on the roof but the air conditioning.
function plainOffice(sc, x0, y0, x1, y1, title) {
  var b = sc.bld({ name: title }, x0 + 4, y0 + 4, x1 - 4, y1 - 4), F = 5, fh = 7, H = F * fh + 2, wall = C('#d8cfbf');
  sc.add(boxP(x0 + 4, y0 + 4, 0, x1 - 4, y1 - 4, H, function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { setA(o, (ui + vi) % 9 === 0 ? C('#bdb5a8') : C('#cbc3b5')); return; }
    if (vi < 1 || vi >= H - 1) { setA(o, mul(wall, 0.9)); return; }
    var vf = vi % fh; if (vf >= 2 && vf < 5 && ui % 4 > 0 && ui > 1 && ui < fc.Lu - 2) { setA(o, C('#8f99a3')); o.fl |= GLASS; if (hh(ui >> 2, vi / fh | 0, b.oid) < 0.25) setE(o, 1, P.cool, hh(ui, vi, 3)); }
  }, b));
  sc.add(boxP(x0 + 12, y0 + 12, H, x0 + 20, y0 + 20, H + 3, topSide(C('#b9b3aa'), C('#a39d94')), b));
  addLamp(sc, x1 - 2, y1 - 2);
  return b;
}
function civic(sc, x0, y0, x1, y1, title, sign) {
  var b = apartment(sc, x0 + 2, y0 + 2, x1 - 6, y1 - 2, { seed: 8700, floors: 3, wall: C('#ece7dc'), name: title });
  for (var y = y0 + 6; y < y1 - 6; y += 5) sc.add(boxP(x1 - 6, y, 0, x1 - 5, y + 1, 12, flat(C('#f6f3ec')), b));
  sc.add(boxP(x1 - 7, y0 + 2, 12, x1 - 4, y1 - 2, 13, flat(C('#f6f3ec')), b));
  sc.add(boxP(x1 - 2, y0 + 4, 0, x1 - 1.4, y0 + 4.6, 28, flat(C('#e6e1d6')), b));
  sc.add(boxP(x1 - 1.4, y0 + 4, 23, x1 - 1, y0 + 10, 28, function (o, fc, u, v) { setA(o, Math.floor(v) % 2 ? C('#2f6fa8') : C('#f4f1ea')); }, b));
  roofSign(sc, b, sign, P.cool);
  return b;
}
function cinema(sc, x0, y0, x1, y1, title, sign) {
  var bx0 = x0 + 4, bx1 = x1 - 22, by0 = y0 + 4, by1 = y1 - 4, H = 20, b = sc.bld({ name: title }, bx0, by0, bx1, by1), wall = C('#5a4a7a');
  sc.add(boxP(bx0, by0, 0, bx1, by1, H, function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { setA(o, (ui % 8 === 0) ? C('#a39d94') : C('#b9b3aa')); return; }
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    if (fc.f === 'R' && vi < 7 && ui > 4 && ui < fc.Lu - 4) { setA(o, P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); }
    if ((ui % 7) === 0) setA(o, mul(wall, 0.9));
  }, b));
  sc.add(shedX(bx1, by0 + 6, by1 - 6, 10, 5, 0.2, 1, function (o) { setA(o, C('#f2c14e')); setE(o, 4, C('#fff1b8'), 0.3); }, b));
  signBox(sc, b, bx1 - 1, by0 + 10, H - 7, bx1, by0 + 10 + 29, H - 1, sign, P.pink, 'R');
  sc.fill(bx1, y0, x1, y1, 9);
  for (var y = y0 + 4; y < y1 - 4; y += 7) if (hh(x0, y, 93) < 0.6) addParked(sc, x1 - 8, y + 3, 'X', -1, CARS[Math.floor(hh(x1, y, 94) * CARS.length)], { lights: false, b: b });
  addLamp(sc, x1 - 2, y0 + 2); addLamp(sc, x1 - 2, y1 - 2);
  return b;
}
// Dockside Boats: the office, a dry-stack rack of boats and two on trailers.
function boatYard(sc, x0, y0, x1, y1, title, sign) {
  var b = shopSign(sc, x1 - 24, y0 + 4, x1 - 2, y0 + 26, title, sign, C('#f4f1ea'), P.cyan);
  var rx0 = x0 + 4, rx1 = x0 + 34, ry0 = y0 + 4, ry1 = y1 - 4;
  for (var x = rx0; x <= rx1; x += 10) for (var y = ry0; y <= ry1; y += ry1 - ry0) sc.add(boxP(x, y, 0, x + 1, y + 1, 22, flat(C('#9aa0a6')), b));
  for (var z = 2; z < 22; z += 7) for (var by = ry0 + 3; by < ry1 - 6; by += 9) sc.add(boxP(rx0 + 2, by, z, rx1 - 2, by + 6, z + 3, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#dcd6ca') : C('#f6f3ec')); if (fc && fc.f !== 'T' && Math.floor(v) === 0) setA(o, C('#2b4a7a')); }, b));
  for (var k = 0; k < 2; k++) { var tx = x0 + 42 + k * 9, ty = y1 - 22; sc.add(boxP(tx, ty, 1, tx + 6, ty + 16, 4, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#e9e4da') : C('#f6f3ec')); if (fc && fc.f !== 'T' && Math.floor(v) === 0) setA(o, C('#b8423c')); }, b)); }
  return b;
}
// Stiltsville: wooden houses on piles out on the flats of the bay, reached only by boat.
function stiltHouse(sc, x0, y0, x1, y1, title, seed) {
  var b = sc.bld({ name: title }, x0, y0, x1, y1), r = rngf(seed), wall = [C('#e8d8b8'), C('#d9e4e8'), C('#f0c8a8'), C('#c8e0c8')][Math.floor(r() * 4)];
  [[x0, y0], [x1 - 1, y0], [x0, y1 - 1], [x1 - 1, y1 - 1], [(x0 + x1) / 2, y0], [(x0 + x1) / 2, y1 - 1]].forEach(function (p) { sc.add(boxP(p[0], p[1], -WD, p[0] + 1, p[1] + 1, 8, flat(P.wood2), b)); });
  sc.add(boxP(x0 - 1, y0 - 1, 8, x1 + 1, y1 + 1, 9, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? (Math.floor(u) % 3 === 0 ? P.wood2 : P.wood) : P.wood2); }, b));
  sc.add(boxP(x0 + 2, y0 + 2, 9, x1 - 3, y1 - 2, 17, function (o, fc, u, v) { setA(o, wall); if (fc && fc.f !== 'T' && Math.floor(v) >= 2 && Math.floor(v) < 5 && Math.floor(u) % 5 === 2) glassCell(o, b, 0, Math.floor(u / 5), Math.floor(v) - 2, 3); }, b));
  sc.add(hipP(x0 + 1, y0 + 1, x1 - 2, y1 - 1, 17, 0.45, undefined, flat(C('#8f949a')), b));
  return b;
}
function stilts(sc, x0, y0, x1, y1, title) {
  var b = stiltHouse(sc, x0 + 8, y0 + 8, x1 - 8, y1 - 8, title, 51);
  // the neighbours across the flats
  [[-70, -20], [-36, 44], [46, -36], [60, 30]].forEach(function (d, n) { var X = x0 + d[0], Y = y0 + d[1]; if (sc.gAt(X, Y) < 2 && sc.gAt(X + 24, Y + 20) < 2) stiltHouse(sc, X, Y, X + 22, Y + 18, 'Stilt house', 60 + n); });
  return b;
}
// A wooden dock off Elliott Key's bay shore, with a ranger's hut and a boat tied up.
function keyDock(sc, x0, y0, x1, y1, title) {
  var my = (y0 + y1) / 2, b = sc.bld({ name: title }, x0, y0, x1, y1);
  pierDeck(sc, [x1 + 12, my], [x0, my], 6);
  for (var x = x0; x < x1 + 12; x += 6) sc.add(boxP(x, my - 3.5, -WD, x + 1, my - 2.5, 1.5, flat(P.wood2), b));
  sc.add(boxP(x0 + 4, my + 4, -WD, x0 + 22, my + 10, 0.5, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#d9d2c4') : C('#f6f3ec')); if (fc && fc.f !== 'T' && Math.floor(v) === 0) setA(o, C('#2b4a7a')); }, b));
  sc.add(boxP(x0 + 10, my + 5, 0.5, x0 + 16, my + 9, 3, cabinMat(C('#f6f1e6')), b));
  return b;
}
function kiosk(sc, x0, y0, x1, y1, title) {
  var b = havanaShop(sc, x0 + 8, y0 + 8, x1 - 8, y1 - 8, { floors: 1, sign: null, wall: C('#5fc2c9'), seed: 8950, setback: 2, name: title, awning: [C('#f6efe2'), C('#ff6f91')], skirt: false });
  [[x0 + 3, y0 + 3], [x1 - 4, y0 + 4], [x0 + 4, y1 - 3]].forEach(function (p, n) { sc.sprites.push({ sp: umbrellaSprite([C('#ff5f7e'), C('#3fb8d6'), C('#ffd23f')][n], C('#f6f1e6')), X: p[0], Y: p[1], oid: b.oid }); });
  return b;
}
