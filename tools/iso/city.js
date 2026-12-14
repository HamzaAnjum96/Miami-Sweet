// Miami Sweet: lays the whole condensed city out in the iso kit from build/city.json.
// One map unit is S iso units. Districts get blocks at the kit's own scale, so the
// buildings match the concept while the city keeps its shape, roads and places; a larger S
// gives every neighbourhood more streets and blocks.
var S = 3;
var STYLE = {
  downtown: 'tower', brickell: 'tower', edgewater: 'tower_low', mid_beach: 'deco_tall', south_beach: 'deco', north_beach: 'deco',
  north_bay_village: 'midrise', overtown: 'midrise', design_district: 'warehouse', wynwood: 'warehouse', allapattah: 'house',
  little_havana: 'house', little_haiti: 'house', upper_east_side: 'village', coral_gables: 'village', coconut_grove: 'village',
  key_biscayne: 'village', virginia_key: 'sparse', watson_island: 'midrise_low', dodge_island: 'port', venetian_islands: 'mansion',
  palm_hibiscus: 'mansion', star_island: 'mansion', sunset_islands: 'mansion', fisher_island: 'mansion', airport: 'airport',
  hialeah: 'house', doral: 'industrial', westchester: 'house', kendall: 'suburb', pinecrest: 'estate', cutler_bay: 'suburb',
  redland: 'farm', homestead: 'house', medley: 'industrial', north_miami: 'village', aventura: 'tower_low', bal_harbour: 'deco_tall',
  sunny_isles: 'tower', elliott_key: 'keys', everglades: 'wetland'
};
// block along X, block along Y, street width, avenue every Nth street, ground inside blocks, chance a lot is left open
var GRIDS = {
  tower: [72, 76, 14, 3, 4, 0.06], tower_low: [72, 76, 14, 3, 4, 0.08], deco: [84, 100, 14, 3, 4, 0.04], deco_tall: [84, 100, 14, 3, 4, 0.05],
  house: [68, 96, 12, 4, 4, 0.07], village: [88, 96, 12, 4, 3, 0.12], warehouse: [96, 84, 14, 3, 4, 0.08], midrise: [72, 76, 12, 4, 4, 0.08],
  midrise_low: [80, 80, 12, 4, 3, 0.3], mansion: [64, 56, 10, 99, 3, 0.1], sparse: [120, 120, 12, 99, 3, 0.55], port: [128, 96, 16, 99, 9, 0.2],
  industrial: [148, 116, 14, 3, 3, 0.12]
};
var PALM_ROADS = { 'Biscayne Blvd': 1, 'Ocean Dr': 1, 'Brickell Ave': 1, 'Collins Ave': 1, 'Lincoln Rd': 1, 'S Bayshore Dr': 1, 'Crandon Blvd': 1, 'Alton Rd': 1 };

// ---- raster helpers on a W x H byte grid ----
function fillPoly(arr, W, H, pts, val, cond, mark) {
  var y0 = 1e9, y1 = -1e9; for (var q = 0; q < pts.length; q++) { if (pts[q][1] < y0) y0 = pts[q][1]; if (pts[q][1] > y1) y1 = pts[q][1]; }
  y0 = Math.max(0, Math.floor(y0)); y1 = Math.min(H - 1, Math.ceil(y1)); var n = pts.length, xs = [];
  for (var y = y0; y <= y1; y++) {
    var yc = y + 0.5; xs.length = 0;
    for (var i = 0, j = n - 1; i < n; j = i++) { var a = pts[i], b = pts[j]; if ((a[1] > yc) !== (b[1] > yc)) xs.push(a[0] + (yc - a[1]) * (b[0] - a[0]) / (b[1] - a[1])); }
    xs.sort(function (p, r) { return p - r; });
    for (var k = 0; k + 1 < xs.length; k += 2) {
      var xa = Math.max(0, Math.ceil(xs[k] - 0.5)), xb = Math.min(W - 1, Math.floor(xs[k + 1] - 0.5));
      for (var x = xa; x <= xb; x++) { var idx = y * W + x; if (cond && !cond(idx)) continue; arr[idx] = val; if (mark) mark[idx] = 1; }
    }
  }
}
function strokePath(arr, W, H, path, width, val, cond, mark) {
  var r = width / 2;
  for (var s = 0; s + 1 < path.length; s++) {
    var a = path[s], b = path[s + 1], dx = b[0] - a[0], dy = b[1] - a[1], L2 = dx * dx + dy * dy || 1;
    var x0 = Math.max(0, Math.floor(Math.min(a[0], b[0]) - r)), x1 = Math.min(W - 1, Math.ceil(Math.max(a[0], b[0]) + r)), y0 = Math.max(0, Math.floor(Math.min(a[1], b[1]) - r)), y1 = Math.min(H - 1, Math.ceil(Math.max(a[1], b[1]) + r));
    for (var y = y0; y <= y1; y++) for (var x = x0; x <= x1; x++) {
      var px = x + 0.5 - a[0], py = y + 0.5 - a[1], t = Math.max(0, Math.min(1, (px * dx + py * dy) / L2)), ex = px - t * dx, ey = py - t * dy;
      if (ex * ex + ey * ey <= r * r) { var idx = y * W + x; if (cond && !cond(idx)) continue; arr[idx] = val; if (mark) mark[idx] = 1; }
    }
  }
}
// Calls fn(x, y, along, i) at every unit step along a polyline.
function walkPath(path, fn) {
  var i = 0;
  for (var s = 0; s + 1 < path.length; s++) {
    var a = path[s], b = path[s + 1], L = Math.hypot(b[0] - a[0], b[1] - a[1]), n = Math.max(1, Math.round(L));
    for (var k = 0; k < n; k++) { var t = k / n; fn(a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, (b[0] - a[0]) / L, (b[1] - a[1]) / L, i++); }
  }
}

