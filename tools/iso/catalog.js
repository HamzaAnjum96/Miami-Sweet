// Miami Sweet: the catalogue of ordinary buildings that gives each neighbourhood its own look.
// Homes: Caribbean bungalows, Mediterranean houses, mid-century homes, townhouse rows, garden
// apartments, trailer parks and condo towers. Main roads: gas stations, fast food, motels, big-box
// stores, garages. Big lots: churches, schools with their fields, parking garages. Every builder
// varies its own colours, roofs and details, so no two streets repeat.

var CARIB = [C('#3fb8c9'), C('#ff8a73'), C('#f6d55c'), C('#b48cff'), C('#8fd16a'), C('#ff9ec4'), C('#f2a65a'), C('#6fd0b0'), C('#79a8f2')];
var SOFT = [C('#e9d8c0'), C('#d9e2d0'), C('#e8d2d2'), C('#d4dde6'), C('#efe4c8'), C('#e2d6e8'), C('#f0dcc8')];
var MED = [C('#f3e3c8'), C('#efd2b0'), C('#e8c8a0'), C('#f5e8d8'), C('#e9d8c0'), C('#f2dcc4'), C('#e6cfae')];
var MIMO = [C('#f4f1ea'), C('#e6f2f0'), C('#f2ecd8'), C('#dcebf2'), C('#f2e6ea')];
var ACCENT = [C('#3fb8c9'), C('#ff8a73'), C('#f2c14e'), C('#7fb8e8'), C('#9ad18b'), C('#e88ab8')];
var ROOF_METAL = [C('#9aa1a8'), C('#b5bcc2'), C('#7f8a94'), C('#a8562e')];
// painted tin roofs, for Little Haiti's bungalows
var ROOF_PAINT = [C('#3f8f86'), C('#b8423c'), C('#4f7fb0'), C('#6f9a4a'), C('#c9783a'), C('#8a4fb0')];
var CROWNS = [P.pink, P.cyan, P.mint, P.violet, P.warm];
// How tall a district's towers run: [fewest floors, most].
var SKYLINE = { downtown: [16, 46], brickell: [18, 52], edgewater: [14, 40], sunny_isles: [22, 50], aventura: [16, 38], bal_harbour: [12, 30], mid_beach: [10, 28], north_bay_village: [8, 18], key_biscayne: [8, 16] };
var FOOD = ['POLLO', 'TACOS', 'BURGER', 'PIZZA', 'SUBS', 'WINGS', 'DELI', 'CAFE', 'ARROZ', 'SUSHI', 'GRILL', 'NOODLE'];
var BIG = ['HOME', 'MART', 'FOODS', 'SUPER', 'DEPOT', 'PETS', 'TOOLS', 'OUTLET'];
var BOARDS = ['SALE', 'CONDOS', 'RADIO', 'LAWYER', 'TACOS', 'BANK', 'SOLAR', 'RENT', 'CARS', 'PHONES'];

function metalMat(c) { return function (o, fc, u) { setA(o, (Math.floor(u) % 2) ? c : mul(c, 0.86)); if (fc && fc.f === 'G') setA(o, mul(c, 0.95)); }; }
function pick(r, list) { return list[Math.floor(r() * list.length)]; }
// A see-through chain-link or screen panel: only a fine grid of wire shows.
function meshMat(c, every) { return function (o, fc, u, v) { var ui = Math.floor(u), vi = Math.floor(v); if (ui % every && vi % every) { o.skip = true; return; } setA(o, c); }; }
// Windows in a wall: rows per floor, a dark frame, glass that lights at night.
function windowed(b, wall, fh, opt) {
  opt = opt || {};
  return function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, opt.cap || mul(wall, 0.95)); return; }
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    var vf = vi % fh, cw = opt.cw || 5;
    if (opt.band && vf === fh - 1) { setA(o, opt.band); return; }
    if (vf >= 2 && vf < fh - 2 && (ui % cw) >= 1 && (ui % cw) < cw - 1 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, vi / fh | 0, (ui / cw | 0) + (fc.f === 'L' ? 40 : 0), vf - 2, fh - 4);
  };
}

