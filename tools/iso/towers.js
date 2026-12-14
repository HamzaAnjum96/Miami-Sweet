// Miami Sweet: the skyline. Every tower in Brickell, Downtown and along the beach condo strips is
// put together from parts chosen for it: a podium, a shaft with its own outline and skin, and a
// crown. Offices and condos choose from different parts, so the two read apart across the bay.

var GLASS_SETS = {
  blue: [C('#3d6e9a'), C('#2f5e86'), C('#4a7fa6')], sky: [C('#6d9ec4'), C('#5f8fb8'), C('#80acce')],
  teal: [C('#2f7c86'), C('#3a8a8f'), C('#286b73')], green: [C('#3f7a6a'), C('#4b8a74'), C('#386c60')],
  bronze: [C('#6a5644'), C('#7c6650'), C('#5e4c3e')], smoke: [C('#2c3442'), C('#363e4e'), C('#272d38')],
  silver: [C('#8b9cad'), C('#9aaaba'), C('#7e90a2')]
};
// Light trims for light glass; dark or champagne trims for bronze and smoke.
var TRIMS = [C('#eef0f2'), C('#d8dde3'), C('#e8e4dc'), C('#c9ced4')], DARK_TRIMS = [C('#3a3d44'), C('#4a4440'), C('#cdbd9c'), C('#2f343c')];
var TOWER_WALLS = [C('#f3f1ec'), C('#ede3cf'), C('#dccbb0'), C('#ecc9bf'), C('#c9c5bd'), C('#d3e6dc'), C('#e6e9ee')];
var TOWER_PARTS = {
  office: {
    skin: [['curtain', 4], ['ribbon', 3], ['grid', 2], ['fins', 2], ['mosaic', 2], ['punched', 1]],
    glass: [['blue', 4], ['smoke', 3], ['silver', 2], ['teal', 2], ['green', 1], ['bronze', 2], ['sky', 1]],
    mass: [['box', 3], ['chamfer', 2], ['octagon', 1], ['setback', 3], ['twin', 1], ['cross', 1], ['offset', 1]],
    crown: [['mech', 2], ['neon', 2], ['stepped', 2], ['spire', 2], ['pyramid', 1], ['frame', 1], ['helipad', 2], ['slant', 1]],
    podium: [['lobby', 5], ['retail', 2], ['garage', 1]]
  },
  condo: {
    skin: [['balcony', 6], ['ribbon', 2], ['fins', 2], ['mosaic', 1], ['curtain', 1], ['punched', 1]],
    glass: [['sky', 3], ['blue', 3], ['teal', 3], ['green', 2], ['smoke', 1], ['silver', 1]],
    mass: [['box', 2], ['chamfer', 2], ['octagon', 1], ['terrace', 3], ['twin', 1], ['offset', 1], ['setback', 1]],
    crown: [['pool', 3], ['frame', 2], ['stepped', 2], ['mech', 1], ['neon', 2], ['slant', 1], ['helipad', 1]],
    podium: [['garage', 4], ['lobby', 2], ['retail', 1]]
  }
};
// Downtown's older offices run to stone and punched windows, and its crowns to steps and spires.
var TOWER_BIAS = { downtown: { punched: 3, grid: 2, stepped: 2, spire: 1.5 }, sunny_isles: { frame: 2, pool: 1.5, terrace: 1.5 }, aventura: { terrace: 1.5 } };
function towerPick(r, kind, part, did) {
  var bias = TOWER_BIAS[did] || {};
  return weighted(r, TOWER_PARTS[kind][part].map(function (e) { return [e[0], e[1] * (bias[e[0]] || 1)]; }))[0];
}
// How far a crown rises above the roof it stands on.
function crownRise(kind, w, d) {
  var m = Math.min(w, d);
  return { mech: 13, neon: 14, stepped: 21, spire: 33, pyramid: Math.round(m * 0.5) + 4, frame: 12, helipad: 8, pool: 9, slant: Math.round(m * 0.5) }[kind] || 13;
}
// A box with all four upright corners cut at 45 degrees. Only the near cut faces the camera.
function octP(x0, y0, z0, x1, y1, z1, c, mat, b) {
  var p = bodyP(x0, y0, z0, x1, y1, z1, c, mat, b), s = Math.SQRT1_2;
  p.planes.push([-s, s, 0, (-x0 + y1 - c) * s, null], [s, -s, 0, (x1 - y0 - c) * s, null], [-s, -s, 0, (-x0 - y0 - c) * s, null]);
  return p;
}