function buildCity(city, opt) {
  opt = opt || {};
  var sc = new Scene(city.size[0] * S / T, city.size[1] * S / T, 'Miami'), W = sc.W, H = sc.H, N = W * H, g = sc.g, r = rngf(20261212);
  sc.OY = 210; sc.SH = Math.ceil((W + H) / 2 + sc.OY + 8); sc.birds = 0;
  var dmap = new Uint8Array(N).fill(255), bar = new Uint8Array(N);
  var land = function (i) { return g[i] >= 2; };
  function P2(pts) { return pts.map(function (p) { return [p[0] * S, p[1] * S]; }); }
  function styleAt(i) { return dmap[i] === 255 ? null : STYLE[city.districts[dmap[i]].id]; }

  // 1. land, rivers, districts and the ground inside them
  city.land.forEach(function (poly) { fillPoly(g, W, H, P2(poly), 4); });
  city.waterways.forEach(function (w) { strokePath(g, W, H, P2(w.path), w.width * S, 0); });
  (city.lakes || []).forEach(function (poly) { fillPoly(g, W, H, P2(poly), 0); });
  city.districts.forEach(function (d, k) { fillPoly(dmap, W, H, P2(d.outline), k, land); });
  for (var i = 0; i < N; i++) if (g[i] >= 2 && dmap[i] !== 255) { var st = styleAt(i), gr = st && GRIDS[st]; g[i] = gr ? gr[4] : (BASE_GROUND[st] !== undefined ? BASE_GROUND[st] : (st === 'airport' ? 15 : 4)); }

  // 2. parks, beaches, the airfield, runways and the port's yards
  city.parks.forEach(function (poly) { fillPoly(g, W, H, P2(poly), 3, land, bar); });
  city.beaches.forEach(function (poly) { fillPoly(g, W, H, P2(poly), 2, land, bar); });
  (city.mangroves || []).forEach(function (poly) { fillPoly(g, W, H, P2(poly), 25, land, bar); });
  if (city.airfield && city.airfield.length) fillPoly(g, W, H, P2(city.airfield), 15, land, bar);
  city.runways.forEach(function (rw) { var p = P2(rw); strokePath(g, W, H, p, 22, 5, land, bar); walkPath(p, function (x, y, dx, dy, k) { if (k % 24 < 12) sc.fill(x - 1, y - 1, x + 1, y + 1, 7); }); });
  city.yards.forEach(function (y) { var x0 = y[0] * S, y0 = y[1] * S, x1 = x0 + y[2] * S, y1 = y0 + y[3] * S; for (var yy = Math.floor(y0); yy < y1; yy++) for (var xx = Math.floor(x0); xx < x1; xx++) { var idx = yy * W + xx; if (g[idx] >= 2) { g[idx] = 9; bar[idx] = 1; } } });

  // 3. named roads and causeways: shoulders, tarmac, markings; over water they become embankments
  var roads = city.roads.map(function (rd) { return { title: rd.title, highway: rd.kind === 'highway', local: rd.kind === 'local', path: P2(rd.path) }; });
  city.causeways.forEach(function (cw) { if (cw.id !== 'tide_pier') roads.push({ title: cw.title, highway: false, causeway: true, path: P2(cw.path) }); });
  function roadWidth(rd) { return rd.highway ? 26 : rd.local ? 10 : 16; }
  // Ground within reach of a main street (not a highway or a country road): lots there face it as shops.
  var front = new Uint8Array(N);
  roads.forEach(function (rd) { if (!rd.highway && !rd.local && !rd.causeway && rd.title) strokePath(front, W, H, rd.path, roadWidth(rd) + 44, 1); });
  roads.forEach(function (rd) {
    var w = roadWidth(rd);
    strokePath(g, W, H, rd.path, w + 8, 4, function (idx) { return g[idx] !== 5 && g[idx] !== 6; }, bar);
    strokePath(g, W, H, rd.path, w, 5, null, bar);
  });
  roads.forEach(function (rd) {
    walkPath(rd.path, function (x, y, dx, dy, k) {
      if (k % 12 < 6) sc.fill(x - 0.5, y - 0.5, x + 0.5, y + 0.5, 6);
      if (rd.highway && k % 8 < 4) { var o = 7; sc.fill(x - dy * o - 0.5, y + dx * o - 0.5, x - dy * o + 0.5, y + dx * o + 0.5, 10); sc.fill(x + dy * o - 0.5, y - dx * o - 0.5, x + dy * o + 0.5, y - dx * o + 0.5, 10); }
    });
  });

  // 4. hero places: each claims a lot near its pin before the grid fills the blocks
  var sat = null;
  function buildSat() { sat = new Int32Array((W + 1) * (H + 1)); for (var y = 0; y < H; y++) { var run = 0; for (var x = 0; x < W; x++) { var idx = y * W + x; run += (g[idx] >= 2 && !bar[idx] && dmap[idx] !== 255) ? 1 : 0; sat[(y + 1) * (W + 1) + x + 1] = sat[y * (W + 1) + x + 1] + run; } } }
  function freeFrac(x0, y0, x1, y1) { x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0)); x1 = Math.min(W, Math.floor(x1)); y1 = Math.min(H, Math.floor(y1)); if (x1 <= x0 || y1 <= y0) return 0; var s = sat[y1 * (W + 1) + x1] - sat[y0 * (W + 1) + x1] - sat[y1 * (W + 1) + x0] + sat[y0 * (W + 1) + x0]; return s / ((x1 - x0) * (y1 - y0)); }
  function reserve(x0, y0, x1, y1) { for (var y = Math.max(0, Math.floor(y0) - 2); y < Math.min(H, y1 + 2); y++) for (var x = Math.max(0, Math.floor(x0) - 2); x < Math.min(W, x1 + 2); x++) bar[y * W + x] = 1; }
  buildSat();
  var heroRes = new Uint8Array(N), hsat = null;
  function buildHsat() { hsat = new Int32Array((W + 1) * (H + 1)); for (var y = 0; y < H; y++) { var run = 0; for (var x = 0; x < W; x++) { var idx = y * W + x, v = g[idx]; run += (v >= 2 && v !== 5 && v !== 6 && v !== 7 && v !== 10 && v !== 2 && !heroRes[idx]) ? 1 : 0; hsat[(y + 1) * (W + 1) + x + 1] = hsat[y * (W + 1) + x + 1] + run; } } }
  function heroFree(x0, y0, x1, y1) { x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0)); x1 = Math.min(W, Math.floor(x1)); y1 = Math.min(H, Math.floor(y1)); if (x1 <= x0 || y1 <= y0) return 0; return (hsat[y1 * (W + 1) + x1] - hsat[y0 * (W + 1) + x1] - hsat[y1 * (W + 1) + x0] + hsat[y0 * (W + 1) + x0]) / ((x1 - x0) * (y1 - y0)); }
  buildHsat();
  sc.anchors = {};
  (city.places || []).forEach(function (pl) {
    var spec = heroSpec(pl), cx = pl.position[0] * S + (spec.dx || 0), cy = pl.position[1] * S + (spec.dy || 0), best = null;
    for (var rad = 0; rad <= 90 && !best; rad += 6) for (var a = 0; a < (rad ? 16 : 1) && !best; a++) {
      var ox = cx + Math.cos(a / 16 * Math.PI * 2) * rad - spec.w / 2, oy = cy + Math.sin(a / 16 * Math.PI * 2) * rad - spec.d / 2;
      if (spec.water || heroFree(ox, oy, ox + spec.w, oy + spec.d) > (spec.free || 0.97)) best = [ox, oy];
    }
    if (!best) { best = [cx - spec.w / 2, cy - spec.d / 2]; sc.warnings = (sc.warnings || []).concat(pl.id + ' has no free lot'); }
    var x0 = Math.round(best[0]), y0 = Math.round(best[1]), x1 = x0 + spec.w, y1 = y0 + spec.d;
    reserve(x0, y0, x1, y1); for (var hy = y0; hy < y1; hy++) for (var hx = x0; hx < x1; hx++) if (hx >= 0 && hy >= 0 && hx < W && hy < H) heroRes[hy * W + hx] = 1; if (spec.ground !== -1) sc.fill(x0, y0, x1, y1, spec.ground || 4);
    var b = spec.make(sc, x0, y0, x1, y1, pl, opt);
    b.place = { id: pl.id, title: pl.title || pl.id, kind: pl.icon, color: (PIN[pl.icon] || PIN.sale).color, glyph: (PIN[pl.icon] || PIN.sale).glyph };
    sc.anchors[pl.id] = b;
    buildSat(); buildHsat();
  });
  // the big one-offs and the elevated railway (landmarks.js), round the places
  (city.features || []).forEach(function (f) {
    if (f.kind === 'rail') { viaduct(sc, P2(f.path), f.stations, g, bar, W, H); buildSat(); buildHsat(); return; }
    var spec = featureSpec(f); if (!spec) return;
    var cx = f.at[0] * S, cy = f.at[1] * S, best = null;
    for (var rad = 0; rad <= 150 && !best; rad += 6) for (var a = 0; a < (rad ? 16 : 1) && !best; a++) {
      var ox = cx + Math.cos(a / 16 * Math.PI * 2) * rad - spec.w / 2, oy = cy + Math.sin(a / 16 * Math.PI * 2) * rad - spec.d / 2;
      if (heroFree(ox, oy, ox + spec.w, oy + spec.d) > (spec.free || 0.9)) best = [ox, oy];
    }
    if (!best) { sc.warnings = (sc.warnings || []).concat(f.kind + ' has no room'); return; }
    var x0 = Math.round(best[0]), y0 = Math.round(best[1]), x1 = x0 + spec.w, y1 = y0 + spec.d;
    reserve(x0, y0, x1, y1); for (var hy = y0; hy < y1; hy++) for (var hx = x0; hx < x1; hx++) if (hx >= 0 && hy >= 0 && hx < W && hy < H) heroRes[hy * W + hx] = 1;
    if (spec.ground !== -1) sc.fill(x0, y0, x1, y1, spec.ground);
    spec.make(sc, x0, y0, x1, y1, f);
    buildSat(); buildHsat();
  });
  var heroes = Object.keys(sc.anchors).map(function (id) { return sc.anchors[id]; });

  // 5. district grids: streets, sidewalks, lots and the building set of each style
  // A lot in front of a place's building (lower on screen and across its middle) keeps below the
  // building's footing, so every place can be seen: right in front the ground opens up as a plaza,
  // car park or garden, and further out the buildings step up.
  function heroRoom(lot) {
    var room = 1e9;
    for (var i = 0; i < heroes.length; i++) {
      var h = heroes[i], h0 = h.x0 - h.y1, h1 = h.x1 - h.y0, mid = (h0 + h1) / 2, half = (h1 - h0) * 0.35;
      if (lot[2] - lot[1] <= mid - half || lot[0] - lot[3] >= mid + half || lot[2] + lot[3] <= h.x0 + h.y0) continue;
      room = Math.min(room, Math.max(0, (lot[0] + lot[1] - h.x1 - h.y1) / 2 + 14));
    }
    return room;
  }
  var lamps = {};
  function fit(lot, min) { return fitLot(lot, min, freeFrac); }
  function onFront(lot) {
    var pts = [[lot[0] - 4, (lot[1] + lot[3]) / 2], [lot[2] + 4, (lot[1] + lot[3]) / 2], [(lot[0] + lot[2]) / 2, lot[1] - 4], [(lot[0] + lot[2]) / 2, lot[3] + 4]];
    for (var i = 0; i < 4; i++) { var x = pts[i][0] | 0, y = pts[i][1] | 0; if (x >= 0 && y >= 0 && x < W && y < H && front[y * W + x]) return true; }
    return false;
  }
  function lampAt(x, y) { var key = (x >> 3) + ',' + (y >> 3); if (lamps[key]) return; lamps[key] = 1; if (g[(y | 0) * W + (x | 0)] >= 2) addLamp(sc, x, y); }
  city.districts.forEach(function (d, k) {
    var st = STYLE[d.id], gr = GRIDS[st]; if (!gr) return;
    var bw = gr[0], bd = gr[1], sw = gr[2], av = gr[3], px = bw + sw, py = bd + sw;
    var xs = d.outline.map(function (p) { return p[0] * S; }), ys = d.outline.map(function (p) { return p[1] * S; });
    var X0 = Math.max(0, Math.floor(Math.min.apply(null, xs))), X1 = Math.min(W - 1, Math.ceil(Math.max.apply(null, xs))), Y0 = Math.max(0, Math.floor(Math.min.apply(null, ys))), Y1 = Math.min(H - 1, Math.ceil(Math.max.apply(null, ys)));
    var green = gr[4] === 3;
    for (var y = Y0; y <= Y1; y++) for (var x = X0; x <= X1; x++) {
      var idx = y * W + x; if (dmap[idx] !== k || g[idx] < 2 || bar[idx]) continue;
      var mx = ((x % px) + px) % px, my = ((y % py) + py) % py, onX = mx < sw, onY = my < sw;
      if (onX || onY) { g[idx] = 5; var lx = Math.floor(x / px), ly = Math.floor(y / py); if ((onX && !onY && lx % av === 0 && mx === (sw >> 1) && y % 12 < 6) || (onY && !onX && ly % av === 0 && my === (sw >> 1) && x % 12 < 6)) g[idx] = 6; }
      else if (green && (mx < sw + 3 || my < sw + 3 || mx >= px - 3 || my >= py - 3)) g[idx] = 4;
    }
    buildSat();
    var lr = rngf(k * 7919 + 13);
    for (var by = Math.floor(Y0 / py); by * py <= Y1; by++) for (var bx = Math.floor(X0 / px); bx * px <= X1; bx++) {
      var bx0 = bx * px + sw, by0 = by * py + sw, bx1 = bx0 + bw, by1 = by0 + bd;
      lampAt(bx1 + 2, by1 + 2); if (!green) lampAt(bx0 - 3, by1 + 2);
      var min = st === 'house' || st === 'deco' || st === 'deco_tall' ? 20 : 26;
      var inside = function (lot, all) { var pts = all ? [[0.5, 0.5], [0.1, 0.1], [0.9, 0.1], [0.1, 0.9], [0.9, 0.9]] : [[0.5, 0.5]]; return pts.every(function (q) { return dmap[Math.floor(lot[1] + (lot[3] - lot[1]) * q[1]) * W + Math.floor(lot[0] + (lot[2] - lot[0]) * q[0])] === k; }); };
      var place = function (lot0, depth) {
        var lot = fit(lot0, min);
        if (!lot || !inside(lot, depth > 0)) {
          // cut by a road, a canal or the district's edge: try each half, so the block still fills
          var w0 = lot0[2] - lot0[0], d0 = lot0[3] - lot0[1];
          if (depth < 2 && Math.max(w0, d0) >= 2 * min + 8) {
            if (w0 >= d0) { var xm = lot0[0] + Math.round(w0 / 2); place([lot0[0], lot0[1], xm - 2, lot0[3]], depth + 1); place([xm + 2, lot0[1], lot0[2], lot0[3]], depth + 1); }
            else { var ym = lot0[1] + Math.round(d0 / 2); place([lot0[0], lot0[1], lot0[2], ym - 2], depth + 1); place([lot0[0], ym + 2, lot0[2], lot0[3]], depth + 1); }
          }
          return;
        }
        var room = heroRoom(lot);
        if (room < 26) { forecourt(sc, st, lot, lr); return; }
        if (lr() < gr[5]) { openLot(sc, st, lot, lr); return; }
        dress(sc, st, lot, lr, d.id, room, onFront(lot), depth === 0 && lot0.big && lot[2] - lot[0] > 50 && lot[3] - lot[1] > 50);
      };
      lots(st, bx0 + 3, by0 + 3, bx1 - 3, by1 - 3, lr).forEach(function (lot0) { place(lot0, 0); });
    }
  });

  // 5b. Greater Miami's own streets and lots: suburbs, estates, farms, wetland, mangroves (greater.js)
  greaterMiami({ sc: sc, city: city, g: g, W: W, H: H, dmap: dmap, bar: bar, lampAt: lampAt });

  // 6. water: shallows along every shore
  var dist = new Uint8Array(N).fill(255), q = new Int32Array(N), qh = 0, qt = 0;
  for (var i2 = 0; i2 < N; i2++) if (g[i2] >= 2) { dist[i2] = 0; q[qt++] = i2; }
  while (qh < qt) { var c = q[qh++], dd = dist[c]; if (dd >= 12) continue; var cx2 = c % W, cy2 = (c / W) | 0; var nb = [cx2 > 0 ? c - 1 : -1, cx2 < W - 1 ? c + 1 : -1, cy2 > 0 ? c - W : -1, cy2 < H - 1 ? c + W : -1]; for (var n = 0; n < 4; n++) { var e = nb[n]; if (e >= 0 && dist[e] === 255) { dist[e] = dd + 1; q[qt++] = e; if (g[e] < 2) g[e] = 1; } } }

  // 7. props: palms on the boulevards, lamps along roads, parks, beaches, piers, the port, the airport
  roads.forEach(function (rd) {
    var w = roadWidth(rd), palm = PALM_ROADS[rd.title];
    walkPath(rd.path, function (x, y, dx, dy, k) {
      var side = (Math.floor(k / 36) % 2) ? 1 : -1, o = w / 2 + 2.5;
      if (k % 36 === 0) lampAt(x - dy * o * side, y + dx * o * side);
      if (palm && k % 22 === 11) { var px2 = x - dy * (o + 0.5), py2 = y + dx * (o + 0.5), qx = x + dy * (o + 0.5), qy = y - dx * (o + 0.5); if (g[(py2 | 0) * W + (px2 | 0)] >= 2) addPalm(sc, px2, py2, 20 + (k % 7), k); if (g[(qy | 0) * W + (qx | 0)] >= 2) addPalm(sc, qx, qy, 21 + (k % 5), k + 3); }
    });
  });
  var pr = rngf(77);
  for (var yy = 0; yy < H; yy += 14) for (var xx = 0; xx < W; xx += 14) {
    var x3 = xx + pr() * 10, y3 = yy + pr() * 10, i3 = (y3 | 0) * W + (x3 | 0);
    if (g[i3] === 3 && bar[i3] && pr() < 0.6) { if (pr() < 0.45) addPalm(sc, x3, y3, 20 + Math.floor(pr() * 9), Math.floor(pr() * 1000)); else addTree(sc, x3, y3, 5 + Math.floor(pr() * 3), Math.floor(pr() * 100)); }
    else if (g[i3] === 2 && pr() < 0.16) { var uc = [[C('#ff5f7e'), C('#f6f1e6')], [C('#3fb8d6'), C('#f6f1e6')], [C('#ffd23f'), C('#ff7a3f')], [C('#7fe08a'), C('#f6f1e6')]][Math.floor(pr() * 4)]; sc.sprites.push({ sp: umbrellaSprite(uc[0], uc[1]), X: x3, Y: y3 }); }
  }
  lifeguards(sc, city, P2, pr);
  city.piers.forEach(function (p) { var pp = P2(p); for (var s = 0; s + 1 < pp.length; s++) pierDeck(sc, pp[s], pp[s + 1], 6); var end = pp[pp.length - 1]; boatParts(end[0] + 9, end[1], 1, [C('#f6f1e6'), C('#ff8fb3'), C('#5fd3e0')][Math.floor(pr() * 3)]).forEach(function (pt) { sc.add(pt); }); });
  city.lighthouses.forEach(function (l) { lighthouse(sc, l[0] * S, l[1] * S); });
  port(sc, city, P2, g, W, H);
  airport(sc, city, P2, g, W, H);
  sc.dmap = dmap;
  return sc;
}