// ---- homes ----
// A one-storey Caribbean bungalow: a bright wall, a metal or tiled roof, a porch, a chain-link fence.
function bungalow(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Bungalow' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 53);
  var wall = b.wall || pick(r, p.palette || CARIB), trim = C('#f6f1e6'), hx0 = x0 + 3, hy0 = y0 + 4, hx1 = x1 - 9, hy1 = y1 - 4, H = 7;
  sc.fill(x0, y0, x1, y1, 3);
  var mat = function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(wall, 0.78)); return; }
    if (fc.f === 'R' && Math.abs(u - fc.Lu / 2) < 1.5 && vi < 5) { setA(o, mul(wall, 0.55)); return; }
    var cu = ui % 6;
    if (vi >= 2 && vi < 5 && cu >= 2 && cu < 4 && ui > 1 && ui < fc.Lu - 2) { glassCell(o, b, 0, (ui / 6 | 0) + (fc.f === 'L' ? 20 : 0), vi - 2, 3); return; }
    if (vi >= 2 && vi < 5 && (cu === 1 || cu === 4) && ui > 1 && ui < fc.Lu - 2) setA(o, trim);
  };
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, mat, b));
  var metal = r() < 0.55, rc = metal ? pick(r, p.palette === CARIB && r() < 0.6 ? ROOF_PAINT : ROOF_METAL) : null;
  if (r() < 0.5) sc.add(gableP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.55, metal ? metalMat(rc) : tileMat(), b));
  else sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.45, undefined, metal ? metalMat(rc) : tileMat(P.shingle, P.shingle2, mul(P.shingle, 1.04)), b));
  sc.add(shedX(hx1, hy0 + 2, hy1 - 2, H - 1, 4, 0.3, 1, metal ? metalMat(rc) : flat(trim), b));
  sc.add(boxP(hx1 + 3, hy0 + 2, 0, hx1 + 3.6, hy0 + 2.6, H - 2, flat(trim), b)); sc.add(boxP(hx1 + 3, hy1 - 2.6, 0, hx1 + 3.6, hy1 - 2, H - 2, flat(trim), b));
  if (r() < 0.6) sc.add(boxP(x1 - 0.6, y0 + 1, 0, x1, y1 - 1, 3, meshMat(C('#a9adb3'), 2), b));
  if (r() < 0.5) { sc.fill(hx1 + 1, hy1 - 6, x1 - 1, hy1, 23); addParked(sc, x1 - 4, hy1 - 3, 'X', 1, pick(r, CARS), { lights: false, b: b }); }
  if (r() < 0.75) addTree(sc, x0 + 2 + r() * 3, y0 + 2 + r() * (y1 - y0 - 4), 5 + Math.floor(r() * 3), Math.floor(r() * 100), b);
  return b;
}
// A Mediterranean house: two storeys of stucco under barrel tile, arched windows, sometimes a tower.
function medHouse(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Mediterranean house' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 59);
  var wall = b.wall || pick(r, MED), hx0 = x0 + 3, hy0 = y0 + 3, hx1 = x1 - 8, hy1 = y1 - 3, H = Math.min(15, p.room || 99);
  sc.fill(x0, y0, x1, y1, 3);
  var mat = function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    var vf = vi % 7, cu = ui % 6;
    if (vf >= 2 && vf < 6 && cu >= 2 && cu < 4 && ui > 1 && ui < fc.Lu - 2) { if (vf === 5) { setA(o, mul(wall, 0.85)); return; } glassCell(o, b, vi / 7 | 0, (ui / 6 | 0) + (fc.f === 'L' ? 20 : 0), vf - 2, 3); }
    if (vi === 7) setA(o, mul(wall, 0.92));
  };
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, mat, b));
  sc.add(hipP(hx0 - 1, hy0 - 1, hx1 + 1, hy1 + 1, H, 0.42, undefined, tileMat(), b));
  if (r() < 0.4) { var tx = hx1 - 7, ty = hy0 - 0; sc.add(boxP(tx, ty, 0, hx1, ty + 7, H + 6, mat, b)); sc.add(hipP(tx - 0.5, ty - 0.5, hx1 + 0.5, ty + 7.5, H + 6, 0.75, undefined, tileMat(), b)); }
  if (r() < 0.6) sc.add(boxP(x1 - 1, y0 + 1, 0, x1, y1 - 1, 3, topSide(C('#c4623f'), C('#f1e8da')), b));
  if (r() < 0.45) { var px0 = hx1 + 2, py0 = hy0 + 2, px1 = x1 - 3, py1 = Math.min(hy1 - 2, py0 + 10); if (px1 - px0 > 3) sc.add(boxP(px0, py0, 0, px1, py1, 0.5, poolMat, b)); }
  for (var n = 0; n < 2; n++) addPalm(sc, x1 - 2 - r() * 4, y0 + 3 + r() * (y1 - y0 - 6), 22 + Math.floor(r() * 6), Math.floor(r() * 1000));
  return b;
}
// A mid-century home: a flat roof floating on a thick fascia, a breeze-block screen, an angled carport.
function mimo(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Mid-century house' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 61);
  var wall = b.wall || pick(r, MIMO), acc = pick(r, ACCENT), hx0 = x0 + 3, hy0 = y0 + 4, hx1 = x1 - 9, hy1 = y1 - 4, H = 8;
  sc.fill(x0, y0, x1, y1, 3);
  sc.add(boxP(hx0, hy0, 0, hx1, hy1, H, function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    if (fc.f === 'R' && u > fc.Lu * 0.55 && vi >= 1 && vi < 6) { setA(o, ((ui + vi) & 1) ? mul(wall, 0.82) : acc); return; }
    if (vi >= 2 && vi < 6 && ui % 9 >= 2 && ui % 9 < 7 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, 0, (ui / 9 | 0) + (fc.f === 'L' ? 20 : 0), vi - 2, 4);
  }, b));
  sc.add(boxP(hx0 - 2, hy0 - 2, H, hx1 + 2, hy1 + 2, H + 1.4, topSide(C('#f4f2ee'), acc), b));
  if (r() < 0.6) { sc.add(shedX(hx1, hy1 - 9, hy1 - 1, H, 7, -0.25, 1, topSide(C('#f4f2ee'), acc), b)); sc.add(boxP(hx1 + 6, hy1 - 8.6, 0, hx1 + 6.6, hy1 - 8, H + 1.6, flat(C('#f4f2ee')), b)); sc.fill(hx1, hy1 - 9, x1, hy1, 9); addParked(sc, hx1 + 3.5, hy1 - 5, 'X', 1, pick(r, CARS), { lights: false, b: b }); }
  if (r() < 0.7) addPalm(sc, x0 + 2, y1 - 3, 20 + Math.floor(r() * 6), Math.floor(r() * 1000));
  return b;
}
// A row of townhouses along the lot's longer side, each with its own roof and colour.
function townhouses(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Townhouses' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 67);
  var along = (x1 - x0) >= (y1 - y0), len = along ? x1 - x0 - 4 : y1 - y0 - 4, n = Math.max(2, Math.floor(len / 11)), w = len / n;
  var tones = [pick(r, SOFT), pick(r, SOFT), pick(r, MED)], H = Math.min(14, p.room || 99), white = r() < 0.4;
  sc.fill(x0, y0, x1, y1, 3);
  for (var k = 0; k < n; k++) {
    var wall = tones[k % 3], ux0 = along ? x0 + 2 + k * w : x0 + 3, uy0 = along ? y0 + 3 : y0 + 2 + k * w, ux1 = along ? ux0 + w : x1 - 8, uy1 = along ? y1 - 8 : uy0 + w;
    sc.add(boxP(ux0 + 0.3, uy0 + 0.3, 0, ux1 - 0.3, uy1 - 0.3, H, windowed(b, wall, 7, { cw: 4 }), b));
    sc.add(hipP(ux0, uy0, ux1, uy1, H, 0.5, undefined, white ? tileMat(P.shingle, P.shingle2, mul(P.shingle, 1.04)) : tileMat(), b));
    if (along && r() < 0.5) addParked(sc, ux0 + w / 2, y1 - 4, 'Y', 1, pick(r, CARS), { lights: false, b: b });
  }
  sc.fill(along ? x0 : x1 - 8, along ? y1 - 8 : y0, x1, y1, 9);
  return b;
}
// Garden apartments: two or three floors of walk-ups round a courtyard with a pool and palms.
function gardenApts(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Garden apartments' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 71);
  var F = Math.max(2, Math.min(2 + Math.floor(r() * 2), Math.floor(((p.room || 99) - 2) / 8))), fh = 8, H = F * fh + 2, wall = b.wall || pick(r, r() < 0.5 ? SOFT : MED), rail = C('#f4f1ea');
  var wing = 14, mat = function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, rail); return; }
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    var vf = vi % fh;
    if (vf === 1 && vi > fh) { setA(o, rail); return; }
    if (vf >= 3 && vf < 6) { var cu = ui % 7; if (cu === 2) setA(o, mul(wall, 0.6)); else if (cu >= 4 && cu < 6 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, vi / fh | 0, (ui / 7 | 0) + (fc.f === 'L' ? 40 : 0), vf - 3, 3); }
  };
  sc.fill(x0, y0, x1, y1, 3);
  sc.add(boxP(x0 + 2, y0 + 2, 0, x1 - 2, y0 + 2 + wing, H, mat, b));
  sc.add(boxP(x0 + 2, y0 + 2 + wing, 0, x0 + 2 + wing, y1 - 2, H, mat, b));
  var cx0 = x0 + 6 + wing, cy0 = y0 + 6 + wing;
  if (x1 - cx0 > 12 && y1 - cy0 > 12) {
    if (r() < 0.6) { sc.add(boxP(cx0 + 2, cy0 + 2, 0, Math.min(x1 - 4, cx0 + 16), Math.min(y1 - 4, cy0 + 10), 0.5, poolMat, b)); }
    addPalm(sc, x1 - 4, y1 - 4, 22, Math.floor(r() * 999)); addPalm(sc, cx0, y1 - 4, 20, Math.floor(r() * 999));
  }
  return b;
}
// A trailer park: rows of mobile homes on gravel lanes.
function trailerPark(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Trailer park' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 73);
  sc.fill(x0, y0, x1, y1, 23);
  for (var y = y0 + 3; y + 7 < y1 - 2; y += 11) for (var x = x0 + 3; x + 15 < x1 - 2; x += 19) {
    if (r() < 0.12) { addTree(sc, x + 8, y + 4, 4 + Math.floor(r() * 3), Math.floor(r() * 99)); continue; }
    var c = pick(r, [C('#f4f1ea'), C('#e8e2d2'), C('#dfe8ea'), C('#f0e0c8'), C('#e6ecd8')]), stripe = pick(r, ACCENT);
    sc.add(boxP(x, y, 0.5, x + 15, y + 6, 5, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? mul(c, 0.94) : c); if (fc && fc.f !== 'T' && Math.floor(v) === 2) setA(o, stripe); if (fc && fc.f === 'L' && Math.floor(v) === 3 && Math.floor(u) % 5 === 2) glassCell(o, b, 0, Math.floor(u / 5), 0, 1); }, b));
    if (r() < 0.5) sc.add(shedY(y + 6, x + 2, x + 9, 4.5, 3, 0.2, 0.6, flat(pick(r, ACCENT)), b));
    if (r() < 0.4) addParked(sc, x + 17, y + 3, 'Y', 1, pick(r, CARS), { lights: false, b: b });
  }
  return b;
}
// A beach or bay condo tower: white balconies stacked over blue glass, on a podium with a pool deck.
function condoTower(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Condo tower' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 79);
  var fh = 5, F = Math.max(6, Math.min(p.floors || (12 + Math.floor(r() * 22)), Math.floor(((p.room || 999) - 12) / fh))), podH = 10, H = podH + F * fh;
  var white = C('#f4f2ee'), glass = pick(r, [C('#3d6a8c'), C('#4f7f9a'), C('#365a7a'), C('#5a8aa6')]);
  sc.add(boxP(x0 + 1, y0 + 1, 0, x1 - 1, y1 - 1, podH, windowed(b, C('#e6e1d6'), 5, { cw: 6 }), b));
  var tx0 = x0 + 4, ty0 = y0 + 4, tx1 = x1 - 4, ty1 = y1 - 4;
  if (tx1 - tx0 > ty1 - ty0 + 10) tx1 = tx0 + (ty1 - ty0) + 10; else if (ty1 - ty0 > tx1 - tx0 + 10) ty1 = ty0 + (tx1 - tx0) + 10;
  sc.add(boxP(tx0, ty0, podH, tx1, ty1, H, function (o, fc, u, v) {
    if (!fc) { setA(o, white); return; } var ui = Math.floor(u), vi = Math.floor(v - podH + 0.0001);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, white); return; }
    var vf = ((Math.floor(v) % fh) + fh) % fh;
    if (vf === 0) { setA(o, white); return; }
    if (ui % 8 === 0 || ui < 1 || ui > fc.Lu - 2) { setA(o, mul(white, 0.93)); return; }
    setA(o, glass); o.fl |= GLASS; if (vf >= 2) { var k = hh(b.oid * 7 + (ui >> 3), Math.floor(v / fh), 11); setE(o, 1, k < 0.8 ? P.warm : P.cool, k); }
  }, b));
  sc.add(boxP(tx1 + 1, ty0 + 2, podH, Math.min(x1 - 1, tx1 + 12), Math.min(y1 - 1, ty0 + 10), podH + 0.5, poolMat, b));
  sc.add(boxP(tx0 + 3, ty0 + 3, H, tx0 + 9, ty0 + 9, H + 4, topSide(C('#d8d4ce'), C('#b8b3ac')), b));
  return b;
}