// ---- skins: what the shaft's walls are made of, floor by floor from the podium up ----
function towerSkin(b, cut) {
  var fh = b.fh, g0 = b.gl[0], g1 = b.gl[1], g2 = b.gl[2], fr = b.frame, wall = b.wall, pitch = b.pitch;
  var hiG = mix(g0, P.glassHi, 0.55), topG = mix(g0, P.glassHi, 0.22), deep = mul(g0, 0.8), shade = mul(g0, 0.62), rail = mix(g2, P.glassHi, 0.45), line = mul(fr, 0.82), pier = mul(wall, 0.94);
  var solid = b.skin === 'balcony' || b.skin === 'punched' ? wall : fr, office = b.kind === 'office';
  return function (o, fc, u, v, X, Y, Z) {
    if (!fc) { setA(o, wall); return; }
    if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.frame); return; }
    var ui = Math.floor(u), Lu = fc.Lu, vi = Math.floor(Z - b.zb + 0.001), f = Math.floor(vi / fh), vf = vi - f * fh;
    var face = fc.f === 'L' ? 300 : fc.f === 'C' ? 600 : 0, cell = 0;
    if (!cut && (u < 1 || u > Lu - 1)) { setA(o, solid); if (b.edgeGlow) setE(o, 12, b.neon, 0); return; }
    switch (b.skin) {
      case 'curtain':
        if (vf === 0) { setA(o, line); return; }
        if (ui % pitch === 0) { setA(o, fr); return; }
        setA(o, ((ui + vi * 0.5 + b.oid * 7) % 46) < 5 ? hiG : (vf === fh - 1 ? topG : g0)); cell = Math.floor(ui / pitch); break;
      case 'ribbon':
        if (vf < 2) { setA(o, vf === 0 ? mul(wall, 0.88) : wall); return; }
        if (ui % 6 === 0) { setA(o, deep); return; }
        setA(o, vf === fh - 1 ? topG : g0); cell = Math.floor(ui / 6); break;
      case 'grid':
        if (vf === 0 || ui % pitch === 0) { setA(o, wall); return; }
        setA(o, vf === 1 ? shade : g1); cell = Math.floor(ui / pitch); break;
      case 'fins':
        if (ui % 3 === 0) { setA(o, wall); return; }
        setA(o, vf === 0 ? deep : (ui % 3 === 1 ? topG : g0)); cell = Math.floor(ui / 6); break;
      case 'mosaic':
        if (ui % pitch === 0 || vf === 0) { setA(o, line); return; }
        var m = hh(Math.floor(ui / pitch) + face, f, b.oid); setA(o, m < 0.45 ? g0 : m < 0.8 ? g1 : g2); cell = Math.floor(ui / pitch); break;
      case 'balcony':
        if (vf === 0) { setA(o, wall); return; }
        if (ui % b.bay === 0 || u < 3 || u > Lu - 3) { setA(o, pier); return; }
        if (vf === 1) { setA(o, (ui & 1) ? rail : mul(rail, 0.9)); o.fl |= GLASS; return; }
        setA(o, vf === fh - 1 ? shade : deep); cell = Math.floor(ui / 4); break;
      case 'punched':
        // stone with punched windows, sometimes split by a glass spine up the middle of each face
        var spine = b.spine && fc.f !== 'C' && Math.abs(u - Lu / 2) < 3, cu = ui % 5;
        if (spine) { if (vf === 0) { setA(o, line); return; } setA(o, vf === fh - 1 ? topG : g1); cell = 77; break; }
        if (vf < 2 || vf >= fh - 1 || cu < 1 || cu > 3) { setA(o, wall); return; }
        setA(o, vf === fh - 2 ? topG : g0); cell = Math.floor(ui / 5); break;
    }
    o.fl |= GLASS;
    var k = hh(b.oid * 11 + cell + face, f, 21);
    // about a third of a condo's windows are lit at half past nine, a quarter of an office's
    setE(o, 1, hh(b.oid * 11 + cell + face, f, 22) < (office ? 0.5 : 0.8) ? P.warm : P.cool, office ? 0.3 + k * 0.7 : 0.2 + k * 0.8);
  };
}