// Shrinks a lot away from whatever blocks it (a road, the shore) until it is clear.
function fitLot(lot, minSize, freeFrac) {
  var x0 = lot[0], y0 = lot[1], x1 = lot[2], y1 = lot[3];
  for (var it = 0; it < 14; it++) {
    if (freeFrac(x0, y0, x1, y1) >= 0.99) return [x0, y0, x1, y1];
    var c = [freeFrac(x0, y0, x0 + 4, y1), freeFrac(x1 - 4, y0, x1, y1), freeFrac(x0, y0, x1, y0 + 4), freeFrac(x0, y1 - 4, x1, y1)], k = c.indexOf(Math.min.apply(null, c));
    if (k === 0) x0 += 4; else if (k === 1) x1 -= 4; else if (k === 2) y0 += 4; else y1 -= 4;
    if (x1 - x0 < minSize || y1 - y0 < minSize) return null;
  }
  return null;
}
// How a block splits into lots, per style.
function lots(st, x0, y0, x1, y1, r) {
  var out = [], w = x1 - x0, d = y1 - y0;
  if ((st === 'house' || st === 'village' || st === 'midrise') && r() < 0.08) { var whole = [x0, y0, x1, y1]; whole.big = true; return [whole]; }
  function alongY(min, max, xa, xb) { var y = y0; while (y < y1 - min + 0.5) { var s = Math.min(y1 - y, Math.round(min + r() * (max - min))); if (y1 - (y + s) < min) s = y1 - y; out.push([xa, y, xb, y + s]); y += s; } }
  if (st === 'tower' || st === 'tower_low') { if (d > 64 && r() < 0.45) { out.push([x0, y0, x1, y0 + d / 2]); out.push([x0, y0 + d / 2, x1, y1]); } else out.push([x0, y0, x1, y1]); }
  else if (st === 'deco' || st === 'deco_tall') alongY(30, 46, x0, x1);
  else if (st === 'house') { var mid = x0 + Math.round(w / 2); alongY(22, 30, mid, x1); alongY(22, 30, x0, mid); }
  else if (st === 'village' || st === 'midrise' || st === 'midrise_low') { var mx = x0 + Math.round(w / 2), my = y0 + Math.round(d / 2); out.push([x0, y0, mx, my], [mx, y0, x1, my], [x0, my, mx, y1], [mx, my, x1, y1]); }
  else if (st === 'warehouse') { if (r() < 0.5) out.push([x0, y0, x1, y1]); else { var m2 = y0 + Math.round(d / 2); out.push([x0, y0, x1, m2], [x0, m2, x1, y1]); } }
  else if (st === 'industrial') { var t = r(); if (t < 0.4) out.push([x0, y0, x1, y1]); else if (t < 0.75) { var m3 = x0 + Math.round(w * (0.4 + r() * 0.2)); out.push([x0, y0, m3, y1], [m3, y0, x1, y1]); } else { var m4 = y0 + Math.round(d / 2); out.push([x0, y0, x1, m4], [x0, m4, x1, y1]); } }
  else out.push([x0, y0, x1, y1]);
  return out;
}
// A lot left open: a car park, a pocket park or a plaza.
function openLot(sc, st, lot, r) {
  var x0 = lot[0], y0 = lot[1], x1 = lot[2], y1 = lot[3];
  if (st === 'industrial') { truckYard(sc, x0, y0, x1, y1, r); return; }
  if (st === 'village' || st === 'mansion' || st === 'sparse' || r() < 0.35) { sc.fill(x0, y0, x1, y1, 3); var n = 1 + Math.floor(r() * 3); for (var k = 0; k < n; k++) { var X = x0 + 4 + r() * (x1 - x0 - 8), Y = y0 + 4 + r() * (y1 - y0 - 8); if (r() < 0.5) addPalm(sc, X, Y, 20 + Math.floor(r() * 8), Math.floor(r() * 999)); else addTree(sc, X, Y, 5 + Math.floor(r() * 3), Math.floor(r() * 99)); } return; }
  sc.fill(x0, y0, x1, y1, 9);
  for (var x = x0 + 3; x < x1 - 3; x += 8) sc.fill(x, y0 + 2, x + 1, y0 + 12, 10);
  var cols = [C('#c94d4d'), C('#e8e1d2'), C('#4d78c9'), C('#3f9c7a'), C('#f2c14e'), C('#2f2c3a'), C('#ff8fb3')];
  for (var x2 = x0 + 7; x2 < x1 - 5; x2 += 8) if (r() < 0.6) addParked(sc, x2, y0 + 7, 'Y', r() < 0.5 ? 1 : -1, cols[Math.floor(r() * cols.length)], { lights: false });
}
// The open ground in front of a place's building: a plaza with palms and a lamp in the city,
// otherwise the open lot of the neighbourhood.
function forecourt(sc, st, lot, r) {
  if (st !== 'tower' && st !== 'tower_low' && st !== 'deco' && st !== 'deco_tall' && st !== 'midrise' && st !== 'midrise_low') { openLot(sc, st, lot, r); return; }
  var x0 = lot[0], y0 = lot[1], x1 = lot[2], y1 = lot[3];
  sc.fill(x0, y0, x1, y1, 12);
  for (var X = x0 + 6; X < x1 - 3; X += 14) for (var Y = y0 + 6; Y < y1 - 3; Y += 14) if (r() < 0.55) addPalm(sc, X + r() * 3, Y + r() * 3, 20 + Math.floor(r() * 8), Math.floor(r() * 999));
  addLamp(sc, x1 - 2, y1 - 2);
}
// The most floors that keep a building under a height.
function fewer(F, height, room) { while (F > 1 && height(F) > room) F--; return F; }
// The building set of each style, no taller than room.
function dress(sc, st, lot, r, did, room, front, big) {
  var x0 = lot[0], y0 = lot[1], x1 = lot[2], y1 = lot[3], seed = Math.floor(r() * 1e6);
  room = room || 1e9;
  var made = catalogue(sc, st, lot, r, did, room, front, big, seed);
  if (made !== undefined) return made;
  var glassH = function (F) { return 18 + F * 6; }, midH = function (F) { return 8 + F * 7; };
  switch (st) {
    case 'tower': return glassTower(sc, x0, y0, x1, y1, { floors: fewer(10 + Math.floor(r() * 16), glassH, room), seed: seed });
    case 'tower_low': return r() < 0.55 ? glassTower(sc, x0, y0, x1, y1, { floors: fewer(6 + Math.floor(r() * 7), glassH, room), seed: seed }) : midTower(sc, x0, y0, x1, y1, { floors: fewer(6 + Math.floor(r() * 5), midH, room), seed: seed });
    case 'deco': return decoHotel(sc, x0, y0, x1, y1, { floors: 3 + Math.floor(r() * 3), fin: r() < 0.35, sign: ['SOL', 'MAR', 'LUNA', 'PALMA', 'BREEZE', 'TIDE', 'CORAL', 'NOVA', 'ROYAL', 'STAR'][Math.floor(r() * 10)], chamfer: r() < 0.4 ? 6 : 0, setback: 5 + Math.floor(r() * 4), seed: seed, terrace: r() < 0.6 });
    case 'deco_tall': return r() < 0.5 ? midTower(sc, x0, y0, x1, y1, { floors: fewer(7 + Math.floor(r() * 6), midH, room), sign: r() < 0.4 ? ['SURF', 'TIDES', 'ATLAS', 'PEARL', 'SANDS'][Math.floor(r() * 5)] : null, seed: seed }) : decoHotel(sc, x0, y0, x1, y1, { floors: 4 + Math.floor(r() * 3), fin: r() < 0.3, sign: 'BEACH', setback: 6, seed: seed });
    case 'house': return (x1 - x0 < 30 && r() < 0.55) || did === 'little_havana' && r() < 0.35 ? havanaShop(sc, x0, y0, x1, y1, { floors: 1 + (r() < 0.4 ? 1 : 0), sign: r() < 0.5 ? ['FRUTAS', 'BARBER', 'TIENDA', 'SALSA', 'PAN', 'CAFE', 'FLORES', 'MARKET'][Math.floor(r() * 8)] : null, awning: r() < 0.5 ? [[C('#2f8f6a'), C('#d8392f'), C('#3a6fb0'), C('#f2a13a')][Math.floor(r() * 4)], C('#f6efe2')] : null, seed: seed, setback: 3 }) : havanaHouse(sc, x0, y0, x1, y1, { seed: seed });
    case 'village': return villa(sc, x0, y0, x1, y1, { seed: seed });
    case 'warehouse': return warehouse(sc, x0, y0, x1, y1, { seed: seed });
    case 'midrise': case 'midrise_low': return apartment(sc, x0, y0, x1, y1, { seed: seed, floors: fewer(st === 'midrise_low' ? 2 + Math.floor(r() * 2) : 3 + Math.floor(r() * 4), function (F) { return F * 8 + 9; }, room) });
    case 'mansion': return villa(sc, x0, y0, x1, y1, { seed: seed, big: true });
    case 'sparse': return havanaHouse(sc, x0, y0, x1, y1, { seed: seed });
    case 'port': if (r() < 0.5) containerYard(sc, x0, y0, x1, y1, seed); else warehouse(sc, x0, y0, x1, y1, { seed: seed, mural: false, height: 18 }); return null;
    case 'industrial': return industrialLot(sc, x0, y0, x1, y1, r, seed);
  }
}
function lifeguards(sc, city, P2, r) {
  var cols = [[C('#ff8fb3'), C('#ffe27a')], [C('#5fd3e0'), C('#f6f1e6')], [C('#ffb15c'), C('#c3a6f2')], [C('#7fe08a'), C('#ff8fb3')]];
  city.beaches.forEach(function (poly) {
    var pp = P2(poly), xs = pp.map(function (p) { return p[0]; }), ys = pp.map(function (p) { return p[1]; }), x0 = Math.min.apply(null, xs), x1 = Math.max.apply(null, xs), y0 = Math.min.apply(null, ys), y1 = Math.max.apply(null, ys), k = 0;
    for (var y = y0 + 60; y < y1 - 40; y += 150) {
      var best = -1; for (var x = x1; x > x0; x--) { var i = (Math.floor(y)) * sc.W + Math.floor(x); if (sc.g[i] === 2) { best = x; break; } }
      if (best > 0) { var c = cols[k++ % cols.length]; lifeguard(sc, best - 22, y, c[0], c[1]); }
    }
  });
}
function port(sc, city, P2, g, W, H) {
  city.yards.forEach(function (y, n) {
    var x0 = y[0] * S, y0 = y[1] * S, x1 = x0 + y[2] * S, y1 = y0 + y[3] * S;
    containerYard(sc, x0 + 4, y0 + 4, x1 - 4, y1 - 4, 900 + n);
    for (var k = 0; k < 3; k++) crane(sc, x0 + 30 + k * ((x1 - x0 - 60) / 2), y0 - 14, 14);
  });
  var dd = city.districts.filter(function (d) { return d.id === 'dodge_island'; })[0];
  if (dd) { var xs = dd.outline.map(function (p) { return p[0] * S; }), ys = dd.outline.map(function (p) { return p[1] * S; }); var X0 = Math.min.apply(null, xs), Y0 = Math.min.apply(null, ys), X1 = Math.max.apply(null, xs);
    cruiseShipX(sc, X0 + (X1 - X0) * 0.3, Y0 - 18, 150, 31); cruiseShipX(sc, X0 + (X1 - X0) * 0.68, Y0 - 18, 130, 37); }
}
// A cruise ship lying along X.
function cruiseShipX(sc, X, Y, L, seed) {
  var hull = C('#f4f2ec'), band = C('#2a3f6e');
  sc.add(boxP(X - L / 2, Y - 12, -WD, X + L / 2, Y + 12, 8, function (o, fc, u, v) { setA(o, hull); if (!fc || fc.f === 'T') { setA(o, C('#c9b28e')); return; } var vi = Math.floor(v + 2); if (vi < 3) setA(o, band); else if (vi % 3 === 1 && Math.floor(u) % 2 === 0) glassCell(o, { oid: seed }, vi, Math.floor(u / 2), 0, 1); }));
  for (var k = 0; k < 4; k++) { var inset = 2 + k * 2; sc.add(boxP(X - L / 2 + 8 + k * 4, Y - 12 + inset, 8 + k * 5, X + L / 2 - 12 - k * 3, Y + 12 - inset, 13 + k * 5, (function (kk) { return function (o, fc, u, v) { setA(o, hull); if (!fc || fc.f === 'T') { setA(o, C('#e6e1d6')); return; } var vi = Math.floor(v); if (vi % 5 >= 2 && vi % 5 < 4 && Math.floor(u) % 3) glassCell(o, { oid: seed + 7 }, Math.floor(vi / 5) + kk * 3, Math.floor(u / 3), vi % 5 - 2, 2); }; })(k))); }
  sc.add(boxP(X + L / 2 - 30, Y - 4, 33, X + L / 2 - 20, Y + 4, 44, function (o, fc, u, v) { setA(o, Math.floor(v) > 7 ? C('#1e2a44') : C('#d8392f')); }));
  for (var s = 0; s < 3; s++) sc.add(boxP(X - L / 2 + 22 + s * 28, Y - 2, 28, X - L / 2 + 30 + s * 28, Y + 2, 29, poolMat));
}
function airport(sc, city, P2, g, W, H) {
  if (!city.airfield || !city.airfield.length) return;
  var pp = P2(city.airfield), xs = pp.map(function (p) { return p[0]; }), ys = pp.map(function (p) { return p[1]; }), X0 = Math.min.apply(null, xs), X1 = Math.max.apply(null, xs), Y0 = Math.min.apply(null, ys), Y1 = Math.max.apply(null, ys);
  var tx = X1 - 70, ty = (Y0 + Y1) / 2 - 60; if (g[Math.floor(ty) * W + Math.floor(tx)] >= 2) { hangar(sc, tx, ty, tx + 40, ty + 120, 5); for (var k = 0; k < 4; k++) plane(sc, tx - 22, ty + 15 + k * 30, 'X'); }
}