// ---- main-road frontage ----
function gasStation(sc, x0, y0, x1, y1, p) {
  var r = rngf(p.seed || 7), brand = pick(r, [C('#d8392f'), C('#2f6fa8'), C('#2f8f6a'), C('#f2a13a')]), b = sc.bld(Object.assign({ name: 'Gas station' }, p), x0, y0, x1, y1);
  sc.fill(x0, y0, x1, y1, 9);
  havanaShop(sc, x0 + 2, y0 + 2, x0 + 16, y1 - 2, { floors: 1, sign: pick(r, ['MART', 'FOOD', 'SNACK']), wall: C('#efe9dd'), seed: Math.floor(r() * 1e6), setback: 2, skirt: false });
  var cx0 = x0 + 22, cx1 = x1 - 4, cy0 = y0 + 6, cy1 = y1 - 6;
  [[cx0 + 2, cy0 + 2], [cx1 - 3, cy0 + 2], [cx0 + 2, cy1 - 3], [cx1 - 3, cy1 - 3]].forEach(function (q) { sc.add(boxP(q[0], q[1], 0, q[0] + 1, q[1] + 1, 9, flat(C('#e6e1d6')), b)); });
  sc.add(boxP(cx0, cy0, 9, cx1, cy1, 10.6, function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#efece6') : (Math.floor(v) === 0 ? brand : C('#f6f3ec'))); if (fc && fc.f !== 'T') setE(o, 12, C('#fff4dc'), 0); }, b));
  for (var y = cy0 + 4; y < cy1 - 3; y += 7) sc.add(boxP((cx0 + cx1) / 2 - 1, y, 0, (cx0 + cx1) / 2 + 1, y + 2, 3, topSide(C('#d8d4ce'), brand), b));
  sc.shops.push([(cx0 + cx1) / 2, (cy0 + cy1) / 2, 18, 1.4]);
  signBox(sc, b, x1 - 2, y0 + 2, 12, x1 - 1, y0 + 2 + 15, 18, 'GAS', C('#fff6d8'), 'R', brand);
  sc.add(boxP(x1 - 1.8, y0 + 9, 0, x1 - 1.2, y0 + 9.6, 12, flat(C('#4a4652')), b));
  return b;
}
// A fast-food place: a coloured box, its name on the roof, a drive-through lane and a few cars.
function fastFood(sc, x0, y0, x1, y1, p) {
  var r = rngf(p.seed || 11), col = pick(r, [C('#e8574a'), C('#f2c14e'), C('#3f9c7a'), C('#e88ab8'), C('#3a6fb0'), C('#f29a3a')]), name = p.sign || pick(r, FOOD);
  sc.fill(x0, y0, x1, y1, 9);
  var bx0 = x0 + 4, bx1 = Math.min(x1 - 9, x0 + 28), by0 = y0 + 4, by1 = y1 - 9, H = 10, b = sc.bld(Object.assign({ name: 'Fast food' }, p), bx0, by0, bx1, by1);
  sc.add(boxP(bx0, by0, 0, bx1, by1, H, function (o, fc, u, v) { var vi = Math.floor(v), ui = Math.floor(u); setA(o, vi >= H - 3 ? col : C('#f2ece0')); if (!fc || fc.f === 'T') { if (fc) setA(o, C('#d9d3c8')); return; } if (vi >= 2 && vi < 6 && ui % 5 && ui > 1 && ui < fc.Lu - 2) glassCell(o, b, 0, ui / 5 | 0, vi - 2, 4); }, b));
  if (by1 - by0 >= name.length * 4 + 5) roofSign(sc, b, name, pick(r, [P.warm, P.pink, P.cyan, P.mint]));
  sc.fill(bx1, y0, x1, y1, 5); sc.fill(x0, by1, x1, y1, 5);
  for (var x = bx1 + 2; x < x1 - 2; x += 7) if (r() < 0.5) addParked(sc, x + 3, y0 + 5, 'Y', 1, pick(r, CARS), { lights: false, b: b });
  return b;
}
// A motel: two floors of doors along open walkways round a pool, and a sign on a pole.
function motel(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Motel' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 83), wall = pick(r, MIMO), acc = pick(r, ACCENT), fh = 8, H = 17;
  var mat = function (o, fc, u, v) {
    setA(o, wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, acc); return; }
    if (vi < 1) { setA(o, mul(wall, 0.8)); return; }
    var vf = vi % fh; if (vf === 0 && vi > 0) { setA(o, acc); return; }
    var cu = ui % 6; if (vf >= 1 && vf < 6) { if (cu === 1) setA(o, pick(r, [acc, mul(acc, 0.8)])); else if (cu >= 3 && cu < 5 && vf >= 2 && vf < 5) glassCell(o, b, vi / fh | 0, (ui / 6 | 0) + (fc.f === 'L' ? 40 : 0), vf - 2, 3); }
  };
  sc.fill(x0, y0, x1, y1, 9);
  sc.add(boxP(x0 + 2, y0 + 2, 0, x1 - 2, y0 + 14, H, mat, b));
  sc.add(boxP(x0 + 2, y0 + 14, 0, x0 + 14, y1 - 2, H, mat, b));
  if (x1 - x0 > 34 && y1 - y0 > 34) { sc.fill(x0 + 16, y0 + 16, x1 - 4, y1 - 4, 12); sc.add(boxP(x0 + 19, y0 + 19, 0, Math.min(x1 - 6, x0 + 33), Math.min(y1 - 6, y0 + 27), 0.5, poolMat, b)); }
  signBox(sc, b, x1 - 2, y1 - 24, 16, x1 - 1, y1 - 2, 22, 'MOTEL', P.pink, 'R', C('#2a2534'));
  sc.add(boxP(x1 - 1.8, y1 - 13, 0, x1 - 1.2, y1 - 12.4, 16, flat(C('#4a4652')), b));
  return b;
}
// A big-box store: a long low hall at the back of a car park, its name across the front.
function bigBox(sc, x0, y0, x1, y1, p) {
  var r = rngf(p.seed || 13), name = p.sign || pick(r, BIG), wall = pick(r, [C('#d9d3c8'), C('#c9cfd6'), C('#e6dccb'), C('#cfc6b8')]), acc = pick(r, ACCENT);
  var deep = Math.round((x1 - x0) * 0.5), bx0 = x0 + 2, bx1 = x0 + deep, b = sc.bld(Object.assign({ name: 'Store' }, p), bx0, y0 + 2, bx1, y1 - 2), H = 14;
  sc.fill(x0, y0, x1, y1, 9);
  sc.add(boxP(bx0, y0 + 2, 0, bx1, y1 - 2, H, function (o, fc, u, v) {
    var ui = Math.floor(u), vi = Math.floor(v); setA(o, wall); if (!fc) return;
    if (fc.f === 'T') { setA(o, (ui % 10 === 0 || Math.floor(v) % 10 === 0) ? C('#c9c3b8') : C('#dcd6cc')); return; }
    if (vi >= H - 3) { setA(o, acc); return; }
    if (fc.f === 'R' && vi < 6 && Math.abs(u - fc.Lu / 2) < 6) { setA(o, P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); }
  }, b));
  if (y1 - y0 - 4 >= name.length * 4 + 5) roofSign(sc, b, name, P.warm);
  for (var y = y0 + 4; y < y1 - 4; y += 13) for (var x = bx1 + 5; x < x1 - 4; x += 7) { sc.fill(x, y, x + 1, y + 6, 10); if (r() < 0.42) addParked(sc, x + 3.5, y + 3, 'Y', r() < 0.5 ? 1 : -1, pick(r, CARS), { lights: false }); }
  addLamp(sc, bx1 + 3, y0 + 3); addLamp(sc, x1 - 3, y1 - 3);
  return b;
}
// A garage: three repair bays, stacked tyres, a sign.
function autoShop(sc, x0, y0, x1, y1, p) {
  var r = rngf(p.seed || 17), b = sc.bld(Object.assign({ name: 'Garage' }, p), x0, y0, x1, y1), wall = pick(r, [C('#d9d4c8'), C('#c9a27a'), C('#e6e1d6'), C('#b8c2c8')]), H = 10;
  sc.fill(x0, y0, x1, y1, 9);
  sc.add(boxP(x0 + 2, y0 + 2, 0, x1 - 10, y1 - 2, H, function (o, fc, u, v) { var ui = Math.floor(u), vi = Math.floor(v); setA(o, wall); if (!fc || fc.f === 'T') { if (fc) setA(o, C('#bdb6aa')); return; } if (fc.f === 'R' && vi < 7 && ui % 9 >= 2 && ui % 9 < 8) setA(o, vi % 2 ? C('#3a3640') : C('#2e2a34')); }, b));
  if (y1 - y0 >= 30) roofSign(sc, b, pick(r, ['AUTO', 'TIRES', 'LUBE', 'BODY', 'GLASS']), P.warm);
  for (var k = 0; k < 3; k++) sc.add(boxP(x1 - 8 + k * 2, y0 + 3, 0, x1 - 6.5 + k * 2, y0 + 4.5, 2 + k, flat(C('#26232e')), b));
  if (r() < 0.7) addParked(sc, x1 - 5, y1 - 6, 'Y', 1, pick(r, CARS), { lights: false, b: b });
  return b;
}

// ---- big lots ----
function church(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Church' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 89);
  var wall = pick(r, [C('#f4f1ea'), C('#f2e6cf'), C('#e9dcc6'), C('#f0e4e4')]), H = 13, nx0 = x0 + 4, nx1 = x1 - 14, ny0 = y0 + Math.round((y1 - y0) / 2) - 9, ny1 = ny0 + 18;
  var glassC = [C('#c24b6e'), C('#3f6fb8'), C('#e0b03a'), C('#4f9c6a')];
  sc.fill(x0, y0, x1, y1, 3);
  sc.add(boxP(nx0, ny0, 0, nx1, ny1, H, function (o, fc, u, v) { var ui = Math.floor(u), vi = Math.floor(v); setA(o, wall); if (!fc) return; if (vi < 1) { setA(o, mul(wall, 0.8)); return; } if (fc.f === 'L' && vi >= 3 && vi < 10 && ui % 6 >= 2 && ui % 6 < 4 && ui > 1 && ui < fc.Lu - 2) { setA(o, glassC[(ui / 6 | 0) % 4]); o.fl |= GLASS; setE(o, 7, glassC[(ui / 6 | 0) % 4], 0.3); } }, b));
  sc.add(gableP(nx0 - 0.5, ny0 - 1, nx1 + 0.5, ny1 + 1, H, 0.8, r() < 0.5 ? tileMat() : metalMat(C('#8f949a')), b));
  var tx0 = nx1, tx1 = nx1 + 9, ty0 = (ny0 + ny1) / 2 - 4.5, ty1 = ty0 + 9, TH = 30 + Math.floor(r() * 8);
  sc.add(boxP(tx0, ty0, 0, tx1, ty1, TH, function (o, fc, u, v) { var vi = Math.floor(v); setA(o, wall); if (fc && fc.f !== 'T' && vi > TH - 9 && vi < TH - 3 && Math.abs(u - fc.Lu / 2) < 1.5) setA(o, C('#3a3640')); }, b));
  sc.add(hipP(tx0 - 0.5, ty0 - 0.5, tx1 + 0.5, ty1 + 0.5, TH, 1.4, undefined, r() < 0.5 ? tileMat() : flat(C('#8f949a')), b));
  var cx = (tx0 + tx1) / 2, cy = (ty0 + ty1) / 2, top = TH + 4.5 * 1.4;
  sc.add(boxP(cx - 0.4, cy - 0.4, top, cx + 0.4, cy + 0.4, top + 6, flat(C('#e9dcc6')), b)); sc.add(boxP(cx - 0.4, cy - 2, top + 3.6, cx + 0.4, cy + 2, top + 4.4, flat(C('#e9dcc6')), b));
  if (x1 - x0 > 50) { sc.fill(x1 - 4, y0, x1, y1, 9); }
  addTree(sc, x0 + 3, y0 + 3, 6, 41); addTree(sc, x0 + 3, y1 - 3, 6, 42);
  return b;
}
// A school: a two-storey building round a yard, and in front its field: a track round the turf,
// or a ball diamond.
function school(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'School' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 97);
  var wall = pick(r, [C('#e6dcc8'), C('#dfe3d6'), C('#e9d2be'), C('#d6dde6')]), band = pick(r, [C('#2f8f9a'), C('#3a6fb0'), C('#b8423c'), C('#2f8f6a')]), H = 15;
  sc.fill(x0, y0, x1, y1, 3);
  var bx1 = x0 + Math.round((x1 - x0) * 0.42), mat = windowed(b, wall, 7, { band: band, cw: 5 });
  sc.add(boxP(x0 + 2, y0 + 2, 0, bx1, y0 + 16, H, mat, b));
  sc.add(boxP(x0 + 2, y0 + 16, 0, x0 + 16, y1 - 2, H, mat, b));
  sc.add(boxP(x0 + 16, y1 - 16, 0, bx1, y1 - 2, H, mat, b));
  if (r() < 0.6) for (var k = 0; k < 3; k++) sc.add(boxP(x0 + 20 + k * 9, y0 + 22, 0, x0 + 27 + k * 9, y0 + 30, 6, windowed(b, C('#f4f1ea'), 6, { cw: 3 }), b));
  var fx0 = bx1 + 4, fy0 = y0 + 4, fx1 = x1 - 4, fy1 = y1 - 4, cx = (fx0 + fx1) / 2, cy = (fy0 + fy1) / 2, rx = (fx1 - fx0) / 2, ry = (fy1 - fy0) / 2;
  if (rx > 18 && ry > 14 && r() < 0.6) {
    // a running track round the turf
    for (var y = Math.floor(fy0); y < fy1; y++) for (var x = Math.floor(fx0); x < fx1; x++) {
      var dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry, d = dx * dx + dy * dy;
      if (d < 1 && d > 0.62) sc.g[y * sc.W + x] = 29; else if (d <= 0.62) sc.g[y * sc.W + x] = 28;
    }
  } else {
    // a ball field: turf, a dirt infield and its diamond
    sc.fill(fx0, fy0, fx1, fy1, 28);
    var hx = fx0 + 4, hy = fy1 - 4, s = Math.min(fx1 - fx0, fy1 - fy0) * 0.5;
    for (var y2 = Math.floor(hy - s); y2 < hy; y2++) for (var x2 = Math.floor(hx); x2 < hx + s; x2++) { var u = (x2 - hx) / s, w = (hy - y2) / s; if (u + w < 1.05 && (u + w > 0.75 || (u < 0.12 || w < 0.12))) sc.g[y2 * sc.W + x2] = 30; }
  }
  for (var bl = 0; bl < 2; bl++) sc.add(boxP(fx0 - 3 + bl * 0, fy0 + 6 + bl * 14, 0, fx0 - 0.5, fy0 + 16 + bl * 14, 2.5, topSide(C('#b9bcc0'), C('#8f949a')), b));
  addTree(sc, x0 + 20, y0 + 40, 6, 51); addTree(sc, x0 + 30, y1 - 22, 5, 52);
  return b;
}
function parkingGarage(sc, x0, y0, x1, y1, p) {
  var b = sc.bld(Object.assign({ name: 'Parking garage' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 101), fh = 5;
  var F = Math.max(2, Math.min(4 + Math.floor(r() * 5), Math.floor(((p.room || 999) - 2) / fh))), H = F * fh + 1, conc = pick(r, [C('#cfc8bc'), C('#d9d3c8'), C('#c4c9cf')]), cars = CARS;
  sc.add(boxP(x0 + 2, y0 + 2, 0, x1 - 2, y1 - 2, H, function (o, fc, u, v) {
    setA(o, conc); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
    if (fc.f === 'T') { setA(o, (ui % 6 === 0) ? C('#f2efe8') : C('#8a8690')); if (ui % 6 >= 2 && ui % 6 < 5 && hh(ui / 6 | 0, vi >> 2, b.oid) < 0.35 && vi % 4 < 3) setA(o, cars[(hh(ui, vi >> 2, 3) * cars.length) | 0]); return; }
    var vf = vi % fh; if (vf >= 1 && vf < fh - 1 && ui % 12 !== 0) { setA(o, C('#2a2730')); if (vf === 2 && hh(ui >> 2, vi / fh | 0, b.oid) < 0.3) setA(o, cars[(hh(ui >> 2, vi, 5) * cars.length) | 0]); }
  }, b));
  return b;
}
function billboard(sc, X, Y, along, r) {
  var text = pick(r, BOARDS), w = text.length * 4 + 7, col = pick(r, [C('#e8574a'), C('#3a6fb0'), C('#2f8f6a'), C('#f2a13a'), C('#2a2534')]);
  var b = sc.bld({ name: 'Billboard' }, X - 2, Y - w / 2, X + 2, Y + w / 2);
  sc.add(boxP(X, Y - 1, 0, X + 0.8, Y - 0.2, 14, flat(C('#5a5560')), b));
  if (along === 'R') signBox(sc, b, X - 0.5, Y - w / 2, 14, X + 0.5, Y + w / 2, 22, text, C('#fff6d8'), 'R', col);
  else signBox(sc, b, X - w / 2, Y - 0.5, 14, X + w / 2, Y + 0.5, 22, text, C('#fff6d8'), 'L', col);
  return b;
}
function waterTower(sc, X, Y, name) {
  var b = sc.bld({ name: 'Water tower' }, X - 6, Y - 6, X + 6, Y + 6);
  [[-5, -5], [4, -5], [-5, 4], [4, 4]].forEach(function (q) { sc.add(boxP(X + q[0], Y + q[1], 0, X + q[0] + 1, Y + q[1] + 1, 28, flat(C('#c9ccd1')), b)); });
  var tank = function (o, fc, u, v) { setA(o, fc && fc.f === 'T' ? C('#e6ecef') : C('#dfe6ea')); if (fc && fc.f === 'R' && name) { var tw = name.length * 4 - 1, tx = Math.floor(u) - Math.floor((fc.Lu - tw) / 2), ty = Math.floor(fc.Lv) - 1 - Math.floor(v) - 2; if (textPix(name, tx, ty)) setA(o, C('#2f6fa8')); } };
  sc.add(boxP(X - 6, Y - (name ? name.length * 2 + 1 : 6), 28, X + 6, Y + (name ? name.length * 2 + 1 : 6), 37, tank, b));
  sc.add(hipP(X - 6.5, Y - (name ? name.length * 2 + 1.5 : 6.5), X + 6.5, Y + (name ? name.length * 2 + 1.5 : 6.5), 37, 0.5, undefined, flat(C('#c9d2d6')), b));
  return b;
}

// ---- what each neighbourhood builds ----
// Homes on the side streets, by district: [kind, weight, palette]. Districts not listed keep their
// style's own buildings (city.js dress()).
var HOMES = {
  little_haiti: [['bungalow', 6, CARIB], ['havanaHouse', 2], ['townhouses', 1]],
  little_havana: [['bungalow', 4, CARIB], ['havanaHouse', 4], ['gardenApts', 2], ['townhouses', 1]],
  allapattah: [['bungalow', 4, SOFT], ['havanaHouse', 3], ['workshop', 2], ['gardenApts', 1]],
  hialeah: [['bungalow', 3, SOFT], ['gardenApts', 3], ['townhouses', 2], ['havanaHouse', 2], ['mimo', 1]],
  westchester: [['ranch', 4], ['havanaHouse', 2], ['mimo', 2], ['townhouses', 1], ['gardenApts', 1]],
  homestead: [['bungalow', 4, SOFT], ['ranch', 3], ['havanaHouse', 2], ['trailers', 1]],
  upper_east_side: [['mimo', 4], ['medHouse', 3], ['villa', 2], ['bungalow', 1, SOFT]],
  coral_gables: [['medHouse', 7], ['villa', 2], ['mimo', 1]],
  coconut_grove: [['villa', 3], ['bungalow', 3, SOFT], ['medHouse', 2], ['mimo', 2]],
  key_biscayne: [['mimo', 3], ['villa', 3], ['medHouse', 2], ['condo', 1]],
  north_miami: [['ranch', 3], ['mimo', 3], ['bungalow', 2, SOFT], ['townhouses', 2], ['gardenApts', 1]],
  overtown: [['apartment', 4], ['gardenApts', 3], ['bungalow', 2, CARIB]],
  north_bay_village: [['condo', 3], ['apartment', 2], ['mimo', 1]],
  edgewater: [['condo', 5], ['glass', 2], ['midTower', 1]],
  aventura: [['condo', 6], ['glass', 2], ['midTower', 1]],
  sunny_isles: [['condo', 8], ['glass', 1]],
  bal_harbour: [['condo', 5], ['midTower', 2], ['deco', 1]],
  mid_beach: [['condo', 3], ['midTower', 2], ['deco', 2]],
  brickell: [['glass', 5], ['condo', 3], ['garage', 1]],
  downtown: [['glass', 6], ['garage', 1], ['condo', 1]],
  north_beach: [['deco', 4], ['mimoApts', 2], ['condo', 1]],
  star_island: [['villa', 4], ['medHouse', 3], ['mimo', 2]],
  palm_hibiscus: [['villa', 4], ['medHouse', 3], ['mimo', 2]],
  venetian_islands: [['villa', 3], ['medHouse', 2], ['mimo', 3]],
  sunset_islands: [['villa', 3], ['medHouse', 3], ['mimo', 2]],
  fisher_island: [['medHouse', 4], ['condo', 2], ['villa', 2]],
  south_beach: [['deco', 6], ['mimoApts', 1]]
};
// Main-street frontage, by the kind of street the district has.
var SHOPS = {
  city: [['shop', 7], ['gas', 1], ['food', 2], ['auto', 1]],
  boulevard: [['shop', 4], ['motel', 2], ['gas', 1], ['food', 2], ['auto', 1]],
  suburb: [['shop', 3], ['gas', 2], ['food', 3], ['bigbox', 1], ['auto', 1]],
  industry: [['auto', 3], ['gas', 1], ['food', 1], ['workshop', 2]]
};
var FRONT_OF = { upper_east_side: 'boulevard', little_haiti: 'boulevard', homestead: 'boulevard', north_miami: 'suburb', westchester: 'suburb',
  hialeah: 'suburb', doral: 'industry', medley: 'industry', allapattah: 'city', little_havana: 'city', overtown: 'city', coral_gables: 'city',
  coconut_grove: 'city', wynwood: 'city', design_district: 'city' };
var CIVIC = [['school', 4], ['church', 3], ['gardenApts', 2], ['garage', 1]];
var SHOP_SIGNS = {
  little_haiti: ['BOUTIK', 'MACHE', 'LAJAN', 'BARBER', 'PHONES', 'MUSIC', 'TAILOR', 'MARKET'],
  little_havana: ['FARMACIA', 'BODEGA', 'MERCADO', 'TABACOS', 'JOYERIA', 'CAFE', 'BARBER', 'ZAPATOS', 'FLORES'],
  hialeah: ['FARMACIA', 'BODEGA', 'PHONES', 'NAILS', 'TRAVEL', 'MUEBLES', 'LAUNDRY'],
  coral_gables: ['BOOKS', 'GALLERY', 'TAILOR', 'FLOWERS', 'BRIDAL', 'OPTICS', 'TRAVEL'],
  coconut_grove: ['BOOKS', 'SURF', 'GALLERY', 'CAFE', 'YOGA', 'RECORDS'],
  _: ['NAILS', 'PHONES', 'LAUNDRY', 'BARBER', 'MARKET', 'DENTAL', 'TRAVEL', 'SHOES', 'PAWN', 'TAXES', 'CELL', 'VET']
};

function weighted(r, list) {
  var tot = 0; for (var i = 0; i < list.length; i++) tot += list[i][1];
  var t = r() * tot; for (var j = 0; j < list.length; j++) { t -= list[j][1]; if (t < 0) return list[j]; }
  return list[list.length - 1];
}
// Builds a lot from the neighbourhood's catalogue, or returns undefined to leave it to the style.
function catalogue(sc, st, lot, r, did, room, front, big, seed) {
  var x0 = lot[0], y0 = lot[1], x1 = lot[2], y1 = lot[3], w = x1 - x0, d = y1 - y0, choice = null;
  if (big) choice = weighted(r, front ? CIVIC.concat([['bigbox', 3]]) : CIVIC);
  else if (front && FRONT_OF[did]) choice = weighted(r, SHOPS[FRONT_OF[did]]);
  else if (HOMES[did]) choice = weighted(r, HOMES[did]);
  if (!choice) return undefined;
  return buildKind(choice[0], sc, x0, y0, x1, y1, seed, room, did, r, choice[2], st);
}
function shopFront(sc, x0, y0, x1, y1, seed, did, r) {
  var fits = (SHOP_SIGNS[did] || SHOP_SIGNS._).filter(function (t) { return t.length * 4 + 4 <= y1 - y0 - 4; });
  return havanaShop(sc, x0, y0, x1, y1, { floors: 1 + (r() < 0.3 ? 1 : 0), sign: fits.length && r() < 0.8 ? pick(r, fits) : null, seed: seed, setback: 3,
    awning: r() < 0.65 ? [pick(r, [C('#2f8f6a'), C('#d8392f'), C('#3a6fb0'), C('#f2a13a'), C('#8a4fb0')]), C('#f6efe2')] : null });
}
function buildKind(kind, sc, x0, y0, x1, y1, seed, room, did, r, palette, st) {
  var w = x1 - x0, d = y1 - y0;
  switch (kind) {
    case 'bungalow': return bungalow(sc, x0, y0, x1, y1, { seed: seed, palette: palette });
    case 'havanaHouse': return havanaHouse(sc, x0, y0, x1, y1, { seed: seed });
    case 'ranch': return ranchHouse(sc, x0, y0, x1, y1, { seed: seed, pool: r() < 0.3 });
    case 'mimo': return mimo(sc, x0, y0, x1, y1, { seed: seed });
    case 'medHouse': return medHouse(sc, x0, y0, x1, y1, { seed: seed, room: room });
    case 'villa': return villa(sc, x0, y0, x1, y1, { seed: seed, big: r() < 0.4 });
    case 'townhouses': return w >= 28 || d >= 28 ? townhouses(sc, x0, y0, x1, y1, { seed: seed, room: room }) : bungalow(sc, x0, y0, x1, y1, { seed: seed, palette: SOFT });
    case 'gardenApts': case 'mimoApts':
      if (w >= 40 && d >= 40) return gardenApts(sc, x0, y0, x1, y1, { seed: seed, room: room, wall: kind === 'mimoApts' ? pick(r, MIMO) : undefined });
      return apartment(sc, x0, y0, x1, y1, { seed: seed, floors: fewer(2 + Math.floor(r() * 2), function (F) { return F * 8 + 9; }, room), wall: kind === 'mimoApts' ? pick(r, MIMO) : undefined });
    case 'apartment': return apartment(sc, x0, y0, x1, y1, { seed: seed, floors: fewer(3 + Math.floor(r() * 4), function (F) { return F * 8 + 9; }, room) });
    case 'trailers': return w >= 40 && d >= 30 ? trailerPark(sc, x0, y0, x1, y1, { seed: seed }) : bungalow(sc, x0, y0, x1, y1, { seed: seed, palette: SOFT });
    case 'condo': var sk = SKYLINE[did] || [12, 34]; return condoTower(sc, x0, y0, x1, y1, { seed: seed, room: room, floors: sk[0] + Math.floor(r() * (sk[1] - sk[0])) });
    case 'glass': var gk = SKYLINE[did] || [10, 26]; return glassTower(sc, x0, y0, x1, y1, { floors: fewer(gk[0] + Math.floor(r() * (gk[1] - gk[0])), function (F) { return 18 + F * 6; }, room), seed: seed, crownNeon: r() < 0.3 ? pick(r, CROWNS) : undefined });
    case 'midTower': return midTower(sc, x0, y0, x1, y1, { floors: fewer(7 + Math.floor(r() * 6), function (F) { return 8 + F * 7; }, room), seed: seed });
    case 'garage': return parkingGarage(sc, x0, y0, x1, y1, { seed: seed, room: room });
    case 'workshop': return warehouse(sc, x0, y0, x1, y1, { seed: seed, mural: r() < 0.35, height: 10 + Math.floor(r() * 5) });
    case 'shop': return shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'gas': return w >= 40 && d >= 30 ? gasStation(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'food': return w >= 36 && d >= 26 ? fastFood(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'motel': return w >= 36 && d >= 36 ? motel(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'bigbox': return w >= 56 && d >= 40 ? bigBox(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'auto': return w >= 26 && d >= 22 ? autoShop(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'school': return w >= 70 && d >= 50 ? school(sc, x0, y0, x1, y1, { seed: seed }) : church(sc, x0, y0, x1, y1, { seed: seed });
    case 'church': return w >= 40 && d >= 30 ? church(sc, x0, y0, x1, y1, { seed: seed }) : shopFront(sc, x0, y0, x1, y1, seed, did, r);
    case 'deco': return undefined;
  }
  return undefined;
}