// ---- the shaft's outline. Returns the roofs crowns stand on, tallest first: [x0, y0, x1, y1, z, cut] ----
function towerShaft(sc, b, x0, y0, x1, y1, zb, H, mass, r, ledges) {
  var w = x1 - x0, d = y1 - y0, fh = b.fh, tops = [], plain = towerSkin(b, false), cutSkin = towerSkin(b, true), long = w > d + 4 || (w > d - 4 && r() < 0.5), gap = 5;
  function at(t) { return zb + Math.max(2, Math.round((H - zb) * t / fh)) * fh; }
  function add(ax0, ay0, az0, ax1, ay1, az1, cut, all, list) {
    if (ax1 - ax0 < 8 || ay1 - ay0 < 8) return;
    sc.add(!cut ? boxP(ax0, ay0, az0, ax1, ay1, az1, plain, b) : all ? octP(ax0, ay0, az0, ax1, ay1, az1, cut, cutSkin, b) : bodyP(ax0, ay0, az0, ax1, ay1, az1, cut, cutSkin, b));
    (list || tops).push([ax0, ay0, ax1, ay1, az1, cut || 0]);
  }
  switch (mass) {
    case 'chamfer': add(x0, y0, zb, x1, y1, H, Math.round(Math.min(w, d) * 0.3)); break;
    case 'octagon': add(x0, y0, zb, x1, y1, H, Math.round(Math.min(w, d) * 0.27), true); break;
    case 'setback':
      var s = 4 + Math.floor(r() * 3), Hm = at(0.55 + r() * 0.15), near = r() < 0.55;
      add(x0, y0, zb, x1, y1, Hm, 0, false, ledges);
      if (H - zb > 140 && r() < 0.5) {
        var Hn = at(0.82), s2 = s * 2;
        add(near ? x0 : x0 + s, near ? y0 : y0 + s, Hm, x1 - s, y1 - s, Hn, 0, false, ledges);
        add(near ? x0 : x0 + s2, near ? y0 : y0 + s2, Hn, x1 - s2, y1 - s2, H, 0);
      } else add(near ? x0 : x0 + s, near ? y0 : y0 + s, Hm, x1 - s, y1 - s, H, 0);
      break;
    case 'twin':
      if ((long ? w : d) < 2 * 16 + gap) { add(x0, y0, zb, x1, y1, H); break; }
      var H2 = at(0.72 + r() * 0.16), first = r() < 0.5;
      if (long) { var xm = (x0 + x1) / 2; add(x0, y0, zb, xm - gap / 2, y1, first ? H : H2); add(xm + gap / 2, y0, zb, x1, y1, first ? H2 : H); }
      else { var ym = (y0 + y1) / 2; add(x0, y0, zb, x1, ym - gap / 2, first ? H : H2); add(x0, ym + gap / 2, zb, x1, y1, first ? H2 : H); }
      break;
    case 'terrace':
      // steps down towards the street on the near side, a terrace on every step
      var n = 3, step = Math.max(fh * 2, Math.round((H - zb) * 0.14 / fh) * fh), down = r() < 0.75;
      for (var k = 0; k < n; k++) {
        var zk = H - (down ? k : n - 1 - k) * step, list = zk === H ? tops : ledges;
        if (long) add(x0 + w * k / n, y0, zb, x0 + w * (k + 1) / n, y1, zk, 0, false, list); else add(x0, y0 + d * k / n, zb, x1, y0 + d * (k + 1) / n, zk, 0, false, list);
      }
      break;
    case 'cross':
      var c = Math.round(Math.min(w, d) * 0.22);
      sc.add(boxP(x0 + c, y0, zb, x1 - c, y1, H, plain, b)); sc.add(boxP(x0, y0 + c, zb, x1, y1 - c, H, plain, b));
      tops.push([x0 + c, y0 + c, x1 - c, y1 - c, H, 0]); break;
    case 'offset':
      var fx = 0.62, H3 = at(0.68 + r() * 0.12);
      add(x0, y0, zb, x0 + w * fx, y0 + d * fx, H);
      sc.add(boxP(x1 - w * fx, y1 - d * fx, zb, x1, y1, H3, plain, b));
      break;
    default: add(x0, y0, zb, x1, y1, H);
  }
  tops.sort(function (a, c2) { return c2[4] - a[4]; });
  return tops;
}