// ---- hero places: a building that tells each place's story ----
// A lit sign standing on the front edge of a flat roof.
function roofSign(sc, b, text, neon) {
  if (!text) return b;
  var w = text.length * 4 + 5, cy = (b.y0 + b.y1) / 2, H = b.H || b.top;
  signBox(sc, b, b.x1 - 7, cy - w / 2, H, b.x1 - 6, cy + w / 2, H + 8, text, neon, 'R');
  sc.add(boxP(b.x1 - 9, cy - w / 2 + 2, H, b.x1 - 8, cy - w / 2 + 3, H + 6, flat(C('#5a5560')), b)); sc.add(boxP(b.x1 - 9, cy + w / 2 - 3, H, b.x1 - 8, cy + w / 2 - 2, H + 6, flat(C('#5a5560')), b));
  return b;
}
function heroSpec(pl) {
  var title = pl.title || pl.id, greater = greaterHero(pl, title);
  if (greater) return greater;
  switch (pl.id) {
    case 'club_azul': return { w: 92, d: 48, make: function (sc, x0, y0, x1, y1, p, opt) { return clubAzul(sc, x0, y0, x1, y1, opt.wrecked && opt.wrecked[p.id]); } };
    case 'night_window': return { w: 44, d: 40, make: function (sc, x0, y0, x1, y1, p, opt) { return nightWindow(sc, x0, y0, x1, y1, opt.wrecked && opt.wrecked[p.id]); } };
    case 'sunset_motors': return { w: 96, d: 86, ground: 9, make: function (sc, x0, y0, x1, y1) { return sunsetMotors(sc, x0, y0, x1, y1); } };
  }
  // a dispatch kiosk with a clear awning at the end of a pier from the downtown shore
  if (pl.id === 'tide_pier') return { w: 64, d: 30, water: true, ground: 8, make: function (sc, x0, y0, x1, y1) { var b = havanaShop(sc, x0 + 18, y0 + 4, x1 - 8, y1 - 4, { floors: 1, sign: 'TIDE PIER', signInk: C('#1f5f86'), signNeon: C('#7ff3ff'), wall: C('#5fc2c9'), awning: [C('#f6efe2'), C('#2f6fa8')], seed: 4100, setback: 2, name: title }), m = mark(sc); pierDeck(sc, [x0 - 26, (y0 + y1) / 2], [x0 + 1, (y0 + y1) / 2], 8); adopt(sc, b, m); sc.shops.push([x1 - 4, (y0 + y1) / 2, 8, 1.2]); addLamp(sc, x0 + 4, y0 + 3); return b; } };
  if (pl.id === 'palm_arcade') return { w: 88, d: 60, ground: 12, make: function (sc, x0, y0, x1, y1) { return palmArcade(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'halo_lobby') return { w: 64, d: 52, ground: 12, make: function (sc, x0, y0, x1, y1) { return haloTower(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'marco_wharf') return { w: 84, d: 64, ground: 9, free: 0.85, make: function (sc, x0, y0, x1, y1) { return freightDepot(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'body_shop') return { w: 72, d: 52, ground: 9, make: function (sc, x0, y0, x1, y1) { return bodyShop(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'lockup') return { w: 64, d: 56, ground: 9, make: function (sc, x0, y0, x1, y1) { return lockupYard(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'hotel_mirage') return { w: 68, d: 56, make: function (sc, x0, y0, x1, y1) { return mirageHotel(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.id === 'starling_estate') return { w: 52, d: 44, free: 0.9, make: function (sc, x0, y0, x1, y1) { return starlingEstate(sc, x0, y0, x1, y1, { name: title }); } };
  // a landing off the south shore of its little island, below the causeway
  if (pl.id === 'lantern_steps') return { w: 40, d: 26, dy: 33, water: true, ground: -1, make: function (sc, x0, y0, x1, y1) { return landing(sc, x0, y0, x1, y1, { name: title }); } };
  if (pl.district === 'venetian_islands' || pl.district === 'star_island') return { w: 44, d: 36, free: 0.9, make: function (sc, x0, y0, x1, y1) { return villa(sc, x0, y0, x1, y1, { seed: 6000 + pl.id.length, big: true, name: title }); } };
  var st = STYLE[pl.district] || 'house', sign = { tide_pier: 'TIDE PIER', palm_arcade: 'ARCADE', halo_lobby: 'HALO', violet_yard: 'VIOLET', lockup: 'LOCK-UP', marco_wharf: 'MARCO', warehouse: 'DOCK 9', body_shop: 'BODY SHOP', hotel_mirage: 'MIRAGE', lantern_steps: null, starling_estate: null, safe_house: null, stash_flat: null }[pl.id] || HERO_SIGNS[pl.id];
  return { w: 64, d: 52, make: function (sc, x0, y0, x1, y1) {
    var seed = 7000 + pl.id.length * 131 + pl.id.charCodeAt(0);
    switch (st) {
      case 'tower': return glassTower(sc, x0, y0, x1, y1, { floors: 22, seed: seed, crownNeon: P.mint, name: title });
      case 'warehouse': return roofSign(sc, warehouse(sc, x0, y0, x1, y1, { seed: seed, mural: true, name: title }), sign, P.violet);
      case 'midrise': return apartment(sc, x0, y0, x1, y1, { seed: seed, floors: 4, name: title });
      case 'port': return roofSign(sc, warehouse(sc, x0, y0, x1, y1, { seed: seed, mural: false, height: 20, name: title, lit: true }), sign, P.warm);
      case 'deco_tall': return midTower(sc, x0, y0, x1, y1, { floors: 9, sign: sign, seed: seed, name: title });
      case 'deco': return havanaShop(sc, x0, y0, x1, y1, { floors: 1, sign: sign, seed: seed, name: title, setback: 4, awning: [C('#3fb8d6'), C('#f6efe2')] });
      case 'mansion': return villa(sc, x0, y0, x1, y1, { seed: seed, big: true, name: title });
      default: return havanaShop(sc, x0, y0, x1, y1, { floors: 2, sign: sign, seed: seed, name: title, setback: 4 });
    }
  } };
}
