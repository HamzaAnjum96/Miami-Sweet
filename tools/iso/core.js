// Miami Sweet: isometric map concept renderer, core.
// A 2:1 isometric ray caster. Every building, prop and road is lit by the
// same pass, so gameplay buildings and set dressing can never look different.
var T = 16;                 // world units per tile
var WD = 2;                 // water sits this many px below the ground
var GROUND = 1, WATER = 2, GLASS = 4, DYN = 8, SPRITE = 16;

function rngf(seed) { var a = seed >>> 0; return function () { a = (a + 0x6D2B79F5) | 0; var t = Math.imul(a ^ (a >>> 15), 1 | a); t = (t + Math.imul(t ^ (t >>> 7), 61 | t)) ^ t; return ((t ^ (t >>> 14)) >>> 0) / 4294967296; }; }
function hh(x, y, z) { var h = Math.imul(x | 0, 0x27d4eb2d) ^ Math.imul((y | 0) + 0x9e37, 0x165667b1) ^ Math.imul((z | 0) + 0x7f4a, 0x85ebca6b); h = Math.imul(h ^ (h >>> 15), 0x2c1b3c6d); h = Math.imul(h ^ (h >>> 12), 0x297a2d39); return ((h ^ (h >>> 15)) >>> 0) / 4294967296; }
function vnoise(x, y, s) { var xi = Math.floor(x), yi = Math.floor(y), xf = x - xi, yf = y - yi, u = xf * xf * (3 - 2 * xf), v = yf * yf * (3 - 2 * yf); var a = hh(xi, yi, s), b = hh(xi + 1, yi, s), c = hh(xi, yi + 1, s), d = hh(xi + 1, yi + 1, s); return a + (b - a) * u + (c - a) * v + (a - b - c + d) * u * v; }
function C(s) { var n = parseInt(s.slice(1), 16); return [(n >> 16) & 255, (n >> 8) & 255, n & 255]; }
function mix(a, b, t) { return [a[0] + (b[0] - a[0]) * t, a[1] + (b[1] - a[1]) * t, a[2] + (b[2] - a[2]) * t]; }
function mul(c, f) { return [c[0] * f, c[1] * f, c[2] * f]; }

var OUT = { r: 0, g: 0, b: 0, ek: 0, er: 0, eg: 0, eb: 0, key: 0, fl: 0, skip: false };
function reset(o) { o.ek = 0; o.fl = 0; o.skip = false; o.key = 0; }
function setA(o, c) { o.r = c[0]; o.g = c[1]; o.b = c[2]; }
function setE(o, k, c, key) { o.ek = k; o.er = c[0]; o.eg = c[1]; o.eb = c[2]; o.key = key; }

// ---- 3 x 5 sign font ----
var FONT = { A: '010101111101101', B: '110101110101110', C: '011100100100011', D: '110101101101110', E: '111100110100111', F: '111100110100100', G: '011100101101011', H: '101101111101101', I: '111010010010111', J: '001001001101010', K: '101101110101101', L: '100100100100111', M: '101111111101101', N: '110101101101101', O: '010101101101010', P: '110101110100100', Q: '010101101110011', R: '110101110101101', S: '011100010001110', T: '111010010010010', U: '101101101101111', V: '101101101101010', W: '101101111111101', X: '101101010101101', Y: '101101010010010', Z: '111001010100111', ' ': '000000000000000', '0': '111101101101111', '1': '010110010010111', '2': '110001010100111', '3': '110001010001110', '4': '101101111001001', '5': '111100110001110', '6': '011100110101010', '7': '111001010010010', '8': '010101010101010', '9': '010101011001110', '$': '011110010011110', '&': '010101010101011', '-': '000000111000000' };
function textPix(str, x, y) { if (y < 0 || y >= 5 || x < 0) return false; var i = Math.floor(x / 4), cx = x - i * 4; if (i >= str.length || cx >= 3) return false; var g = FONT[str[i]] || FONT[' ']; return g[y * 3 + cx] === '1'; }
function vtextPix(str, x, y) { if (x < 0 || x >= 3 || y < 0) return false; var i = Math.floor(y / 6), cy = y - i * 6; if (i >= str.length || cy >= 5) return false; var g = FONT[str[i]] || FONT[' ']; return g[cy * 3 + x] === '1'; }

// ---- palette (albedo: the colour things are by day) ----
var P = {
  asphalt: C('#4b4958'), asphalt2: C('#57535f'), lane: C('#e8c766'), white: C('#ece6da'),
  walk: C('#cbc3b7'), walk2: C('#b4aca2'), grass: C('#6aa84f'), grass2: C('#5b9845'), sand: C('#eed8a0'), sand2: C('#e2c78c'),
  water: C('#2b6d9c'), shallow: C('#3f9cb6'), promen: C('#e6b8a3'), promen2: C('#d7a28d'), yard: C('#b99b6c'), lot: C('#67636f'), plaza: C('#ddd0c1'),
  roof: C('#bfb6aa'), roof2: C('#aca397'), glass: C('#3d5e85'), glassHi: C('#93b6da'), interior: C('#2a2230'), tube: C('#efe4ee'),
  tile: C('#c4623f'), tile2: C('#a14b32'), tile3: C('#d9784f'), shingle: C('#d8cfc2'), shingle2: C('#c3b9ab'),
  trunk: C('#8a6a48'), trunk2: C('#6c5036'), frond: C('#3f8e4c'), frond2: C('#2b6a3c'), frond3: C('#78c45f'),
  leaf: C('#4d9145'), leaf2: C('#3b763b'), leaf3: C('#74b85c'),
  warm: C('#ffd27e'), cool: C('#d4ecff'), sodium: C('#ffae48'), pink: C('#ff4fa6'), cyan: C('#40f0ff'), violet: C('#b86dff'), mint: C('#5fffc1'), red: C('#ff3b3b'), blue: C('#3b6bff'), fire: C('#ff7a22'), fire2: C('#ffd45a'),
  soot: C('#2b2428'), char: C('#3b3337'), wood: C('#b48a5a'), wood2: C('#8c6941'), concrete: C('#aaa49c'), concrete2: C('#8e8880'), iron: C('#33303a'), tag: C('#a6ff3a'), tag2: C('#ff3d8e')
};
// The ground of the farms, the Everglades and the mangrove shore.
var G2 = {
  crop: C('#5c9a3c'), crop2: C('#4f8a34'), soil: C('#8b6d4c'), soil2: C('#7d6244'), plow: C('#9a7650'), furrow: C('#6e5238'),
  pot: C('#3d7a3a'), pot2: C('#4c8c42'), grove: C('#4e8a3e'), grove2: C('#457c37'),
  saw: C('#a3a062'), saw2: C('#919a5a'), saw3: C('#b8b075'), marsh: C('#7c8a55'), marsh2: C('#6c7d4c'),
  dirt: C('#c2a57c'), dirt2: C('#b0946c'), fair: C('#82c45e'), fair2: C('#74b552'), mud: C('#4a5636'), mud2: C('#56603c'),
  ycrop: C('#9fb64e'), ycrop2: C('#8fa646'), lcrop: C('#8fca66'), lcrop2: C('#7fba5a'),
  mangrove: C('#2f5a2e'), mangrove2: C('#3d6b34'), mangrove3: C('#4f7d3c'),
  turf: C('#5fae4a'), turf2: C('#55a043'), track: C('#b4553e'), track2: C('#a84d38'), infield: C('#c98a55'), infield2: C('#bd7f4c'),
  court: C('#3f7fae')
};