// ---- crowns ----
function beaconMast(sc, b, X, Y, z, h) {
  sc.add(boxP(X, Y, z, X + 1, Y + 1, z + h, flat(C('#c8c8cc')), b));
  sc.add(boxP(X, Y, z + h, X + 1, Y + 1, z + h + 1, flat(C('#c03838'), 9, P.red, (b.oid * 0.37) % 1), b));
}
// A rooftop plant room: louvred walls under a darker lid.
function plantRoom(sc, b, x0, y0, x1, y1, z, h) {
  sc.add(boxP(x0, y0, z, x1, y1, z + h, function (o, fc, u, v) { if (fc && fc.f === 'T') { setA(o, C('#a39e97')); return; } setA(o, Math.floor(v) % 2 ? C('#bdb8b0') : C('#a8a39c')); }, b));
}
// Glass panes in a frame that is lit from below at night.
function crownGlass(b) {
  var g = mix(b.gl[0], P.glassHi, 0.32);
  return function (o, fc, u, v, X, Y, Z) {
    if (!fc || fc.f === 'T') { setA(o, b.frame); return; }
    var ui = Math.floor(u), vi = Math.floor(fc.f === 'E' ? Z : v);
    if (ui % 5 === 0 || vi % 4 === 0) { setA(o, b.frame); setE(o, 12, b.neon, 0); return; }
    setA(o, g); o.fl |= GLASS;
  };
}
function towerCrown(sc, b, t, kind, r) {
  var i = Math.ceil(t[5] / 2) + 1, x0 = t[0] + i, y0 = t[1] + i, x1 = t[2] - i, y1 = t[3] - i, z = t[4], w = x1 - x0, d = y1 - y0, mx = (x0 + x1) / 2, my = (y0 + y1) / 2, fr = b.frame;
  if (w < 6 || d < 6) return;
  switch (kind) {
    case 'neon':
      sc.add(boxP(x0, y0, z, x1, y1, z + 6, function (o, fc, u, v) {
        setA(o, fr); if (!fc) return; if (fc.f === 'T') { roofTop(o, fc, u, v, b, fr); return; }
        var vi = Math.floor(v); if (vi === 4 || vi === 1) { setA(o, P.tube); setE(o, 2, b.neon, b.nk); }
      }, b));
      beaconMast(sc, b, mx, my, z + 6, 7); break;
    case 'stepped':
      var s = Math.max(2, Math.min(w, d) * 0.13), top = z;
      for (var k = 0; k < 3; k++) {
        var sk = k * s; if (w - 2 * sk < 4 || d - 2 * sk < 4) break;
        top = z + (k + 1) * 4.5;
        sc.add(boxP(x0 + sk, y0 + sk, z + k * 4.5, x1 - sk, y1 - sk, top, function (o, fc, u, v) {
          setA(o, fr); if (!fc) return; if (fc.f === 'T') { roofTop(o, fc, u, v, b, fr); return; }
          if (v > fc.Lv - 1.2) { setA(o, P.tube); setE(o, 2, b.neon, b.nk); }
        }, b));
      }
      beaconMast(sc, b, mx, my, top, 6); break;
    case 'spire':
      var bw = Math.max(4, Math.min(w, d) * 0.42);
      sc.add(boxP(mx - bw / 2, my - bw / 2, z, mx + bw / 2, my + bw / 2, z + 6, topSide(mul(fr, 0.9), fr), b));
      sc.add(boxP(mx - 1, my - 1, z + 6, mx + 1, my + 1, z + 16, flat(C('#d8dde3')), b));
      beaconMast(sc, b, mx - 0.5, my - 0.5, z + 16, 16); break;
    case 'pyramid':
      var zt = z + Math.min(w, d) / 2 - 1.5;
      sc.add(hipP(x0, y0, x1, y1, z, 1, zt, crownGlass(b), b));
      beaconMast(sc, b, mx - 0.5, my - 0.5, zt, 3); break;
    case 'slant':
      // one steep glass slope down to the street side, open to the sky behind
      var h = Math.min(w, d) * 0.5;
      if (r() < 0.5) sc.add(shedX(x0, y0 + 0.5, y1 - 0.5, z + h, w - 0.6, h / w, h, crownGlass(b), b));
      else sc.add(shedY(y0, x0 + 0.5, x1 - 0.5, z + h, d - 0.6, h / d, h, crownGlass(b), b));
      break;
    case 'frame':
      var fh2 = 11, tk = 1.4, ring = function (o, fc, u, v) { setA(o, fr); if (fc && fc.f !== 'T' && v < 0.7) { setA(o, P.tube); setE(o, 2, b.neon, b.nk); } };
      [[x0, y0], [x1 - tk, y0], [x0, y1 - tk], [x1 - tk, y1 - tk]].forEach(function (q) { sc.add(boxP(q[0], q[1], z, q[0] + tk, q[1] + tk, z + fh2, flat(fr), b)); });
      sc.add(boxP(x0, y0, z + fh2 - tk, x1, y0 + tk, z + fh2, ring, b)); sc.add(boxP(x0, y1 - tk, z + fh2 - tk, x1, y1, z + fh2, ring, b));
      sc.add(boxP(x0, y0, z + fh2 - tk, x0 + tk, y1, z + fh2, ring, b)); sc.add(boxP(x1 - tk, y0, z + fh2 - tk, x1, y1, z + fh2, ring, b));
      plantRoom(sc, b, x0 + w * 0.3, y0 + d * 0.3, x0 + w * 0.7, y0 + d * 0.7, z, 4); break;
    case 'helipad':
      var R = Math.min(9, Math.min(w, d) * 0.42);
      sc.add(boxP(mx - R, my - R, z, mx + R, my + R, z + 0.6, function (o, fc, u, v) {
        setA(o, C('#6b6872')); if (!fc || fc.f !== 'T') return;
        var du = u - R, dv = v - R, rr = Math.hypot(du, dv), a = Math.floor(du);
        setA(o, C('#5d5a64'));
        if (Math.abs(rr - R * 0.78) < 0.7) setA(o, C('#f2efe6'));
        else if (Math.abs(dv) < 2.6 && (a === -2 || a === 1)) setA(o, C('#f2c14e'));
        else if (dv >= -0.5 && dv < 0.5 && a >= -2 && a <= 1) setA(o, C('#f2c14e'));
        if (rr > R - 1 && rr < R && hh(Math.floor(u * 2), Math.floor(v * 2), 4) < 0.3) { setA(o, P.warm); setE(o, 11, P.warm, 0); }
      }, b));
      beaconMast(sc, b, x0 + 1, y0 + 1, z, 6); break;
    case 'pool':
      if (w > 22 && d > 20) { rooftop(sc, b, x0, y0, x1, y1, z, r, 'pool'); break; }
      // too small for a pool: a plant room instead
    default:
      plantRoom(sc, b, x0 + w * 0.15, y0 + d * 0.2, x0 + w * 0.6, y0 + d * 0.7, z, 5);
      if (w > 18) plantRoom(sc, b, x0 + w * 0.68, y0 + d * 0.15, x0 + w * 0.88, y0 + d * 0.4, z, 3);
      beaconMast(sc, b, x0 + w * 0.3, y0 + d * 0.4, z + 5, 7);
  }
}

// ---- podiums: a glass lobby, shops under awnings, or a parking podium with a deck on top ----
function towerPodium(sc, b, x0, y0, x1, y1, kind, r) {
  var fr = b.frame;
  if (kind === 'garage') {
    var fh = 5, decks = 3 + Math.floor(r() * 2), H = decks * fh + 1, conc = b.wall === b.frame ? pick(r, TOWER_WALLS) : b.wall;
    sc.add(boxP(x0, y0, 0, x1, y1, H, function (o, fc, u, v) {
      setA(o, conc); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
      if (fc.f === 'T') { setA(o, ((ui >> 2) + (vi >> 2)) & 1 ? C('#d9cfc2') : C('#cfc4b6')); return; }
      if (vi >= H - 1) { setA(o, b.band); return; }
      if (vi < fh) { if (vi >= 1 && vi < fh - 1 && ui % 8 >= 1 && ui % 8 < 7 && ui > 1 && ui < fc.Lu - 2) { setA(o, P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); } return; }
      var vf = vi % fh;
      if (vf >= 1 && vf < fh - 1 && ui % 10 !== 0 && ui > 1 && ui < fc.Lu - 2) { setA(o, C('#2a2730')); if (vf === 2 && hh(ui >> 2, vi / fh | 0, b.oid) < 0.35) setA(o, CARS[(hh(ui >> 2, vi, 5) * CARS.length) | 0]); }
    }, b));
    return H;
  }
  if (kind === 'retail') {
    var H2 = 8;
    sc.add(boxP(x0, y0, 0, x1, y1, H2, function (o, fc, u, v) {
      setA(o, b.wall); if (!fc) return; var ui = Math.floor(u), vi = Math.floor(v);
      if (fc.f === 'T') { roofTop(o, fc, u, v, b, b.wall); return; }
      if (vi === H2 - 1) { setA(o, b.band); return; }
      if (vi >= 1 && vi < 6 && ui % 9 >= 1 && ui % 9 < 8 && ui > 1 && ui < fc.Lu - 2) { setA(o, vi === 5 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, P.warm, 0); }
    }, b));
    var aw = flat(pick(r, ACCENT));
    sc.add(shedX(x1, y0 + 3, y1 - 3, 6.5, 2.5, 0.35, 0.8, aw, b)); sc.add(shedY(y1, x0 + 3, x1 - 3, 6.5, 2.5, 0.35, 0.8, aw, b));
    return H2;
  }
  var H3 = 10 + 2 * Math.floor(r() * 2);
  sc.add(boxP(x0, y0, 0, x1, y1, H3, function (o, fc, u, v) {
    if (!fc) { setA(o, fr); return; } if (fc.f === 'T') { roofTop(o, fc, u, v, b, fr); return; }
    var ui = Math.floor(u), vi = Math.floor(v);
    if (vi >= H3 - 2 || vi < 1) { setA(o, mul(fr, vi < 1 ? 0.8 : 1)); return; }
    if (ui % 5 === 0) { setA(o, fr); return; }
    setA(o, vi === H3 - 3 ? P.glassHi : P.glass); o.fl |= GLASS; setE(o, 7, C('#fff1d6'), 0);
  }, b));
  return H3;
}
// The podium deck beside the shaft: a pool and loungers on the wider strip, planters on the other.
function podiumDeck(sc, b, px1, py0, py1, px0, t, zb, r) {
  var sx = px1 - t[2], sy = py1 - t[3];
  if (sx >= 12) {
    var y1 = Math.min(py1 - 3, py0 + 3 + (py1 - py0) * 0.55);
    sc.add(boxP(t[2] + 3, py0 + 3, zb, px1 - 3, y1, zb + 0.6, poolMat, b));
    for (var y = y1 + 2; y + 2 < py1 - 2; y += 4) sc.add(boxP(px1 - 6, y, zb, px1 - 3, y + 2, zb + 1, topSide(C('#fbfaf6'), C('#d9d4cb')), b));
  }
  if (sy >= 9) for (var x = px0 + 3; x + 5 < Math.min(px1 - 3, t[2]); x += 9) sc.add(boxP(x, t[3] + 3, zb, x + 5, t[3] + 7, zb + 2, topSide(C('#5fa64a'), C('#c9b9a0')), b));
}
// Planters along the edge of each terrace and setback ledge.
function ledgeGarden(sc, b, t) {
  var x0 = t[0] + 1, y0 = t[1] + 1, x1 = t[2] - 1, y1 = t[3] - 1, z = t[4];
  if (x1 - x0 < 8 || y1 - y0 < 8) return;
  sc.add(boxP(x1 - 2, y0 + 2, z, x1, y1 - 2, z + 1.5, topSide(C('#5fa64a'), mul(b.wall, 0.9)), b));
  sc.add(boxP(x0 + 2, y1 - 2, z, x1 - 2, y1, z + 1.5, topSide(C('#5fa64a'), mul(b.wall, 0.9)), b));
}