// ---- scene ----
function Scene(wt, ht, name) {
  this.name = name; this.wt = wt; this.ht = ht; this.W = Math.round(wt * T); this.H = Math.round(ht * T);
  this.g = new Uint8Array(this.W * this.H);
  this.parts = []; this.sprites = []; this.palms = []; this.lamps = []; this.shops = []; this.cars = []; this.walkers = []; this.boats = []; this.smokes = []; this.blds = []; this.blobs = []; this.flags = []; this.birds = 0;
  this.OX = this.H; this.OY = 130; this.SW = this.W + this.H; this.SH = Math.ceil((this.W + this.H) / 2 + this.OY + 8);
  this.nextId = 1;
}
Scene.prototype.fill = function (x0, y0, x1, y1, code) {
  x0 = Math.max(0, Math.floor(x0)); y0 = Math.max(0, Math.floor(y0)); x1 = Math.min(this.W, Math.ceil(x1)); y1 = Math.min(this.H, Math.ceil(y1));
  for (var y = y0; y < y1; y++) for (var x = x0; x < x1; x++) this.g[y * this.W + x] = code;
};
Scene.prototype.gAt = function (X, Y) { var x = Math.floor(X), y = Math.floor(Y); if (x < 0 || y < 0 || x >= this.W || y >= this.H) return this.outside || 0; return this.g[y * this.W + x]; };
Scene.prototype.bld = function (p, x0, y0, x1, y1) { var b = Object.assign({ oid: this.nextId++, x0: x0, y0: y0, x1: x1, y1: y1, top: 0 }, p); this.blds.push(b); return b; };
Scene.prototype.add = function (pt) { this.parts.push(pt); if (pt.b && pt.bb[5] > pt.b.top) pt.b.top = pt.bb[5]; return pt; };
Scene.prototype.screen = function (X, Y, Z) { return [X - Y + this.OX, (X + Y) / 2 - Z + this.OY]; };

// Heights of everything solid, for sun shadows.
Scene.prototype.heights = function () {
  var W = this.W, H = this.H, hm = new Float32Array(W * H), top = 0;
  for (var wi = 0; wi < W * H; wi++) if (this.g[wi] < 2) hm[wi] = -WD;
  for (var n = 0; n < this.parts.length; n++) {
    var pt = this.parts[n], bb = pt.bb, pl = pt.planes;
    var x0 = Math.max(0, Math.floor(bb[0])), x1 = Math.min(W - 1, Math.ceil(bb[3])), y0 = Math.max(0, Math.floor(bb[1])), y1 = Math.min(H - 1, Math.ceil(bb[4]));
    for (var y = y0; y <= y1; y++) for (var x = x0; x <= x1; x++) {
      var X = x + 0.5, Y = y + 0.5, zt = 1e9, zb = -1e9, ok = true;
      for (var k = 0; k < pl.length; k++) {
        var q = pl[k], r = q[3] - q[0] * X - q[1] * Y;
        if (q[2] > 1e-9) { var z = r / q[2]; if (z < zt) zt = z; }
        else if (q[2] < -1e-9) { var z2 = r / q[2]; if (z2 > zb) zb = z2; }
        else if (r < 0) { ok = false; break; }
      }
      if (ok && zt > zb && zt > hm[y * W + x]) { hm[y * W + x] = zt; if (zt > top) top = zt; }
    }
  }
  this.hmap = hm; this.hmax = top + 1;
  // contact shadows: ground next to walls is darker
  var ao = new Float32Array(W * H).fill(1);
  for (var y3 = 1; y3 < H - 1; y3++) for (var x3 = 1; x3 < W - 1; x3++) {
    var i = y3 * W + x3; if (hm[i] > 0.5) continue; var a = 1;
    for (var d = 1; d <= 2; d++) {
      if (x3 - d >= 0 && hm[i - d] > 3) a = Math.min(a, d === 1 ? 0.74 : 0.88);
      if (y3 - d >= 0 && hm[i - d * W] > 3) a = Math.min(a, d === 1 ? 0.74 : 0.88);
      if (x3 + d < W && hm[i + d] > 3) a = Math.min(a, d === 1 ? 0.8 : 0.9);
      if (y3 + d < H && hm[i + d * W] > 3) a = Math.min(a, d === 1 ? 0.8 : 0.9);
    }
    ao[i] = a;
  }
  this.ao = ao;
  // light maps: street lamps (sodium) and shop/flood light (warm white)
  this.lampMap = this.splat(this.lamps); this.shopMap = this.splat(this.shops);
};
Scene.prototype.splat = function (list) {
  var W = this.W, H = this.H, m = new Float32Array(W * H);
  for (var n = 0; n < list.length; n++) {
    var L = list[n], r = L[2], f = L[3] || 1;
    var x0 = Math.max(0, Math.floor(L[0] - r)), x1 = Math.min(W - 1, Math.ceil(L[0] + r)), y0 = Math.max(0, Math.floor(L[1] - r)), y1 = Math.min(H - 1, Math.ceil(L[1] + r));
    for (var y = y0; y <= y1; y++) for (var x = x0; x <= x1; x++) { var d = Math.hypot(x + 0.5 - L[0], y + 0.5 - L[1]) / r; if (d < 1) m[y * W + x] += Math.pow(1 - d, 1.4) * f; }
  }
  return m;
};
function band(v) { return v > 0.8 ? 1 : v > 0.45 ? 0.66 : v > 0.18 ? 0.36 : v > 0.06 ? 0.14 : 0; }

// ---- time of day: art-directed light, the sun always comes from the front right ----
var LK = [
  [0, { el: -8, sun: '#000000', sunI: 0, amb: '#2e3f86', ambI: 0.43, moon: 0.24, lamp: 1, neon: 1, win: 0.36, winI: 1, shop: 0.5, refl: 0.06 }],
  [5.4, { el: -8, sun: '#000000', sunI: 0, amb: '#2e3f86', ambI: 0.43, moon: 0.24, lamp: 1, neon: 1, win: 0.2, winI: 1, shop: 0.15, refl: 0.06 }],
  [6.6, { el: 7, sun: '#ff9c78', sunI: 0.42, amb: '#8174b8', ambI: 0.4, moon: 0, lamp: 0.5, neon: 0.35, win: 0.22, winI: 0.8, shop: 0.4, refl: 0.14 }],
  [8.2, { el: 52, sun: '#fff1da', sunI: 0.98, amb: '#a3bde8', ambI: 0.5, moon: 0, lamp: 0, neon: 0, win: 0.05, winI: 0.25, shop: 0.35, refl: 0.16 }],
  [16.4, { el: 52, sun: '#fff1da', sunI: 0.98, amb: '#a3bde8', ambI: 0.5, moon: 0, lamp: 0, neon: 0, win: 0.05, winI: 0.25, shop: 0.35, refl: 0.16 }],
  [18.0, { el: 17, sun: '#ffb26e', sunI: 0.95, amb: '#d59cc2', ambI: 0.46, moon: 0, lamp: 0, neon: 0.25, win: 0.12, winI: 0.5, shop: 0.6, refl: 0.2 }],
  [19.3, { el: 4, sun: '#ff7562', sunI: 0.42, amb: '#6a5cb0', ambI: 0.41, moon: 0.08, lamp: 0.85, neon: 0.9, win: 0.42, winI: 0.95, shop: 1, refl: 0.14 }],
  [20.6, { el: -8, sun: '#000000', sunI: 0, amb: '#2e3f86', ambI: 0.43, moon: 0.24, lamp: 1, neon: 1, win: 0.55, winI: 1, shop: 1, refl: 0.06 }],
  [24, { el: -8, sun: '#000000', sunI: 0, amb: '#2e3f86', ambI: 0.43, moon: 0.24, lamp: 1, neon: 1, win: 0.36, winI: 1, shop: 0.5, refl: 0.06 }]
];
function lightAt(tod) {
  tod = ((tod % 24) + 24) % 24; var i = 0; while (i < LK.length - 2 && LK[i + 1][0] <= tod) i++;
  var a = LK[i], b = LK[i + 1], f = (tod - a[0]) / (b[0] - a[0]), A = a[1], B = b[1], L = {};
  for (var k in A) L[k] = (typeof A[k] === 'number') ? A[k] + (B[k] - A[k]) * f : mix(C(A[k]), C(B[k]), f);
  var el = Math.max(2, L.el) * Math.PI / 180, ce = Math.cos(el);
  var S = [0.88 * ce, 0.47 * ce, Math.sin(el)], n = Math.hypot(S[0], S[1], S[2]); L.S = [S[0] / n, S[1] / n, S[2] / n];
  L.M = [-0.35, 0.45, 0.82]; L.moonC = C('#a9c1ff'); L.lampC = mix(P.sodium, [255, 255, 255], 0.08); L.shopC = C('#ffe2a8');
  L.night = Math.min(1, Math.max(0, L.lamp)); L.tod = tod; L.day = L.sunI > 0.6 ? 1 : 0;
  return L;
}