// A tower for the skyline. p.kind is 'office' or 'condo'; p.did picks the district's leanings.
function skyTower(sc, x0, y0, x1, y1, p) {
  var kind = p.kind === 'condo' ? 'condo' : 'office', b = sc.bld(Object.assign({ name: kind === 'condo' ? 'Condo tower' : 'Office tower' }, p), x0, y0, x1, y1), r = rngf(p.seed || b.oid * 97), did = p.did;
  b.kind = kind; b.skin = towerPick(r, kind, 'skin', did);
  var gname = towerPick(r, kind, 'glass', did); b.gl = GLASS_SETS[gname];
  b.frame = pick(r, gname === 'bronze' || gname === 'smoke' ? DARK_TRIMS : TRIMS);
  b.wall = b.skin === 'balcony' || b.skin === 'ribbon' || b.skin === 'punched' ? pick(r, TOWER_WALLS) : (b.skin === 'grid' || b.skin === 'fins' ? pick(r, TRIMS) : b.frame);
  b.band = pick(r, ACCENT); b.spine = b.skin === 'punched' && r() < 0.5; b.neon = p.crownNeon || pick(r, CROWNS); b.nk = r();
  b.fh = kind === 'condo' ? 5 : 6; b.pitch = 3 + Math.floor(r() * 2); b.bay = 8 + Math.floor(r() * 4); b.roof = pick(r, ['gravel', 'membrane', 'gravel', 'dark']);
  b.edgeGlow = kind === 'office' && r() < 0.22;
  var mass = towerPick(r, kind, 'mass', did), crown = towerPick(r, kind, 'crown', did), podium = towerPick(r, kind, 'podium', did);
  b.mass = mass; b.podium = podium;
  var px0 = x0 + 1, py0 = y0 + 1, px1 = x1 - 1, py1 = y1 - 1, tx0 = px0 + 4, ty0 = py0 + 4, tx1 = px1 - 4, ty1 = py1 - 4;
  // a parking podium keeps a deck in front of the shaft when the lot is deep enough
  if (podium === 'garage') { if (px1 - px0 >= 48) tx1 = Math.round(tx0 + (tx1 - tx0) * 0.66); if (py1 - py0 >= 48) ty1 = Math.round(ty0 + (ty1 - ty0) * 0.72); }
  var lim = kind === 'condo' ? 12 : 18;
  if (tx1 - tx0 > ty1 - ty0 + lim) tx1 = tx0 + (ty1 - ty0) + lim; else if (ty1 - ty0 > tx1 - tx0 + lim) ty1 = ty0 + (tx1 - tx0) + lim;
  var zb = towerPodium(sc, b, px0, py0, px1, py1, podium, r);
  b.zb = zb;
  var room = p.room || 1e9, rise = crownRise(crown, tx1 - tx0, ty1 - ty0), F = Math.max(3, p.floors || 20);
  while (F > 3 && zb + F * b.fh + rise > room) F--;
  if (zb + F * b.fh + rise > room) crown = 'none';
  b.crown = crown;
  var ledges = [], tops = towerShaft(sc, b, tx0, ty0, tx1, ty1, zb, zb + F * b.fh, mass, r, ledges);
  if (crown !== 'none') tops.forEach(function (t, n) { if (n === 0 || mass === 'twin') towerCrown(sc, b, t, crown, r); });
  ledges.forEach(function (t) { ledgeGarden(sc, b, t); });
  if (podium === 'garage') podiumDeck(sc, b, px1, py0, py1, px0, [tx0, ty0, tx1, ty1], zb, r);
  b.H = zb + F * b.fh;
  return b;
}