// ---- raster: a G-buffer for one view of the scene ----
function Raster(sc, vx, vy, w, h, step) {
  this.sc = sc; this.vx = vx; this.vy = vy; this.w = w; this.h = h; this.step = step || 1; var N = w * h; this.N = N;
  this.s = new Float32Array(N).fill(-1e9); this.wx = new Float32Array(N); this.wy = new Float32Array(N); this.wz = new Float32Array(N);
  this.nx = new Float32Array(N); this.ny = new Float32Array(N); this.nz = new Float32Array(N);
  this.alb = new Float32Array(N * 3); this.emi = new Float32Array(N * 3); this.ek = new Uint8Array(N); this.key = new Float32Array(N);
  this.oid = new Uint32Array(N); this.fl = new Uint8Array(N);
}
Raster.prototype.write = function (i, s, X, Y, Z, nx, ny, nz, o, oid) {
  this.s[i] = s; this.wx[i] = X; this.wy[i] = Y; this.wz[i] = Z; this.nx[i] = nx; this.ny[i] = ny; this.nz[i] = nz;
  var j = i * 3; this.alb[j] = o.r; this.alb[j + 1] = o.g; this.alb[j + 2] = o.b;
  this.ek[i] = o.ek; if (o.ek) { this.emi[j] = o.er; this.emi[j + 1] = o.eg; this.emi[j + 2] = o.eb; this.key[i] = o.key; }
  this.oid[i] = oid; this.fl[i] = o.fl;
};
Raster.prototype.ground = function () {
  var sc = this.sc, w = this.w, h = this.h, o = OUT, st = this.step;
  for (var py = 0; py < h; py++) for (var px = 0; px < w; px++) {
    var sx = this.vx + (px + 0.5) * st - sc.OX, sy = this.vy + (py + 0.5) * st - sc.OY, a = sx / 2 + sy, b = sy - sx / 2;
    var i = py * w + px, code = sc.gAt(a, b), s = 0, nx = 0, ny = 0, nz = 1, X = a, Y = b; reset(o);
    if (code >= 2) { groundShade(o, code, a, b); o.fl |= GROUND; }
    else {
      var hit = false;
      for (s = -0.5; s >= -WD; s -= 0.5) {
        var c2 = sc.gAt(a + s, b + s);
        if (c2 >= 2) { hit = true; if (Math.floor(a + s) !== Math.floor(a + s + 0.5)) { nx = 1; nz = 0; } else { ny = 1; nz = 0; }
          setA(o, c2 === 2 ? mul(P.sand2, 0.82) : (Math.floor(s * 2) & 1 ? P.concrete : P.concrete2)); o.fl = GROUND; X = a + s; Y = b + s; break; }
      }
      if (!hit) { s = -WD; X = a - WD; Y = b - WD; groundShade(o, sc.gAt(X, Y), X, Y); o.fl = WATER; }
    }
    this.write(i, s, X, Y, s, nx, ny, nz, o, 0);
  }
};
function groundShade(o, code, X, Y) {
  var xi = Math.floor(X), yi = Math.floor(Y), n = hh(xi, yi, 7);
  switch (code) {
    case 0: setA(o, P.water); o.fl = WATER; break;
    case 1: setA(o, P.shallow); o.fl = WATER; break;
    case 2: setA(o, n < 0.16 ? P.sand2 : P.sand); break;
    case 3: setA(o, n < 0.3 ? P.grass2 : P.grass); break;
    case 4: setA(o, ((xi & 7) === 0 || (yi & 7) === 0) ? P.walk2 : P.walk); break;
    case 5: setA(o, n < 0.07 ? P.asphalt2 : P.asphalt); break;
    case 6: setA(o, P.lane); break;
    case 7: setA(o, P.white); break;
    case 8: setA(o, ((xi + yi) & 3) === 0 ? P.promen2 : P.promen); break;
    case 9: setA(o, n < 0.08 ? P.asphalt2 : P.lot); break;
    case 10: setA(o, P.white); break;
    case 11: setA(o, n < 0.25 ? mul(P.yard, 0.92) : P.yard); break;
    case 12: setA(o, ((xi >> 2) + (yi >> 2)) & 1 ? P.plaza : mul(P.plaza, 0.93)); break;
    case 13: setA(o, n < 0.3 ? mul(P.asphalt, 1.12) : mul(P.asphalt, 1.2)); break;
    case 14: setA(o, n < 0.06 ? mul(P.walk, 0.97) : P.walk); break;
    case 15: setA(o, n < 0.07 ? C('#8b8796') : C('#9a96a4')); break;
    // Greater Miami: fields, groves, sawgrass, tracks, fairways and mangroves (greater.js)
    case 16: setA(o, (yi & 3) < 2 ? (n < 0.2 ? G2.crop2 : G2.crop) : (n < 0.3 ? G2.soil2 : G2.soil)); break;
    case 17: setA(o, (xi & 3) < 2 ? (n < 0.2 ? G2.crop2 : G2.crop) : (n < 0.3 ? G2.soil2 : G2.soil)); break;
    case 18: setA(o, yi % 3 === 0 ? G2.furrow : (n < 0.25 ? G2.soil2 : G2.plow)); break;
    case 19: setA(o, (xi & 3) < 2 && (yi & 3) < 2 ? (n < 0.3 ? G2.pot2 : G2.pot) : (n < 0.3 ? G2.soil2 : G2.soil)); break;
    case 20: setA(o, n < 0.35 ? G2.grove2 : G2.grove); break;
    case 21: var sw = vnoise(X / 23, Y / 23, 3); setA(o, n < 0.03 ? G2.saw3 : (sw > 0.6 ? G2.marsh : (sw > 0.47 ? G2.saw2 : G2.saw))); break;
    case 22: setA(o, n < 0.4 ? G2.marsh2 : G2.marsh); break;
    case 23: setA(o, n < 0.3 ? G2.dirt2 : G2.dirt); break;
    case 24: setA(o, ((xi + yi) >> 3) & 1 ? G2.fair : G2.fair2); break;
    case 25: setA(o, n < 0.4 ? G2.mud2 : G2.mud); break;
    case 26: setA(o, (xi & 3) < 2 ? (n < 0.25 ? G2.ycrop2 : G2.ycrop) : (n < 0.3 ? G2.soil2 : G2.soil)); break;
    case 27: setA(o, (yi & 3) < 2 ? (n < 0.25 ? G2.lcrop2 : G2.lcrop) : (n < 0.3 ? G2.soil2 : G2.soil)); break;
    // sports grounds (catalog.js): turf mown in stripes, a running track, a ball field's infield, a court
    case 28: setA(o, ((xi >> 2) & 1) ? G2.turf : G2.turf2); break;
    case 29: setA(o, n < 0.2 ? G2.track2 : G2.track); break;
    case 30: setA(o, n < 0.25 ? G2.infield2 : G2.infield); break;
    case 31: setA(o, G2.court); break;
    default: setA(o, P.walk);
  }
}
// Ray-cast one convex part (a list of half-spaces) into the G-buffer.
Raster.prototype.part = function (pt, buf) {
  var sc = this.sc, bb = pt.bb, mnx = 1e9, mxx = -1e9, mny = 1e9, mxy = -1e9;
  for (var k = 0; k < 8; k++) {
    var X = k & 1 ? bb[3] : bb[0], Y = k & 2 ? bb[4] : bb[1], Z = k & 4 ? bb[5] : bb[2];
    var sx = (X - Y + sc.OX - this.vx) / this.step, sy = ((X + Y) / 2 - Z + sc.OY - this.vy) / this.step;
    if (sx < mnx) mnx = sx; if (sx > mxx) mxx = sx; if (sy < mny) mny = sy; if (sy > mxy) mxy = sy;
  }
  var x0 = Math.max(0, Math.floor(mnx) - 1), x1 = Math.min(this.w - 1, Math.ceil(mxx) + 1), y0 = Math.max(0, Math.floor(mny) - 1), y1 = Math.min(this.h - 1, Math.ceil(mxy) + 1);
  if (x0 > x1 || y0 > y1) return;
  var pl = pt.planes, np = pl.length, o = OUT, zb = buf || this.s;
  for (var py = y0; py <= y1; py++) for (var px = x0; px <= x1; px++) {
    var sx2 = this.vx + (px + 0.5) * this.step - sc.OX, sy2 = this.vy + (py + 0.5) * this.step - sc.OY, a = sx2 / 2 + sy2, b = sy2 - sx2 / 2;
    var smin = -1e9, smax = 1e9, fi = -1;
    for (var n = 0; n < np; n++) {
      var q = pl[n], D = q[0] + q[1] + q[2], kk = q[0] * a + q[1] * b;
      if (D > 1e-9) { var ub = (q[3] - kk) / D; if (ub < smax) { smax = ub; fi = n; } }
      else if (D < -1e-9) { var lb = (q[3] - kk) / D; if (lb > smin) smin = lb; }
      else if (kk > q[3]) { smin = 1e9; break; }
    }
    if (smin > smax || fi < 0) continue;
    var i = py * this.w + px; if (smax <= zb[i]) continue;
    var s = smax, Xw = a + s, Yw = b + s, Zw = s, qq = pl[fi], fc = qq[4], u = 0, v = 0;
    if (fc) { var dx = Xw - fc.O[0], dy = Yw - fc.O[1], dz = Zw - fc.O[2]; u = dx * fc.U[0] + dy * fc.U[1] + dz * fc.U[2]; v = dx * fc.V[0] + dy * fc.V[1] + dz * fc.V[2]; }
    reset(o); pt.mat(o, fc, u, v, Xw, Yw, Zw, pt); if (o.skip) continue;
    var nl = Math.hypot(qq[0], qq[1], qq[2]);
    if (buf) { buf[i] = s; this.dynWrite(i, s, Xw, Yw, Zw, qq[0] / nl, qq[1] / nl, qq[2] / nl, o, pt.oid); }
    else this.write(i, s, Xw, Yw, Zw, qq[0] / nl, qq[1] / nl, qq[2] / nl, o, pt.oid);
  }
};
// Billboard sprites stand upright, facing the camera.
Raster.prototype.sprite = function (sp, X, Y, Z, oid, key, buf) {
  if (this.step !== 1) return;
  var sc = this.sc, bx = X - Y + sc.OX - this.vx, by = (X + Y) / 2 - Z + sc.OY - this.vy;
  var ox = Math.round(bx) - sp.ax, oy = Math.round(by) - sp.ay, o = OUT, zb = buf || this.s;
  for (var j = 0; j < sp.h; j++) {
    var py = oy + j; if (py < 0 || py >= this.h) continue;
    for (var k = 0; k < sp.w; k++) {
      var px = ox + k; if (px < 0 || px >= this.w) continue;
      var si = j * sp.w + k; if (!sp.c[si * 4 + 3]) continue;
      var up = sp.ay - j, s = Z + up + 0.4, i = py * this.w + px; if (s <= zb[i]) continue;
      var t = (k - sp.ax) / 2; reset(o); o.r = sp.c[si * 4]; o.g = sp.c[si * 4 + 1]; o.b = sp.c[si * 4 + 2]; o.fl = SPRITE;
      if (sp.e[si]) { o.ek = sp.e[si]; o.er = sp.ec[si * 3]; o.eg = sp.ec[si * 3 + 1]; o.eb = sp.ec[si * 3 + 2]; o.key = (key + si * 0.0137) % 1; }
      if (buf) { buf[i] = s; this.dynWrite(i, s, X + t, Y - t, Z + up, 0.5, 0.5, 0.71, o, oid); }
      else this.write(i, s, X + t, Y - t, Z + up, 0.5, 0.5, 0.71, o, oid);
    }
  }
};
function Spr(w, h, ax, ay) { this.w = w; this.h = h; this.ax = ax; this.ay = ay; this.c = new Uint8ClampedArray(w * h * 4); this.e = new Uint8Array(w * h); this.ec = new Uint8ClampedArray(w * h * 3); }
Spr.prototype.p = function (x, y, c, ek, ec) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= this.w || y >= this.h) return; var i = y * this.w + x; this.c[i * 4] = c[0]; this.c[i * 4 + 1] = c[1]; this.c[i * 4 + 2] = c[2]; this.c[i * 4 + 3] = 255; this.e[i] = ek || 0; if (ek) { this.ec[i * 3] = ec[0]; this.ec[i * 3 + 1] = ec[1]; this.ec[i * 3 + 2] = ec[2]; } };

// ---- renderer: static G-buffer once, lighting per time of day, cheap per-frame animation ----
function Renderer(sc, vx, vy, w, h) {
  this.sc = sc; if (!sc.hmap) sc.heights();
  var R = new Raster(sc, vx, vy, w, h); this.R = R; this.w = w; this.h = h; var N = w * h;
  R.ground();
  for (var n = 0; n < sc.parts.length; n++) R.part(sc.parts[n]);
  for (var m = 0; m < sc.sprites.length; m++) { var s = sc.sprites[m]; R.sprite(s.sp, s.X, s.Y, s.Z || 0, s.oid || 0, s.key || 0); }
  this.base = new Float32Array(N * 3); this.sunv = new Float32Array(N * 3); this.col = new Float32Array(N * 3); this.E = new Float32Array(N * 3); this.G = new Float32Array(N * 3);
  this.dz = new Float32Array(N); this.dyn = []; this.focus = 0; this.cues = false; this.L = null;
  // lists: emissive pixels, water pixels with their mirror source
  var em = [], wa = [], mir = [], md = [];
  for (var i = 0; i < N; i++) {
    if (R.ek[i]) em.push(i);
    if (R.fl[i] & WATER) {
      var px = i % w, py = (i / w) | 0, y0 = -1;
      for (var yy = py - 1; yy >= 0 && py - yy < 70; yy--) if (!(R.fl[yy * w + px] & WATER)) { y0 = yy; break; }
      var src = y0 >= 0 ? y0 - (py - y0) + 1 : -1;
      wa.push(i); mir.push(src >= 0 ? src * w + px : -1); md.push(y0 >= 0 ? py - y0 : 99);
    }
  }
  this.em = Int32Array.from(em); this.wa = Int32Array.from(wa); this.mir = Int32Array.from(mir); this.md = Int32Array.from(md);
  this.rings = [];
  for (var b = 0; b < sc.blds.length; b++) if (sc.blds[b].place) this.rings.push(this.ringPixels(sc.blds[b]));
}
Renderer.prototype.ringPixels = function (b) {
  var R = this.R, out = [], g = 2.5;
  for (var i = 0; i < R.N; i++) {
    if (!(R.fl[i] & GROUND) || R.wz[i] > 0.5 || R.nz[i] < 0.5) continue;
    var X = R.wx[i], Y = R.wy[i];
    var inO = X > b.x0 - g && X < b.x1 + g && Y > b.y0 - g && Y < b.y1 + g, inI = X > b.x0 && X < b.x1 && Y > b.y0 && Y < b.y1;
    if (inO && !inI) out.push(i, Math.floor((X + Y) / 3));
  }
  return { b: b, px: out };
};
Renderer.prototype.setTime = function (tod) {
  var L = lightAt(tod), R = this.R, sc = this.sc, N = R.N; this.L = L;
  var S = L.S, blob = this.blobMask(L);
  for (var i = 0; i < N; i++) {
    var j = i * 3, nx = R.nx[i], ny = R.ny[i], nz = R.nz[i], X = R.wx[i], Y = R.wy[i], Z = R.wz[i];
    var xi = X | 0, yi = Y | 0, inb = xi >= 0 && yi >= 0 && xi < sc.W && yi < sc.H, ci = yi * sc.W + xi;
    var ao = (inb && Z < 1.5 && nz > 0.5) ? sc.ao[ci] : (Z < 2 && nz < 0.5 ? 0.86 : 1);
    var amb = L.ambI * (0.7 + 0.3 * nz), moon = L.moon * Math.max(0, nx * L.M[0] + ny * L.M[1] + nz * L.M[2]);
    var lamp = 0, shop = 0;
    if (inb && Z < 16) { var hat = Math.max(0, 1 - Z / 16) * (nz > 0.5 ? 1 : 0.75); lamp = band(sc.lampMap[ci]) * L.lamp * hat; shop = band(sc.shopMap[ci]) * L.shop * hat; }
    var sh = 0;
    if (L.sunI > 0) { sh = sunShadow(sc, X, Y, Z, nx, ny, nz, S); if (!sh && inb && Z < 1 && blob[ci]) sh = 0.85; }
    var ndl = Math.max(0, nx * S[0] + ny * S[1] + nz * S[2]) * (1 - sh) * L.sunI;
    for (var c = 0; c < 3; c++) {
      var a = R.alb[j + c] / 255;
      this.base[j + c] = a * (L.amb[c] / 255 * amb + L.moonC[c] / 255 * moon + L.lampC[c] / 255 * lamp + L.shopC[c] / 255 * shop) * ao * 255;
      this.sunv[j + c] = a * (L.sun[c] / 255) * ndl * ao * 255;
    }
  }
};
Renderer.prototype.blobMask = function (L) {
  var sc = this.sc, W = sc.W, H = sc.H, m = new Uint8Array(W * H); if (L.sunI <= 0) return m;
  var S = L.S, k = Math.min(3, Math.hypot(S[0], S[1]) / Math.max(0.2, S[2]));
  var hx = -S[0] / Math.hypot(S[0], S[1]), hy = -S[1] / Math.hypot(S[0], S[1]);
  for (var n = 0; n < sc.blobs.length; n++) {
    var bl = sc.blobs[n], cx = bl[0] + hx * bl[3] * k, cy = bl[1] + hy * bl[3] * k, r = bl[2];
    for (var y = Math.floor(cy - r); y <= cy + r; y++) for (var x = Math.floor(cx - r); x <= cx + r; x++) {
      if (x < 0 || y < 0 || x >= W || y >= H) continue;
      var dx = (x + 0.5 - cx) / r, dy = (y + 0.5 - cy) / r, d = dx * dx + dy * dy, wob = vnoise(x / 2.2, y / 2.2, n) * 0.5;
      if (d < 0.55 + wob) m[y * W + x] = 1;
    }
  }
  return m;
};
function sunShadow(sc, X, Y, Z, nx, ny, nz, S) {
  if (nx * S[0] + ny * S[1] + nz * S[2] <= 0.02) return 1;
  var x = X + nx * 0.7, y = Y + ny * 0.7, z = Z + nz * 0.7 + 0.15;
  var m = Math.max(Math.abs(S[0]), Math.abs(S[1])), dx = S[0] / m, dy = S[1] / m, dz = S[2] / m;
  var hm = sc.hmap, W = sc.W, H = sc.H, top = sc.hmax;
  for (var k = 0; k < 500; k++) {
    x += dx; y += dy; z += dz; if (z > top) return 0;
    var xi = x | 0, yi = y | 0; if (xi < 0 || yi < 0 || xi >= W || yi >= H) return 0;
    if (hm[yi * W + xi] > z) return 1;
  }
  return 0;
}
// How bright each kind of light is right now.
function eI(kind, key, t, L) {
  switch (kind) {
    // a window is on or off by the hour; now and then one in a hundred switches for a while
    case 1: var lit = key < L.win, tog = hh((key * 1e6) | 0, Math.floor(t / 45 + key * 13), 3) < 0.012; return (lit !== tog) ? L.winI : 0;
    // about one sign in thirty has a bad spell now and then, and stutters through it
    case 2: var f = L.neon, k2 = (key * 1e6) | 0; if (key > 0.967 && hh(k2, Math.floor(t / 9), 7) < 0.3 && hh(k2, Math.floor(t * 6), 5) < 0.3) f *= 0.15; return f;
    case 3: return L.lamp;
    case 4: return L.neon * (0.92 + 0.08 * hh((key * 1e6) | 0, Math.floor(t), 2));
    case 5: return 0.7 + 0.3 * hh((key * 1e6) | 0, Math.floor(t * 9), 9);
    case 6: return L.lamp > 0.1 ? 1 : 0;
    case 7: return L.shop;
    case 8: return ((Math.floor(t * 2.5) + (key > 0.5 ? 1 : 0)) & 1) ? 1 : 0.08;
    case 9: return ((t + key * 3) % 3) < 0.4 ? 1 : 0.05; // aviation lights, each on its own beat
    case 10: return L.neon > 0 ? (hh((key * 1e6) | 0, Math.floor(t * 10), 4) < 0.35 ? 0.9 : 0.05) : 0; // broken neon
    case 11: return 1; // signal / always-on
    case 12: return L.neon * 0.75; // facade uplights
    case 13: return L.neon * 0.42; // pool lights
  }
  return 0;
}
Renderer.prototype.frame = function (t, out) {
  var R = this.R, sc = this.sc, L = this.L, w = this.w, h = this.h, N = R.N, col = this.col, E = this.E, G = this.G;
  // clouds drift over the city by day
  var cl = L.sunI > 0.5 && this.clouds !== false, CS = 2, cw = Math.ceil(sc.W / CS) + 2, chh = Math.ceil(sc.H / CS) + 2, cm = null;
  if (cl) { cm = new Float32Array(cw * chh); for (var cy = 0; cy < chh; cy++) for (var cx = 0; cx < cw; cx++) { var nv = vnoise((cx * CS + t * 5) / 80, (cy * CS - t * 2.5) / 80, 11) * 0.8 + vnoise((cx * CS) / 23, (cy * CS + t) / 23, 12) * 0.2; cm[cy * cw + cx] = nv > 0.66 ? 0.8 : nv > 0.62 ? 0.9 : 1; } }
  for (var i = 0; i < N; i++) {
    var j = i * 3, k = 1;
    if (cl) { var X = R.wx[i], Y = R.wy[i]; if (X >= 0 && Y >= 0) { var cxx = (X / CS) | 0, cyy = (Y / CS) | 0; if (cxx < cw && cyy < chh) k = cm[cyy * cw + cxx]; } }
    col[j] = this.base[j] + this.sunv[j] * k; col[j + 1] = this.base[j + 1] + this.sunv[j + 1] * k; col[j + 2] = this.base[j + 2] + this.sunv[j + 2] * k;
  }
  // lights
  E.fill(0); G.fill(0);
  var em = this.em;
  for (var n = 0; n < em.length; n++) {
    var p = em[n], f = eI(R.ek[p], R.key[p], t, L); if (f <= 0.01) continue;
    var q = p * 3, er = R.emi[q] * f, eg = R.emi[q + 1] * f, eb = R.emi[q + 2] * f; E[q] = er; E[q + 1] = eg; E[q + 2] = eb;
    this.halo(p, er, eg, eb, R.ek[p]);
  }
  // moving things: cars, boats, walkers, palms
  this.dyn.length = 0; this.dz.set(R.s);
  this.drawDynamic(t);
  for (var n2 = 0; n2 < this.dyn.length; n2++) {
    var d = this.dyn[n2], p2 = d[0], q2 = p2 * 3; col[q2] = d[1]; col[q2 + 1] = d[2]; col[q2 + 2] = d[3];
    if (d[4] > 0) { E[q2] = d[5]; E[q2 + 1] = d[6]; E[q2 + 2] = d[7]; this.halo(p2, d[5], d[6], d[7], d[4]); } else { E[q2] = E[q2 + 1] = E[q2 + 2] = 0; }
  }
  // water: shimmer and reflections of what stands on the shore
  var wa = this.wa, mir = this.mir, md = this.md, wob = Math.floor(t * 5);
  for (var n3 = 0; n3 < wa.length; n3++) {
    var p3 = wa[n3]; if (this.dz[p3] > R.s[p3] + 0.01) continue;
    var q3 = p3 * 3, X3 = R.wx[p3] | 0, Y3 = R.wy[p3] | 0, px3 = p3 % w, py3 = (p3 / w) | 0;
    var sp = hh(X3 >> 1, Y3, Math.floor(t * 1.6 + hh(X3, Y3, 1) * 8));
    if (sp > 0.986) { var gl = L.sunI > 0.5 ? 70 : 28 * L.lamp; col[q3] += gl; col[q3 + 1] += gl; col[q3 + 2] += gl; }
    var src = mir[n3];
    if (src >= 0) {
      var dist = md[n3], fall = Math.max(0, 1 - dist / 64), sx = (src % w) + Math.round(Math.sin(py3 * 0.9 + t * 2.3) * 1.2);
      if (sx >= 0 && sx < w) {
        var s3 = ((src / w) | 0) * w + sx, qs = s3 * 3, dash = ((py3 + wob) % 3 === 0) ? 0.35 : 1;
        var rf = fall * dash, rb = L.refl * fall;
        col[q3] += (E[qs] * 0.7 + G[qs] * 0.4) * rf + col[qs] * rb; col[q3 + 1] += (E[qs + 1] * 0.7 + G[qs + 1] * 0.4) * rf + col[qs + 1] * rb; col[q3 + 2] += (E[qs + 2] * 0.7 + G[qs + 2] * 0.4) * rf + col[qs + 2] * rb;
      }
    }
  }
  // gameplay rings on the ground (an overlay, never part of the art)
  if (this.cues) for (var rr = 0; rr < this.rings.length; rr++) {
    var rg = this.rings[rr], pc = rg.b.place.color || P.mint, crawl = Math.floor(t * 6);
    for (var m = 0; m < rg.px.length; m += 2) { var pi = rg.px[m]; if (this.dz[pi] > R.s[pi] + 0.01) continue; if (((rg.px[m + 1] + crawl) & 3) === 3) continue; var qi = pi * 3, a2 = 0.75; col[qi] = col[qi] * (1 - a2) + pc[0] * a2; col[qi + 1] = col[qi + 1] * (1 - a2) + pc[1] * a2; col[qi + 2] = col[qi + 2] * (1 - a2) + pc[2] * a2; }
  }
  // compose
  var foc = this.focus, dim = foc ? 0.55 : 1;
  for (var i2 = 0; i2 < N; i2++) {
    var j2 = i2 * 3, r = col[j2] + E[j2] + G[j2], g = col[j2 + 1] + E[j2 + 1] + G[j2 + 1], b = col[j2 + 2] + E[j2 + 2] + G[j2 + 2];
    if (foc && R.oid[i2] !== foc) { r *= dim; g *= dim; b = b * dim + 6; }
    var o4 = i2 * 4; out[o4] = r > 255 ? 255 : r; out[o4 + 1] = g > 255 ? 255 : g; out[o4 + 2] = b > 255 ? 255 : b; out[o4 + 3] = 255;
  }
  if (foc) this.rim(out, foc);
  this.overlays(t, out);
};
Renderer.prototype.halo = function (p, er, eg, eb, kind) {
  if (kind === 12) return;
  var w = this.w, h = this.h, G = this.G, px = p % w, py = (p / w) | 0, soft = kind === 1 || kind === 7 || kind === 13, s1 = soft ? 0.2 : 0.34, s2 = soft ? 0 : 0.12;
  for (var dy = -2; dy <= 2; dy++) for (var dx = -2; dx <= 2; dx++) {
    var d = Math.abs(dx) + Math.abs(dy); if (d === 0 || d > 2) continue;
    var x = px + dx, y = py + dy; if (x < 0 || y < 0 || x >= w || y >= h) continue;
    var f = d === 1 ? s1 : s2; if (!f) continue; var q = (y * w + x) * 3;
    if (G[q] < er * f) G[q] = er * f; if (G[q + 1] < eg * f) G[q + 1] = eg * f; if (G[q + 2] < eb * f) G[q + 2] = eb * f;
  }
};
Renderer.prototype.rim = function (out, foc) {
  var R = this.R, w = this.w, h = this.h;
  for (var y = 1; y < h - 1; y++) for (var x = 1; x < w - 1; x++) {
    var i = y * w + x; if (R.oid[i] === foc) continue;
    if (R.oid[i - 1] === foc || R.oid[i + 1] === foc || R.oid[i - w] === foc || R.oid[i + w] === foc) { var o = i * 4; out[o] = 255; out[o + 1] = 236; out[o + 2] = 150; }
  }
};
// Light one pixel of a moving thing exactly like the static scene.
Renderer.prototype.litPixel = function (i, X, Y, Z, nx, ny, nz, o, t) {
  var L = this.L, sc = this.sc, xi = X | 0, yi = Y | 0, inb = xi >= 0 && yi >= 0 && xi < sc.W && yi < sc.H, ci = yi * sc.W + xi;
  var amb = L.ambI * (0.7 + 0.3 * nz), moon = L.moon * Math.max(0, nx * L.M[0] + ny * L.M[1] + nz * L.M[2]), lamp = 0, shop = 0;
  if (inb && Z < 16) { var hat = Math.max(0, 1 - Z / 16); lamp = band(sc.lampMap[ci]) * L.lamp * hat; shop = band(sc.shopMap[ci]) * L.shop * hat; }
  var ndl = 0; if (L.sunI > 0) ndl = Math.max(0, nx * L.S[0] + ny * L.S[1] + nz * L.S[2]) * (1 - sunShadow(sc, X, Y, Z, nx, ny, nz, L.S)) * L.sunI;
  var al = [o.r, o.g, o.b], rgb = [0, 0, 0];
  for (var c = 0; c < 3; c++) rgb[c] = al[c] * (L.amb[c] / 255 * amb + L.moonC[c] / 255 * moon + L.lampC[c] / 255 * lamp + L.shopC[c] / 255 * shop + L.sun[c] / 255 * ndl);
  var f = o.ek ? eI(o.ek, o.key, t, L) : 0;
  this.dyn.push([i, rgb[0], rgb[1], rgb[2], f > 0.01 ? o.ek : 0, o.er * f, o.eg * f, o.eb * f]);
};
Raster.prototype.dynWrite = function (i, s, X, Y, Z, nx, ny, nz, o, oid) { this.rend.litPixel(i, X, Y, Z, nx, ny, nz, o, this.rend.t); };
Renderer.prototype.drawDynamic = function (t) {
  var sc = this.sc, R = this.R; R.rend = this; this.t = t;
  var parts = [], sprites = [];
  dynamicThings(sc, t, this.L, parts, sprites);
  // back to front so nearer movers win
  for (var n = 0; n < parts.length; n++) R.part(parts[n], this.dz);
  for (var m = 0; m < sprites.length; m++) { var s = sprites[m]; R.sprite(s.sp, s.X, s.Y, s.Z || 0, s.oid || 0, s.key || 0, this.dz); }
  // later writes to the same pixel replace earlier ones
  var seen = {};
  for (var k = this.dyn.length - 1; k >= 0; k--) { var d = this.dyn[k]; if (seen[d[0]]) { this.dyn[k] = this.dyn[this.dyn.length - 1]; this.dyn.pop(); } else seen[d[0]] = 1; }
};
Renderer.prototype.overlays = function (t, out) {
  var sc = this.sc, L = this.L, w = this.w, h = this.h, self = this;
  function put(x, y, c, a) { x = Math.round(x); y = Math.round(y); if (x < 0 || y < 0 || x >= w || y >= h) return; var o = (y * w + x) * 4; a = a === undefined ? 1 : a; out[o] = out[o] * (1 - a) + c[0] * a; out[o + 1] = out[o + 1] * (1 - a) + c[1] * a; out[o + 2] = out[o + 2] * (1 - a) + c[2] * a; }
  // smoke rising from wrecked buildings: chunky two-tone puffs drifting with the wind
  for (var n = 0; n < sc.smokes.length; n++) {
    var sm = sc.smokes[n], base = sc.screen(sm.X, sm.Y, sm.Z), bx = base[0] - this.R.vx, by = base[1] - this.R.vy, day = L.sunI > 0.3, np = sm.light ? 6 : 11;
    for (var k = np - 1; k >= 0; k--) {
      var life = ((t * 0.16 + k / np + sm.seed) % 1), rad = Math.round((sm.light ? 2 : 3) + life * (sm.light ? 4 : 8)), x0 = Math.round(bx + Math.sin(life * 4 + k * 1.7) * 3 + life * 34), y0 = Math.round(by - life * (sm.light ? 50 : 92));
      var c0 = day ? mix([96, 92, 100], [178, 174, 178], life) : mix([58, 50, 66], [36, 38, 56], life), hi = day ? mix(c0, [226, 224, 226], 0.45) : mix(c0, [255, 140, 70], 0.35 * (1 - life)), lo = mul(c0, 0.78);
      if (life > 0.86) continue;
      for (var yy = -rad; yy <= rad; yy++) for (var xx = -rad; xx <= rad; xx++) {
        var dd = xx * xx + yy * yy; if (dd > rad * rad) continue;
        if (life > 0.6 && ((x0 + xx + y0 + yy) & 1)) continue;
        put(x0 + xx, y0 + yy, (yy < -rad * 0.3 && xx < rad * 0.3) ? (day ? hi : c0) : ((yy > rad * 0.35 || xx > rad * 0.5) ? (day ? lo : hi) : c0), 0.92);
      }
    }
  }
  // gulls by day
  if (L.sunI > 0.5) for (var g = 0; g < sc.birds; g++) {
    var gx = ((t * (9 + g * 2) + g * 97) % (w + 40)) - 20, gy = 24 + g * 17 + Math.sin(t * 1.5 + g) * 4, fl = Math.floor(t * 4 + g) & 1;
    var gc = [244, 244, 240]; put(gx, gy, gc); put(gx - 1, gy - fl, gc); put(gx + 1, gy - fl, gc); put(gx - 2, gy - fl * 2 + 1, gc); put(gx + 2, gy - fl * 2 + 1, gc);
  }
  if (!this.cues) return;
  // pins float over gameplay places and bob gently
  for (var b = 0; b < sc.blds.length; b++) {
    var bd = sc.blds[b]; if (!bd.place) continue;
    var cx = (bd.x0 + bd.x1) / 2, cy = (bd.y0 + bd.y1) / 2, sp = sc.screen(cx, cy, bd.top + 16), px = sp[0] - this.R.vx, py = sp[1] - this.R.vy + Math.round(Math.sin(t * 2.2 + b) * 1.2);
    drawPin(put, px, py, bd.place, t);
  }
};
function drawPin(put, x, y, place, t) {
  var c = place.color || P.mint, ink = [32, 22, 50];
  for (var yy = -8; yy <= 8; yy++) for (var xx = -8; xx <= 8; xx++) { var d = xx * xx + yy * yy; if (d <= 49) put(x + xx, y + yy, d > 36 ? ink : (yy < -3 && xx < 0 ? mix(c, [255, 255, 255], 0.35) : c)); }
  for (var k = 0; k < 5; k++) { put(x - 1 + 0, y + 7 + k, ink); put(x, y + 7 + k, ink); put(x + 1, y + 7 + k, ink); }
  put(x, y + 8, c); put(x, y + 9, c); put(x, y + 10, c);
  var gl = place.glyph || '$';
  for (var j = 0; j < 5; j++) for (var i = 0; i < 3; i++) if ((FONT[gl] || FONT['$'])[j * 3 + i] === '1') put(x - 1 + i, y - 2 + j, ink);
}
