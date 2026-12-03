/*
 * UFO Gaming Studios — launch intro (canvas animation).
 *
 * Storyboard (seconds):
 *   0.0  Space. The saucer arcs over a planet, leaving a green trail.
 *   1.0  Close-up: it rushes the camera through purple speed streaks.
 *   2.0  Night landscape. It drops in over the UFO letters and fires its tractor beam.
 *   3.0  The letters lift off, ringed in green energy.
 *   3.9  Two jets flank it and open fire with blue lasers.
 *   5.3  The beam dies. The saucer flees, trailing smoke; the jets give chase.
 *   5.7  The letters crash down in dust and debris. The O lands slanted.
 *   6.5  The camera pushes in on the logo, which holds and then fades.
 *
 * When it ends it:
 *   - dispatches a "ufo-intro-done" event on window
 *   - posts { type: "ufo-intro-done" } to the parent window (when in an iframe)
 *   - navigates to ?next=<same-site path> if given (e.g. index.html?next=game.html)
 * With no ?next, a Replay button appears. Any key, click or tap skips to the logo.
 */
(function () {
  "use strict";

  // ---------- Timeline ----------
  var CUT_CLOSE = 1.0;
  var CUT_GROUND = 2.0;
  var BEAM_ON = 2.45;
  var LIFT_AT = 2.95;
  var JETS_IN = 3.9;
  var FIRE_ON = 4.6;
  var FIRE_OFF = 5.3;
  var HITS = [4.66, 4.9, 5.14];
  var DROP_AT = 5.34;
  var FLEE_AT = 5.45;
  var FLEE_END = 7.0;
  var ZOOM_AT = 6.5;
  var FINAL_T = 8.3; // the settled logo; skipping jumps here
  var FADE_AT = 10.4;
  var FADE_MS = 800;

  // ---------- Scene constants (scene units; origin = screen centre) ----------
  var GROUND = 200;
  var LETTER_SIZE = 215;
  var HOVER_Y = -235;
  var O_TILT = 0.24; // radians (~14°), the O's final lean
  var GRAVITY = 2600;
  var GREEN = "93,255,46";
  var SUB = "GAMING STUDIOS";
  var FONT = '"Russo One", "Orbitron", ui-sans-serif, sans-serif';

  // Per-letter float pose while in the beam: height, tilt.
  var FLOAT = [
    { h: 120, r: -0.24 },
    { h: 172, r: 0.1 },
    { h: 138, r: 0.3 },
  ];

  var JETS = [
    {
      from: [-1050, 30], hold: [-420, -100],
      exit: [[-390, -112], [-130, -235], [250, -420], [900, -540]],
    },
    {
      from: [1050, 50], hold: [410, -90],
      exit: [[382, -102], [120, -225], [-260, -390], [-900, -500]],
    },
  ];

  // ---------- Setup ----------
  var root = document.documentElement;
  var canvas = document.getElementById("scene");
  var ctx = canvas.getContext("2d");
  var replayBtn = document.getElementById("replay");
  var params = new URLSearchParams(location.search);
  var next = safeNext(params.get("next"));
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  var W = 0, H = 0, dpr = 1, s = 1, cx = 0, cy = 0;
  var stars = [], nebula = [], streaks = [], clouds = [];
  var ridgeFar = [], ridgeNear = [], spires = [], rocks = [], mist = [];
  var letters = []; // { w, x, sprite }
  var sub = null;
  var soft = {};
  var particles = [];
  var events = [];
  var shake = 0;
  var flash = 0;

  var playing = false;
  var finished = false;
  var t0 = 0;
  var t = 0;
  var lastNow = 0;
  var fadeTimer = null;
  var audio = null;

  function safeNext(value) {
    if (!value) return null;
    try {
      var url = new URL(value, location.href);
      return url.origin === location.origin ? url.href : null;
    } catch (e) {
      return null;
    }
  }

  // ---------- Math helpers ----------
  function clamp(v, a, b) { return v < a ? a : v > b ? b : v; }
  function lerp(a, b, u) { return a + (b - a) * u; }
  function rand(a, b) { return a + Math.random() * (b - a); }
  function easeInOutCubic(u) { return u < 0.5 ? 4 * u * u * u : 1 - Math.pow(-2 * u + 2, 3) / 2; }
  function easeInCubic(u) { return u * u * u; }
  function easeOutCubic(u) { return 1 - Math.pow(1 - u, 3); }
  function easeInOutSine(u) { return -(Math.cos(Math.PI * u) - 1) / 2; }
  function easeOutBack(u) { var c = 1.4; return 1 + (c + 1) * Math.pow(u - 1, 3) + c * Math.pow(u - 1, 2); }
  function bez(p, u) {
    var a = 1 - u;
    return [
      a * a * a * p[0][0] + 3 * a * a * u * p[1][0] + 3 * a * u * u * p[2][0] + u * u * u * p[3][0],
      a * a * a * p[0][1] + 3 * a * a * u * p[1][1] + 3 * a * u * u * p[2][1] + u * u * u * p[3][1],
    ];
  }
  // Small seeded generator so the landscape and cracks look the same every run.
  function seeded(a) {
    return function () {
      a |= 0;
      a = (a + 0x6d2b79f5) | 0;
      var x = Math.imul(a ^ (a >>> 15), 1 | a);
      x = (x + Math.imul(x ^ (x >>> 7), 61 | x)) ^ x;
      return ((x ^ (x >>> 14)) >>> 0) / 4294967296;
    };
  }

  // ---------- Sprites ----------
  function softSprite(rgb) {
    var c = document.createElement("canvas");
    c.width = c.height = 64;
    var g = c.getContext("2d");
    var r = g.createRadialGradient(32, 32, 0, 32, 32, 32);
    r.addColorStop(0, "rgba(" + rgb + ",1)");
    r.addColorStop(0.45, "rgba(" + rgb + ",0.5)");
    r.addColorStop(1, "rgba(" + rgb + ",0)");
    g.fillStyle = r;
    g.fillRect(0, 0, 64, 64);
    return c;
  }

  function blob(name, x, y, w, h, alpha) {
    ctx.globalAlpha = alpha;
    ctx.drawImage(soft[name], x - w / 2, y - h / 2, w, h);
    ctx.globalAlpha = 1;
  }

  function measure(font, text) {
    ctx.save();
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.font = font;
    var m = ctx.measureText(text);
    ctx.restore();
    return m;
  }

  // Chunky extruded stone-metal text with a baked green-lit variant.
  function buildText(text, size, opts) {
    var k = s * dpr * 1.25; // device pixels per scene unit (extra for the final push-in)
    var font = size * k + "px " + FONT;
    var chars = text.split("");
    var track = (opts.track || 0) * k;
    var widths = chars.map(function (ch) { return measure(font, ch).width; });
    var w = widths.reduce(function (a, b) { return a + b; }, 0) + track * (chars.length - 1);
    var asc = measure(font, text).actualBoundingBoxAscent || size * k * 0.72;
    var depth = opts.depth;
    var dx = 0.45 * k, dy = 0.8 * k;
    var pad = 46 * k;
    var cw = Math.ceil(w + depth * dx + pad * 2);
    var ch = Math.ceil(asc + depth * dy + pad * 2);
    var bx = pad, by = pad + asc;

    function canvasOf() {
      var c = document.createElement("canvas");
      c.width = cw;
      c.height = ch;
      var g = c.getContext("2d");
      g.font = font;
      g.textBaseline = "alphabetic";
      g.lineJoin = "round";
      return c;
    }
    function each(fn) {
      var x = 0;
      for (var i = 0; i < chars.length; i++) {
        fn(chars[i], x);
        x += widths[i] + track;
      }
    }

    // Face: brushed stone gradient, bevel, cracks and grit.
    var faceC = canvasOf();
    var f = faceC.getContext("2d");
    var grad = f.createLinearGradient(0, pad, 0, by);
    grad.addColorStop(0, "#f4f6f7");
    grad.addColorStop(0.5, "#bcc2c8");
    grad.addColorStop(1, "#767d86");
    f.fillStyle = grad;
    each(function (c, x) { f.fillText(c, bx + x, by); });
    f.globalCompositeOperation = "source-atop";
    var bevel = f.createLinearGradient(0, pad, 0, by);
    bevel.addColorStop(0, "rgba(255,255,255,0.95)");
    bevel.addColorStop(0.5, "rgba(255,255,255,0.15)");
    bevel.addColorStop(1, "rgba(30,34,40,0.85)");
    f.strokeStyle = bevel;
    f.lineWidth = (opts.bevel || 7) * k;
    each(function (c, x) { f.strokeText(c, bx + x, by); });

    var rng = seeded(opts.seed || 1);
    var cracks = Math.round((opts.cracks || 0) * (w / k) / 100);
    for (var n = 0; n < cracks; n++) {
      var px = bx + rng() * w, py = pad + rng() * asc;
      var ang = rng() * Math.PI * 2;
      var pts = [[px, py]];
      var segs = 4 + Math.floor(rng() * 6);
      for (var j = 0; j < segs; j++) {
        ang += (rng() - 0.5) * 1.4;
        px += Math.cos(ang) * (6 + rng() * 14) * k;
        py += Math.sin(ang) * (6 + rng() * 14) * k;
        pts.push([px, py]);
      }
      [["rgba(255,255,255,0.3)", 1.2, 1.1], ["rgba(28,32,38,0.8)", 0, 1.5]].forEach(function (pass) {
        f.strokeStyle = pass[0];
        f.lineWidth = pass[2] * k;
        f.beginPath();
        pts.forEach(function (p, i) {
          if (i) f.lineTo(p[0] + pass[1] * k, p[1] + pass[1] * k);
          else f.moveTo(p[0] + pass[1] * k, p[1] + pass[1] * k);
        });
        f.stroke();
      });
    }
    for (var q = 0; q < (w / k) * 1.5; q++) {
      f.fillStyle = rng() < 0.5 ? "rgba(0,0,0,0.1)" : "rgba(255,255,255,0.12)";
      f.fillRect(bx + rng() * w, pad + rng() * asc, (1 + rng() * 2) * k, (1 + rng() * 2) * k);
    }

    // Base: extruded sides, then the face.
    var base = canvasOf();
    var g = base.getContext("2d");
    for (var i = depth; i >= 1; i--) {
      var u = i / depth;
      g.fillStyle = "rgb(" + Math.round(lerp(92, 22, u)) + "," + Math.round(lerp(98, 26, u)) + "," + Math.round(lerp(108, 32, u)) + ")";
      (function (off) { each(function (c, x) { g.fillText(c, bx + x + off * dx, by + off * dy); }); })(i);
    }
    g.drawImage(faceC, 0, 0);

    // Green-lit: neon halo behind, green wash over the base.
    var glow = canvasOf();
    var h = glow.getContext("2d");
    h.shadowColor = "rgba(" + GREEN + ",0.95)";
    h.shadowBlur = 20 * k;
    h.fillStyle = "rgba(" + GREEN + ",1)";
    for (var pass = 0; pass < 2; pass++) {
      each(function (c, x) { h.fillText(c, bx + x + depth * dx * 0.6, by + depth * dy * 0.6); });
    }
    h.shadowColor = "transparent";
    h.shadowBlur = 0;
    var tinted = canvasOf();
    var tg = tinted.getContext("2d");
    tg.drawImage(base, 0, 0);
    tg.globalCompositeOperation = "source-atop";
    var wash = tg.createLinearGradient(0, pad, 0, by + depth * dy);
    wash.addColorStop(0, "rgba(" + GREEN + ",0.08)");
    wash.addColorStop(0.6, "rgba(" + GREEN + ",0.22)");
    wash.addColorStop(1, "rgba(" + GREEN + ",0.75)");
    tg.fillStyle = wash;
    tg.fillRect(0, 0, cw, ch);
    h.drawImage(tinted, 0, 0);

    return {
      base: base, glow: glow, k: k,
      ax: bx + w / 2, ay: by + depth * dy, // anchor: bottom-centre
      w: w / k, h: asc / k,
    };
  }

  function drawSprite(sp, glow) {
    var k = sp.k;
    var x = -sp.ax / k, y = -sp.ay / k, w = sp.base.width / k, h = sp.base.height / k;
    ctx.drawImage(sp.base, x, y, w, h);
    if (glow > 0.01) {
      ctx.globalAlpha = Math.min(1, glow);
      ctx.drawImage(sp.glow, x, y, w, h);
      ctx.globalAlpha = 1;
    }
  }

  // ---------- Layout ----------
  function resize() {
    W = innerWidth;
    H = innerHeight;
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.floor(W * dpr);
    canvas.height = Math.floor(H * dpr);
    s = Math.min(W / 1100, H / 720);
    cx = W / 2;
    cy = H / 2;

    if (!soft.green) {
      soft.green = softSprite(GREEN);
      soft.white = softSprite("255,255,255");
      soft.blue = softSprite("90,170,255");
      soft.orange = softSprite("255,170,70");
      soft.smoke = softSprite("34,30,36");
      soft.dust = softSprite("186,170,128");
      soft.mist = softSprite("150,160,255");
      soft.purple = softSprite("130,60,230");
      soft.magenta = softSprite("200,70,220");
      soft.deep = softSprite("50,80,240");
    }

    var rng = seeded(7);
    stars = [];
    var count = Math.round((W * H) / 1800);
    for (var i = 0; i < count; i++) {
      stars.push({ x: rng(), y: rng(), z: rng() * 0.9 + 0.1, tw: rng() * 6.28 });
    }
    nebula = [];
    var kinds = ["purple", "magenta", "deep"];
    for (var n = 0; n < 16; n++) {
      nebula.push({ x: rng(), y: rng() * 0.8, r: 0.12 + rng() * 0.3, kind: kinds[n % 3], a: 0.1 + rng() * 0.2 });
    }
    streaks = [];
    for (var q = 0; q < 110; q++) {
      streaks.push({ a: rng() * 6.283, phase: rng(), speed: 0.9 + rng() * 1.6, len: 0.08 + rng() * 0.2, w: 1 + rng() * 3, blue: rng() < 0.35 });
    }
    clouds = [];
    for (var c = 0; c < 26; c++) clouds.push({ a: -0.45 + rng() * 0.9, d: rng() * 0.09, w: 0.08 + rng() * 0.16, h: 0.01 + rng() * 0.025, o: 0.1 + rng() * 0.2 });

    // Landscape.
    var half = W / 2 / s + 120;
    ridgeFar = ridge(seeded(11), half, GROUND - 60, 120, 0.0045);
    ridgeNear = ridge(seeded(23), half, GROUND - 14, 70, 0.007);
    var sr = seeded(5);
    spires = [
      spire(sr, -690, 200, 210), spire(sr, -580, 170, 380), spire(sr, -470, 120, 240),
      spire(sr, 440, 110, 150), spire(sr, 540, 150, 300), spire(sr, 650, 190, 230),
    ];
    rocks = [];
    var rr = seeded(31);
    for (var r = 0; r < 14; r++) {
      var side = r % 2 ? 1 : -1;
      rocks.push({ x: side * (360 + rr() * (half - 300)), y: GROUND + 40 + rr() * 150, w: 50 + rr() * 110, h: 22 + rr() * 46, seed: rr() });
    }
    mist = [];
    var mr = seeded(41);
    for (var m = 0; m < 12; m++) {
      mist.push({ x: (mr() * 2 - 1) * half, y: GROUND - 8 - mr() * 70, w: 380 + mr() * 420, h: 60 + mr() * 90, v: (mr() - 0.5) * 22, a: 0.1 + mr() * 0.12 });
    }

    buildLetters();
  }

  function ridge(rng, half, baseY, amp, freq) {
    var p1 = rng() * 6, p2 = rng() * 6;
    var pts = [];
    for (var x = -half; x <= half + 30; x += 30) {
      var peak = (1 - Math.abs(Math.sin(x * freq + p1))) * 0.65 + (1 - Math.abs(Math.sin(x * freq * 2.7 + p2))) * 0.35;
      pts.push([x, baseY - amp * peak - rng() * amp * 0.12]);
    }
    return pts;
  }

  function spire(rng, bx, bw, hh) {
    var left = [], right = [];
    var steps = 9;
    for (var i = 0; i <= steps; i++) {
      var u = i / steps;
      // Stepped ledges: the width shrinks in jumps rather than smoothly.
      var ledge = 1 - Math.floor(u * 4.99) / 5 * 0.72 - u * 0.2;
      var halfW = (bw / 2) * Math.max(ledge, 0.06);
      var y = GROUND + 4 - hh * u;
      left.push([bx - halfW + (rng() - 0.5) * 22, y + (rng() - 0.5) * 14]);
      right.push([bx + halfW + (rng() - 0.5) * 22, y + (rng() - 0.5) * 14]);
    }
    return { left: left, right: right.reverse(), top: GROUND - hh };
  }

  function buildLetters() {
    letters = [];
    var gap = 22;
    var total = 0;
    ["U", "F", "O"].forEach(function (ch, i) {
      var sp = buildText(ch, LETTER_SIZE, { depth: 26, cracks: 4.5, seed: 100 + i * 17, bevel: 8 });
      letters.push({ w: sp.w, sprite: sp, x: 0 });
      total += sp.w;
    });
    total += gap * 2;
    var x = -total / 2;
    letters.forEach(function (L) {
      L.x = x + L.w / 2;
      x += L.w + gap;
    });

    // Size "GAMING STUDIOS" to sit just wider than the letters.
    var probe = measure("100px " + FONT, SUB).width + 6 * (SUB.length - 1);
    var size = clamp((total * 1.08 * 100) / probe, 30, 80);
    sub = buildText(SUB, size, { depth: 9, cracks: 0.6, seed: 900, track: size * 0.06, bevel: 4 });
  }

  // ---------- Scene state (pure functions of time) ----------
  function beamLevel(tt) {
    if (tt < BEAM_ON) return 0;
    if (tt < BEAM_ON + 0.25) return easeOutCubic((tt - BEAM_ON) / 0.25);
    if (tt < HITS[2]) return 1;
    if (tt < FIRE_OFF) return Math.sin(tt * 190) > 0 ? 0.8 : 0.1; // sputtering
    return 0;
  }

  // Final green glow once the dust settles.
  function finalGlow(tt) { return easeInOutSine(clamp((tt - ZOOM_AT) / 1.3, 0, 1)); }

  var SPACE_PATH = [[-760, -250], [-180, -430], [420, -300], [150, -20]];
  var FLEE_PATH = [[0, HOVER_Y], [-70, -300], [210, -390], [430, -305]];

  function ufoState(tt) {
    var st = { x: 0, y: HOVER_Y, sc: 1, rot: 0, vis: true, dmg: false };
    if (tt < CUT_CLOSE) {
      var e0 = easeOutCubic(tt / CUT_CLOSE) * 0.9 + (tt / CUT_CLOSE) * 0.1;
      var p = bez(SPACE_PATH, e0);
      st.x = p[0];
      st.y = p[1];
      st.sc = 0.3 + 0.75 * e0;
      st.rot = 0.3 - 0.12 * e0;
      return st;
    }
    if (tt < CUT_GROUND) {
      var u1 = tt - CUT_CLOSE;
      st.x = Math.sin(u1 * 7) * 8;
      st.y = -25 + u1 * 40;
      st.sc = 1.25 + 2.3 * easeInCubic(u1);
      st.rot = 0.06 + Math.sin(u1 * 9) * 0.03;
      return st;
    }

    st.dmg = tt >= HITS[0];
    var arrive = clamp((tt - CUT_GROUND) / 0.55, 0, 1);
    var h = tt - CUT_GROUND;
    st.y = lerp(-640, HOVER_Y, easeOutBack(arrive)) + Math.sin(h * 3) * 5 * arrive;
    st.rot = Math.sin(h * 2) * 0.025;

    HITS.forEach(function (it, i) {
      if (tt > it) {
        var d = tt - it;
        var dir = i === 1 ? -1 : 1;
        st.x += dir * Math.exp(-d * 5) * Math.sin(d * 40) * 14;
        st.rot += dir * Math.exp(-d * 4) * Math.sin(d * 25) * 0.14;
      }
    });

    if (tt > FLEE_AT) {
      var u = clamp((tt - FLEE_AT) / (FLEE_END - FLEE_AT), 0, 1);
      var e = easeInOutCubic(u);
      var f = bez(FLEE_PATH, e);
      st.x += f[0];
      st.y = f[1];
      st.sc = lerp(1, 0.045, easeOutCubic(u) * 0.55 + e * 0.45);
      st.rot += Math.sin(u * 26) * 0.2 * (1 - u) + 0.3 * e;
      st.vis = u < 1;
    }
    return st;
  }

  function liftStart(i) { return LIFT_AT + i * 0.15; }
  function dropTime(i) { return DROP_AT + i * 0.07; }

  function lift(i, tt) {
    var L = letters[i];
    var dt = tt - liftStart(i);
    var e = easeInOutSine(clamp(dt / 1.0, 0, 1));
    return {
      h: e * FLOAT[i].h + Math.sin(dt * 3.4 + i * 2) * 7 * e,
      r: e * FLOAT[i].r + Math.sin(dt * 2.2 + i * 1.7) * 0.07 * e,
      x: L.x * (1 + 0.1 * e), // the letters drift apart as they float
      e: e,
    };
  }

  function fallTime(i) { return Math.sqrt((2 * Math.max(lift(i, dropTime(i)).h, 1)) / GRAVITY); }
  function landTime(i) { return dropTime(i) + fallTime(i); }

  function letterState(i, tt) {
    var L = letters[i];
    var isO = i === 2;
    var st = { x: L.x, h: 0, r: 0, sx: 1, sy: 1, glow: 0 };
    var dropT = dropTime(i);

    if (tt < dropT) {
      var a = lift(i, tt);
      st.x = a.x;
      st.h = a.h;
      st.r = a.r;
      st.glow = beamLevel(tt) * (0.55 + 0.45 * a.e);
    } else {
      var a0 = lift(i, dropT);
      var ft = fallTime(i);
      var d = tt - dropT;
      var targetX = L.x + (isO ? 12 : 0);
      var targetR = isO ? O_TILT : 0;
      var overR = isO ? O_TILT * 1.7 : a0.r * 0.4; // the O tumbles past its final angle
      if (d < ft) {
        var p = d / ft;
        st.h = a0.h - 0.5 * GRAVITY * d * d;
        st.x = lerp(a0.x, targetX, p);
        st.r = lerp(a0.r, overR, p * p);
        st.glow = 0.35 * (1 - p) + 0.12;
      } else {
        var dl = d - ft;
        st.x = targetX;
        st.r = targetR + (overR - targetR) * Math.exp(-dl * 6) * Math.cos(dl * 14);
        st.h = dl < 0.24 ? Math.sin((dl / 0.24) * Math.PI) * (isO ? 9 : 14) : 0;
        var sq = Math.exp(-dl * 14) * 0.13;
        st.sx = 1 + sq;
        st.sy = 1 - sq;
        if (isO && tt > 7.2) {
          var w = tt - 7.2;
          st.r += 0.045 * Math.exp(-w * 4) * Math.sin(w * 28); // one last creak
        }
        st.glow = 0.12 + 0.7 * finalGlow(tt);
      }
    }
    // Keep the lowest corner on the ground when tilted.
    if (tt >= dropT) st.h += (L.w / 2) * Math.abs(Math.sin(st.r)) * 0.7;
    return st;
  }

  function jetPos(j, tt) {
    var hold = j.hold, exit = j.exit;
    if (tt < FIRE_ON) {
      var e = easeOutCubic(clamp((tt - JETS_IN) / (FIRE_ON - JETS_IN), 0, 1));
      return [lerp(j.from[0], hold[0], e), lerp(j.from[1], hold[1], e), lerp(2.0, 1.45, e)];
    }
    if (tt < FLEE_AT) {
      var d = (tt - FIRE_ON) / (FLEE_AT - FIRE_ON);
      return [lerp(hold[0], exit[0][0], d), lerp(hold[1], exit[0][1], d) + Math.sin(tt * 5) * 2, 1.45];
    }
    var u = clamp((tt - FLEE_AT) / 1.5, 0, 1);
    var p = bez(exit, Math.pow(u, 1.5));
    return [p[0], p[1], lerp(1.45, 0.4, u)];
  }

  function jetState(j, tt) {
    if (tt <= JETS_IN || tt >= FLEE_AT + 1.5) return null;
    var p = jetPos(j, tt);
    var q = jetPos(j, tt + 0.02);
    var aim = Math.atan2(HOVER_Y + 6 - j.hold[1], (j.hold[0] < 0 ? -150 : 150) - j.hold[0]);
    var ang;
    if (tt < FLEE_AT) {
      var enter = Math.atan2(j.hold[1] - j.from[1], j.hold[0] - j.from[0]);
      ang = angLerp(enter, aim, easeInOutSine(clamp((tt - JETS_IN) / (FIRE_ON - JETS_IN), 0, 1)));
    } else {
      ang = angLerp(aim, Math.atan2(q[1] - p[1], q[0] - p[0]), clamp((tt - FLEE_AT) / 0.25, 0, 1));
    }
    return { x: p[0], y: p[1], sc: p[2], ang: ang, left: Math.cos(ang) < 0 };
  }

  function angLerp(a, b, u) {
    var d = Math.atan2(Math.sin(b - a), Math.cos(b - a));
    return a + d * u;
  }

  function firing(tt) { return tt >= FIRE_ON && tt < FIRE_OFF; }

  function camera(tt) {
    if (tt < CUT_GROUND) return { y: 0, z: 1 };
    var e = easeInOutCubic(clamp((tt - ZOOM_AT) / 1.6, 0, 1));
    return { y: 128 * e, z: 1 + 0.24 * e };
  }

  // ---------- Particles ----------
  function emit(o) {
    o.age = 0;
    particles.push(o);
  }

  function sparks(x, y, n, colors, speed) {
    for (var i = 0; i < n; i++) {
      var a = rand(0, Math.PI * 2);
      var v = rand(speed * 0.3, speed);
      emit({ type: "spark", x: x, y: y, vx: Math.cos(a) * v, vy: Math.sin(a) * v - 80, life: rand(0.35, 0.9),
        size: rand(1.5, 3.5), color: colors[i % colors.length], g: 900 });
    }
  }

  function crash(x, w, big) {
    var n = big ? 70 : 50;
    for (var i = 0; i < n; i++) {
      var side = Math.random() < 0.5 ? -1 : 1;
      emit({ type: "dust", x: x + side * rand(0, w / 2), y: GROUND + rand(-10, 8), vx: side * rand(30, 380),
        vy: -rand(20, 330), life: rand(1.1, 2.6), size: rand(10, 34), g: 20, drag: 2.6 });
    }
    for (var d = 0; d < (big ? 20 : 14); d++) {
      emit({ type: "debris", x: x + rand(-w / 2, w / 2), y: GROUND - 4, vx: rand(-420, 420), vy: -rand(180, 620),
        life: rand(0.7, 1.3), size: rand(3, 9), g: 1500, spin: rand(-14, 14) });
    }
  }

  function explode(x, y) {
    emit({ type: "flare", x: x, y: y, vx: 0, vy: 0, life: 0.55, size: 100, kind: "orange" });
    emit({ type: "flare", x: x, y: y, vx: 0, vy: 0, life: 0.3, size: 60, kind: "white" });
    sparks(x, y, 50, ["255,200,90", "255,130,60", "255,240,200"], 760);
    for (var i = 0; i < 8; i++) {
      emit({ type: "smoke", x: x + rand(-30, 30), y: y + rand(-10, 10), vx: rand(-60, 60), vy: rand(-80, 10),
        life: rand(0.8, 1.4), size: rand(16, 28), drag: 1.5 });
    }
    flash = Math.max(flash, 0.2);
    shake = Math.max(shake, 16);
  }

  function updateParticles(dt) {
    for (var i = particles.length - 1; i >= 0; i--) {
      var p = particles[i];
      p.age += dt;
      if (p.age >= p.life) {
        particles.splice(i, 1);
        continue;
      }
      if (p.drag) {
        var f = Math.exp(-p.drag * dt);
        p.vx *= f;
        p.vy *= f;
      }
      p.vy += (p.g || 0) * dt;
      p.x += p.vx * dt;
      p.y += p.vy * dt;
    }
  }

  function drawParticles(additive) {
    for (var i = 0; i < particles.length; i++) {
      var p = particles[i];
      var isAdd = p.type === "spark" || p.type === "flare" || p.type === "glow";
      if (isAdd !== additive) continue;
      var u = p.age / p.life;
      var a = 1 - u;
      if (p.type === "spark") {
        ctx.strokeStyle = "rgba(" + p.color + "," + a + ")";
        ctx.lineWidth = p.size;
        ctx.beginPath();
        ctx.moveTo(p.x, p.y);
        ctx.lineTo(p.x - p.vx * 0.035, p.y - p.vy * 0.035);
        ctx.stroke();
      } else if (p.type === "flare") {
        var r = p.size * (0.7 + u * 2) * 2;
        blob(p.kind, p.x, p.y, r, r, a);
      } else if (p.type === "glow") {
        var gs = p.size * (1 - u * 0.5) * 4;
        blob(p.kind, p.x, p.y, gs, gs, a * 0.9);
      } else if (p.type === "debris") {
        ctx.save();
        ctx.translate(p.x, p.y);
        ctx.rotate(p.age * p.spin);
        ctx.fillStyle = "rgba(96,100,108," + Math.min(1, a * 2) + ")";
        ctx.fillRect(-p.size / 2, -p.size / 2, p.size, p.size * 0.7);
        ctx.restore();
      } else {
        var sz = p.size * (1 + u * 2.4) * 2;
        var fadeIn = Math.min(1, p.age / 0.08);
        blob(p.type, p.x, p.y, sz, sz, a * fadeIn * (p.type === "smoke" ? 0.95 : 0.42));
      }
    }
  }

  // Emitters that run continuously over a time window.
  function runEmitters(dt) {
    if (t < CUT_GROUND) return;
    var u = ufoState(t);
    // Motes rising in the beam.
    if (beamLevel(t) > 0.5 && Math.random() < dt * 45) {
      var mx = rand(-300, 300);
      emit({ type: "glow", kind: "green", x: mx, y: GROUND - rand(0, 40), vx: -mx * 0.2, vy: -rand(140, 300),
        life: rand(0.8, 1.4), size: rand(1.2, 2.6) });
    }
    // Laser impacts shower sparks off both sides of the saucer.
    if (firing(t)) {
      [-1, 1].forEach(function (side) {
        if (Math.random() < dt * 30) sparks(u.x + side * 150, u.y + 6, 5, ["255,200,90", "160,220,255"], 420);
      });
    }
    // Thick smoke from the damaged saucer.
    if (u.dmg && u.vis) {
      var rate = t > FLEE_AT ? 110 : 40;
      var n = Math.floor(dt * rate + Math.random());
      for (var i = 0; i < n; i++) {
        emit({ type: "smoke", x: u.x + rand(-60, 60) * u.sc, y: u.y + rand(-12, 12) * u.sc, vx: rand(-25, 25),
          vy: rand(-30, 15), life: rand(1.6, 2.8), size: rand(20, 36) * (u.sc * 0.7 + 0.3), drag: 0.8 });
      }
      if (Math.random() < dt * 9) {
        sparks(u.x + rand(-80, 80) * u.sc, u.y, 4, ["255,190,90", "255,110,60"], 280 * Math.max(u.sc, 0.3));
      }
    }
    // Lingering dust drifting off the crash site.
    if (t > landTime(0) && t < 7.2 && Math.random() < dt * 14) {
      emit({ type: "dust", x: rand(-380, 380), y: GROUND + rand(-10, 20), vx: rand(-50, 50), vy: -rand(5, 40),
        life: rand(1.2, 2), size: rand(16, 30), drag: 1 });
    }
  }

  // ---------- Events ----------
  function buildEvents() {
    events = [];
    function at(time, fn) { events.push({ t: time, fn: fn, done: false }); }

    at(CUT_CLOSE, function () { flash = 0.35; });
    at(CUT_GROUND, function () {
      particles = [];
      flash = 0.95;
    });
    HITS.forEach(function (it, i) {
      at(it, function () {
        var u = ufoState(it);
        var side = i === 1 ? 1 : -1;
        explode(u.x + side * rand(110, 150), u.y + rand(-5, 15));
        if (i === 2) explode(u.x + rand(110, 150), u.y + rand(-5, 15));
      });
    });
    letters.forEach(function (L, i) {
      at(landTime(i), function () {
        var st = letterState(i, landTime(i));
        crash(st.x, L.w, i === 2);
        shake = Math.max(shake, i === 2 ? 16 : 11);
        if (i === 2) sparks(st.x + L.w * 0.4, GROUND - 4, 16, ["255,220,160", "255,255,255"], 400);
      });
    });
    at(FLEE_END, function () {
      var u = ufoState(FLEE_END - 0.01);
      emit({ type: "flare", x: u.x, y: u.y, vx: 0, vy: 0, life: 0.5, size: 16, kind: "green" });
    });
    at(7.2, function () {
      var st = letterState(2, 7.2);
      sparks(st.x + letters[2].w * 0.42, GROUND - 6, 6, ["255,255,255", "190,255,170"], 220);
    });
  }

  function runEvents(silent) {
    for (var i = 0; i < events.length; i++) {
      var e = events[i];
      if (!e.done && t >= e.t) {
        e.done = true;
        if (!silent) e.fn();
      }
    }
  }

  // ---------- Drawing: shared ----------
  var cam = { y: 0, z: 1 };

  function screenSpace() {
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }

  function sceneSpace(ox, oy) {
    var k = dpr * s * cam.z;
    ctx.setTransform(k, 0, 0, k, dpr * (cx + ox), dpr * (cy + oy) - cam.y * k);
  }

  function drawStars(limitY, drift) {
    for (var i = 0; i < stars.length; i++) {
      var st = stars[i];
      var y = st.y * limitY;
      var tw = 0.55 + 0.45 * Math.sin(t * 2.2 * st.z + st.tw);
      ctx.globalAlpha = tw * (0.25 + st.z * 0.75);
      ctx.fillStyle = st.z > 0.85 ? "#e3d9ff" : "#ffffff";
      var size = 0.6 + st.z * 1.5;
      ctx.fillRect(((st.x + drift * st.z) % 1) * W, y, size, size);
    }
    ctx.globalAlpha = 1;
  }

  function drawNebula(strength, limitY) {
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    var R = Math.max(W, H);
    for (var i = 0; i < nebula.length; i++) {
      var n = nebula[i];
      var r = n.r * R;
      blob(n.kind, n.x * W, n.y * limitY, r * 1.5, r, n.a * strength);
    }
    ctx.restore();
  }

  function drawUFO(u) {
    if (!u.vis) return;
    var b = t >= CUT_GROUND ? beamLevel(t) : 0.6;
    var dead = u.dmg && t >= FIRE_OFF;
    ctx.save();
    ctx.translate(u.x, u.y);
    ctx.rotate(u.rot);
    ctx.scale(u.sc, u.sc);

    // Underglow.
    ctx.globalCompositeOperation = "lighter";
    blob("green", 0, 40, 340, 130, dead ? 0.15 : 0.35 + b * 0.45);
    ctx.globalCompositeOperation = "source-over";

    // Dome with the pilot inside.
    var dome = ctx.createRadialGradient(-18, -62, 4, 0, -40, 78);
    dome.addColorStop(0, "#eaffc8");
    dome.addColorStop(0.3, "#7dff3c");
    dome.addColorStop(1, "#0c6a12");
    ctx.fillStyle = dome;
    ctx.beginPath();
    ctx.ellipse(0, -22, 64, 66, 0, Math.PI, Math.PI * 2);
    ctx.closePath();
    ctx.fill();
    ctx.fillStyle = "rgba(6,52,10,0.82)";
    ctx.beginPath();
    ctx.moveTo(-17, -56);
    ctx.quadraticCurveTo(-18, -78, 0, -78);
    ctx.quadraticCurveTo(18, -78, 17, -56);
    ctx.quadraticCurveTo(13, -36, 0, -31);
    ctx.quadraticCurveTo(-13, -36, -17, -56);
    ctx.fill();
    ctx.fillStyle = "#d4ff9a";
    ctx.beginPath();
    ctx.ellipse(-7, -53, 5.5, 3, 0.5, 0, Math.PI * 2);
    ctx.ellipse(7, -53, 5.5, 3, -0.5, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "rgba(255,255,255,0.65)";
    ctx.lineWidth = 3;
    ctx.lineCap = "round";
    ctx.beginPath();
    ctx.ellipse(0, -22, 54, 56, 0, Math.PI * 1.12, Math.PI * 1.36);
    ctx.stroke();

    // Collar and upper deck.
    ctx.fillStyle = "#2c333b";
    ctx.beginPath();
    ctx.ellipse(0, -21, 76, 14, 0, 0, Math.PI * 2);
    ctx.fill();
    var deck = ctx.createLinearGradient(0, -30, 0, 18);
    deck.addColorStop(0, "#8a97a5");
    deck.addColorStop(1, "#39414b");
    ctx.fillStyle = deck;
    ctx.beginPath();
    ctx.ellipse(0, -6, 128, 25, 0, 0, Math.PI * 2);
    ctx.fill();

    // Main hull.
    var hull = ctx.createLinearGradient(0, -30, 0, 50);
    hull.addColorStop(0, "#6a7684");
    hull.addColorStop(0.5, "#3a424c");
    hull.addColorStop(1, "#14181d");
    ctx.fillStyle = hull;
    ctx.beginPath();
    ctx.ellipse(0, 8, 170, 40, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.fillStyle = deck;
    ctx.beginPath();
    ctx.ellipse(0, -4, 122, 21, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "rgba(200,215,230,0.4)";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.ellipse(0, 8, 169, 39, 0, Math.PI * 1.05, Math.PI * 1.95);
    ctx.stroke();
    // Panel seams.
    ctx.strokeStyle = "rgba(0,0,0,0.38)";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    for (var a = 0.08; a < 1; a += 0.105) {
      var an = Math.PI * a;
      ctx.moveTo(Math.cos(an) * 122, -4 + Math.sin(an) * 21);
      ctx.lineTo(Math.cos(an) * 170, 8 + Math.sin(an) * 40);
    }
    ctx.stroke();

    // Neon panels around the rim.
    var chase = Math.floor(t * 9);
    ctx.lineCap = "round";
    for (var i = 0; i < 7; i++) {
      var mid = Math.PI * (0.1 + 0.8 * (i / 6));
      var on = true;
      var col = "rgb(" + GREEN + ")";
      if (u.dmg) {
        var flick = Math.sin(t * 60 + i * 9) > (dead ? 0.4 : -0.3);
        on = flick;
        if (dead && i % 3 === 0) col = "#ff7a2e";
      } else if ((i + chase) % 7 === 0) {
        col = "#eaffd0";
      }
      var px = Math.cos(mid) * 150, py = 6 + Math.sin(mid) * 31;
      ctx.strokeStyle = on ? col : "#1d2a1c";
      ctx.lineWidth = 9;
      ctx.beginPath();
      ctx.ellipse(0, 6, 150, 31, 0, mid - 0.085, mid + 0.085);
      ctx.stroke();
      if (on) {
        ctx.globalCompositeOperation = "lighter";
        blob(col === "#ff7a2e" ? "orange" : "green", px, py, 70, 44, 0.55);
        ctx.globalCompositeOperation = "source-over";
      }
    }

    // Tractor emitter.
    ctx.fillStyle = "#0c160d";
    ctx.beginPath();
    ctx.ellipse(0, 33, 76, 15, 0, 0, Math.PI * 2);
    ctx.fill();
    var core = ctx.createRadialGradient(0, 33, 2, 0, 33, 60);
    var lit = dead ? 0.25 : 0.55 + b * 0.45;
    core.addColorStop(0, "rgba(240,255,215," + lit + ")");
    core.addColorStop(0.4, "rgba(" + GREEN + "," + lit + ")");
    core.addColorStop(1, "rgba(10,80,16," + lit + ")");
    ctx.fillStyle = core;
    ctx.beginPath();
    ctx.ellipse(0, 33, 60, 11, 0, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "rgba(0,0,0,0.35)";
    ctx.lineWidth = 1.5;
    ctx.beginPath();
    ctx.ellipse(0, 33, 40, 7, 0, 0, Math.PI * 2);
    ctx.stroke();

    // Scorch marks once hit.
    if (u.dmg) {
      ctx.fillStyle = "rgba(12,10,12,0.7)";
      ctx.beginPath();
      ctx.ellipse(-118, 6, 26, 10, 0.25, 0, Math.PI * 2);
      ctx.ellipse(108, 10, 22, 8, -0.25, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.restore();
  }

  // ---------- Drawing: space shots ----------
  function drawSpace(ox, oy) {
    screenSpace();
    var close = t >= CUT_CLOSE;
    ctx.fillStyle = close ? "#0a0420" : "#04030d";
    ctx.fillRect(0, 0, W, H);

    if (!close) {
      drawNebula(1, H);
      drawStars(H, t * 0.01);
      drawPlanet();
      sceneSpace(ox, oy);
      drawTrail();
      drawUFO(ufoState(t));
      return;
    }

    // Close-up: warp streaks radiating from the centre.
    var u = t - CUT_CLOSE;
    var R = Math.sqrt(W * W + H * H) / 2;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    blob("purple", W / 2, H / 2, R * 2.4, R * 2.4, 0.5);
    blob("deep", W / 2, H / 2, R * 1.2, R * 1.2, 0.4);
    ctx.lineCap = "round";
    for (var i = 0; i < streaks.length; i++) {
      var k = streaks[i];
      var r = (k.phase + u * k.speed * (1 + u)) % 1;
      var r0 = (0.12 + r * 0.95) * R;
      var r1 = r0 + k.len * R * (0.4 + r * 1.4);
      var ca = Math.cos(k.a), sa = Math.sin(k.a);
      ctx.strokeStyle = (k.blue ? "rgba(110,150,255," : "rgba(190,110,255,") + (0.15 + r * 0.7) + ")";
      ctx.lineWidth = k.w * (0.5 + r * 1.6);
      ctx.beginPath();
      ctx.moveTo(W / 2 + ca * r0, H / 2 + sa * r0);
      ctx.lineTo(W / 2 + ca * r1, H / 2 + sa * r1);
      ctx.stroke();
    }
    ctx.restore();
    sceneSpace(ox, oy);
    drawUFO(ufoState(t));
  }

  function drawPlanet() {
    var R = Math.max(W * 0.95, H * 1.5);
    var px = W * 0.64 - t * W * 0.02;
    var py = H * 0.8 + R + t * H * 0.015;
    var atmo = ctx.createRadialGradient(px, py, R * 0.985, px, py, R * 1.07);
    atmo.addColorStop(0, "rgba(140,205,255,0.95)");
    atmo.addColorStop(0.25, "rgba(70,140,255,0.4)");
    atmo.addColorStop(1, "rgba(70,140,255,0)");
    ctx.fillStyle = atmo;
    ctx.beginPath();
    ctx.arc(px, py, R * 1.07, 0, Math.PI * 2);
    ctx.fill();
    var body = ctx.createLinearGradient(0, py - R, 0, H);
    body.addColorStop(0, "#1b4da6");
    body.addColorStop(0.5, "#0a2156");
    body.addColorStop(1, "#040a1e");
    ctx.save();
    ctx.beginPath();
    ctx.arc(px, py, R, 0, Math.PI * 2);
    ctx.fillStyle = body;
    ctx.fill();
    ctx.clip();
    for (var i = 0; i < clouds.length; i++) {
      var c = clouds[i];
      var ang = -Math.PI / 2 + c.a;
      var rr = R * (1 - c.d);
      blob("white", px + Math.cos(ang) * rr, py + Math.sin(ang) * rr, c.w * R, c.h * R * 3, c.o);
    }
    ctx.restore();
  }

  function drawTrail() {
    var steps = 26;
    var span = 0.8;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    ctx.lineCap = "round";
    var prev = ufoState(Math.max(0, t - span));
    for (var i = 1; i <= steps; i++) {
      var tt = Math.max(0, t - span + (span * i) / steps);
      var st = ufoState(tt);
      var u = i / steps; // 0 at the tail, 1 at the saucer
      ctx.strokeStyle = "rgba(" + GREEN + "," + 0.28 * u + ")";
      ctx.lineWidth = 34 * st.sc * u;
      ctx.beginPath();
      ctx.moveTo(prev.x, prev.y);
      ctx.lineTo(st.x, st.y);
      ctx.stroke();
      ctx.strokeStyle = "rgba(220,255,200," + 0.85 * u + ")";
      ctx.lineWidth = 9 * st.sc * u;
      ctx.stroke();
      prev = st;
    }
    ctx.restore();
  }

  // ---------- Drawing: ground shot ----------
  function poly(pts) {
    ctx.beginPath();
    for (var i = 0; i < pts.length; i++) {
      if (i) ctx.lineTo(pts[i][0], pts[i][1]);
      else ctx.moveTo(pts[i][0], pts[i][1]);
    }
  }

  function drawLandscape(ox, oy) {
    var b = beamLevel(t);
    var fg = finalGlow(t);
    screenSpace();
    var gy = cy + oy + (GROUND - cam.y) * s * cam.z;
    var sky = ctx.createLinearGradient(0, 0, 0, gy);
    sky.addColorStop(0, "#04071f");
    sky.addColorStop(0.55, "#101a58");
    sky.addColorStop(1, "#3b2a86");
    ctx.fillStyle = sky;
    ctx.fillRect(0, 0, W, gy + 2);
    drawNebula(0.55, gy);
    drawStars(gy * 0.9, t * 0.004);

    sceneSpace(ox, oy);
    var half = W / 2 / s + 140;
    var bottom = H / s + 500;

    // Mountains.
    [[ridgeFar, "#1a2463"], [ridgeNear, "#111848"]].forEach(function (r) {
      var pts = r[0];
      ctx.fillStyle = r[1];
      poly(pts);
      ctx.lineTo(pts[pts.length - 1][0], GROUND + 4);
      ctx.lineTo(pts[0][0], GROUND + 4);
      ctx.closePath();
      ctx.fill();
    });

    // Rock spires with a violet rim light.
    spires.forEach(function (sp) {
      var g = ctx.createLinearGradient(0, sp.top, 0, GROUND);
      g.addColorStop(0, "#4a3690");
      g.addColorStop(0.45, "#221a52");
      g.addColorStop(1, "#0b0a24");
      ctx.fillStyle = g;
      poly(sp.left.concat(sp.right));
      ctx.closePath();
      ctx.fill();
      // Lit from the scene's centre: violet normally, green while the beam is on.
      var inner = sp.left[0][0] < 0 ? sp.right : sp.left;
      var lit = Math.max(b, fg * 0.6);
      ctx.strokeStyle = "rgba(" + Math.round(lerp(190, 93, lit)) + "," + Math.round(lerp(150, 255, lit)) + "," + Math.round(lerp(255, 46, lit)) + ",0.5)";
      ctx.lineWidth = 3;
      poly(inner);
      ctx.stroke();
    });

    // Ground.
    var ground = ctx.createLinearGradient(0, GROUND, 0, GROUND + 340);
    ground.addColorStop(0, "#131a3a");
    ground.addColorStop(0.25, "#0a0f24");
    ground.addColorStop(1, "#03050c");
    ctx.fillStyle = ground;
    ctx.fillRect(-half, GROUND, half * 2, bottom);

    // Low mist.
    for (var i = 0; i < mist.length; i++) {
      var m = mist[i];
      var x = ((m.x + m.v * t + half) % (half * 2) + half * 2) % (half * 2) - half;
      blob("mist", x, m.y, m.w, m.h, m.a);
    }

    // Green light pooling on the ground.
    var poolA = Math.max(b * 0.7, fg * 0.75);
    if (poolA > 0.01) {
      ctx.save();
      ctx.globalCompositeOperation = "lighter";
      blob("green", 0, GROUND + 26, 1150, 150, poolA * 0.75);
      blob("green", 0, GROUND + 6, 760, 46, poolA * 0.9);
      ctx.restore();
    }

    // Foreground rocks.
    ctx.fillStyle = "#04060e";
    rocks.forEach(function (r) {
      ctx.beginPath();
      ctx.moveTo(r.x - r.w / 2, r.y + r.h);
      ctx.lineTo(r.x - r.w * 0.3, r.y + r.h * 0.2);
      ctx.lineTo(r.x - r.w * 0.05 * (1 + r.seed), r.y);
      ctx.lineTo(r.x + r.w * 0.3, r.y + r.h * 0.3);
      ctx.lineTo(r.x + r.w / 2, r.y + r.h);
      ctx.closePath();
      ctx.fill();
    });
  }

  function drawBeam(u) {
    var b = beamLevel(t);
    if (b <= 0.01 || !u.vis) return;
    var topY = u.y + 36 * u.sc;
    var topW = 58 * u.sc;
    var botW = 400;
    var botY = GROUND + 16;
    var curBot = lerp(topY, botY, easeOutCubic(clamp((t - BEAM_ON) / 0.25, 0, 1)));

    ctx.save();
    ctx.beginPath();
    ctx.moveTo(u.x - topW, topY);
    ctx.lineTo(u.x + topW, topY);
    ctx.lineTo(botW, curBot);
    ctx.lineTo(-botW, curBot);
    ctx.closePath();
    var g = ctx.createLinearGradient(0, topY, 0, botY);
    g.addColorStop(0, "rgba(120,255,60," + 0.85 * b + ")");
    g.addColorStop(0.5, "rgba(60,235,30," + 0.5 * b + ")");
    g.addColorStop(1, "rgba(40,210,20," + 0.28 * b + ")");
    ctx.fillStyle = g;
    ctx.fill();
    ctx.clip();
    ctx.globalCompositeOperation = "lighter";
    // Shimmering light shafts.
    for (var i = 0; i < 9; i++) {
      var f = -0.9 + i * 0.225 + Math.sin(t * 1.3 + i * 2.1) * 0.06;
      var wd = 0.07 + 0.05 * Math.sin(i * 5.3);
      var a = (0.1 + 0.1 * Math.sin(t * 5 + i * 1.9)) * b;
      ctx.fillStyle = "rgba(90,255,40," + Math.max(a, 0) * 1.6 + ")";
      ctx.beginPath();
      ctx.moveTo(u.x + (f - wd * 0.3) * topW, topY);
      ctx.lineTo(u.x + (f + wd * 0.3) * topW, topY);
      ctx.lineTo((f + wd) * botW, botY);
      ctx.lineTo((f - wd) * botW, botY);
      ctx.closePath();
      ctx.fill();
    }
    ctx.restore();
  }

  // Energy rings orbiting the floating letters; drawn in two halves so the
  // letters sit inside them.
  function drawRings(front) {
    var e = 0, hh = 0;
    for (var i = 0; i < 3; i++) {
      var a = lift(i, Math.min(t, dropTime(0)));
      e += a.e / 3;
      hh += a.h / 3;
    }
    var level = e * beamLevel(t);
    if (level < 0.02 || t >= dropTime(0)) return;
    var yc = GROUND - hh - 70;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    ctx.lineCap = "round";
    [[330, 58, -0.05, 1], [370, 84, 0.06, -0.7], [280, 34, 0.02, 1.4]].forEach(function (r, idx) {
      var from = front ? 0 : Math.PI;
      ctx.beginPath();
      ctx.ellipse(0, yc + idx * 14 - 10, r[0], r[1], r[2], from, from + Math.PI);
      ctx.setLineDash([r[0] * 1.1, r[0] * 0.45]);
      ctx.lineDashOffset = -t * 520 * r[3];
      ctx.strokeStyle = "rgba(60,255,20," + 0.4 * level + ")";
      ctx.lineWidth = 11;
      ctx.stroke();
      ctx.strokeStyle = "rgba(130,255,70," + 0.95 * level + ")";
      ctx.lineWidth = 3;
      ctx.stroke();
    });
    ctx.restore();
  }

  function drawLetterShadows() {
    for (var i = 0; i < letters.length; i++) {
      var st = letterState(i, t);
      var a = clamp(0.6 - st.h / 380, 0.1, 0.6);
      ctx.fillStyle = "rgba(0,0,0," + a + ")";
      ctx.beginPath();
      ctx.ellipse(st.x + 8, GROUND + 5, (letters[i].w / 2) * (1 - st.h / 700) + 12, 9, 0, 0, Math.PI * 2);
      ctx.fill();
    }
  }

  function drawLetters() {
    for (var i = 0; i < letters.length; i++) {
      var st = letterState(i, t);
      ctx.save();
      ctx.translate(st.x, GROUND - st.h);
      ctx.rotate(st.r);
      ctx.scale(st.sx, st.sy);
      drawSprite(letters[i].sprite, st.glow);
      ctx.restore();
    }
  }

  function drawSub() {
    ctx.save();
    ctx.translate(0, GROUND + 22 + sub.h + 8);
    drawSprite(sub, Math.max(beamLevel(t) * 0.45, finalGlow(t) * 0.55));
    ctx.restore();
  }

  function drawContrail(j) {
    if (t <= JETS_IN || t > FLEE_AT + 2.1) return;
    var span = 0.6;
    var steps = 20;
    var end = Math.min(t, FLEE_AT + 1.5);
    var fade = 1 - clamp((t - FLEE_AT - 1.5) / 0.6, 0, 1);
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    ctx.lineCap = "round";
    var prev = null;
    for (var i = 0; i <= steps; i++) {
      var tt = t - span + (span * i) / steps;
      if (tt < JETS_IN || tt > end) continue;
      var p = jetPos(j, tt);
      var js = jetState(j, Math.min(tt, FLEE_AT + 1.49));
      if (!js) continue;
      var pt = [p[0] - Math.cos(js.ang) * 96 * p[2], p[1] - Math.sin(js.ang) * 96 * p[2]];
      var u = i / steps;
      if (prev) {
        ctx.strokeStyle = "rgba(70,150,255," + 0.35 * u * fade + ")";
        ctx.lineWidth = 16 * p[2] * u;
        ctx.beginPath();
        ctx.moveTo(prev[0], prev[1]);
        ctx.lineTo(pt[0], pt[1]);
        ctx.stroke();
        ctx.strokeStyle = "rgba(200,235,255," + 0.8 * u * fade + ")";
        ctx.lineWidth = 4 * p[2] * u;
        ctx.stroke();
      }
      prev = pt;
    }
    ctx.restore();
  }

  function drawJet(j) {
    var js = jetState(j, t);
    if (!js) return;
    ctx.save();
    ctx.translate(js.x, js.y);
    ctx.rotate(js.ang);
    if (js.left) ctx.scale(1, -1); // keep the canopy on top
    ctx.scale(js.sc, js.sc);

    // Engine glow and flame.
    ctx.globalCompositeOperation = "lighter";
    blob("blue", -104, 0, 150, 70, 0.9);
    blob("white", -98, 0, 46, 26, 0.9);
    ctx.globalCompositeOperation = "source-over";
    var fl = 60 + Math.random() * 30;
    var flame = ctx.createLinearGradient(-96, 0, -96 - fl, 0);
    flame.addColorStop(0, "rgba(230,248,255,0.95)");
    flame.addColorStop(0.3, "rgba(90,180,255,0.85)");
    flame.addColorStop(1, "rgba(60,110,255,0)");
    ctx.fillStyle = flame;
    ctx.beginPath();
    ctx.moveTo(-94, -8);
    ctx.lineTo(-96 - fl, 0);
    ctx.lineTo(-94, 8);
    ctx.closePath();
    ctx.fill();

    // Far wing and twin tail fins.
    ctx.fillStyle = "#1b2130";
    poly([[18, -5], [-48, -34], [-70, -34], [-46, -6]]);
    ctx.fill();
    poly([[-52, -9], [-80, -46], [-96, -46], [-88, -9]]);
    ctx.fill();
    ctx.fillStyle = "#ff9a2e";
    poly([[-80, -46], [-96, -46], [-94, -40], [-76, -40]]);
    ctx.fill();

    // Fuselage.
    var body = ctx.createLinearGradient(0, -14, 0, 14);
    body.addColorStop(0, "#9aa7bb");
    body.addColorStop(0.5, "#4b566a");
    body.addColorStop(1, "#1a1f2b");
    ctx.fillStyle = body;
    poly([[108, 2], [46, -11], [-70, -13], [-96, -9], [-96, 10], [-70, 13], [40, 12]]);
    ctx.closePath();
    ctx.fill();
    // Intake and nozzle.
    ctx.fillStyle = "#0e1118";
    poly([[22, 4], [-8, 4], [-12, 12], [16, 12]]);
    ctx.fill();
    ctx.fillStyle = "#2a3040";
    ctx.fillRect(-100, -9, 8, 19);

    // Near wing with an orange tip.
    ctx.fillStyle = "#30394c";
    poly([[30, 6], [-56, 50], [-82, 50], [-54, 8]]);
    ctx.fill();
    ctx.fillStyle = "#ff9a2e";
    poly([[-56, 50], [-82, 50], [-78, 44], [-48, 44]]);
    ctx.fill();

    // Canopy and trim.
    var glass = ctx.createLinearGradient(30, -18, 74, -4);
    glass.addColorStop(0, "#d6ff9a");
    glass.addColorStop(1, "#2a6a2a");
    ctx.fillStyle = glass;
    ctx.beginPath();
    ctx.ellipse(52, -9, 25, 6.5, -0.05, 0, Math.PI * 2);
    ctx.fill();
    ctx.strokeStyle = "#ff9a2e";
    ctx.lineWidth = 2;
    ctx.beginPath();
    ctx.moveTo(84, 3);
    ctx.lineTo(-84, 4);
    ctx.stroke();
    ctx.restore();
  }

  function drawLasers(u) {
    if (!firing(t)) return;
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    ctx.lineCap = "round";
    JETS.forEach(function (j, idx) {
      var js = jetState(j, t);
      if (!js) return;
      var nx = js.x + Math.cos(js.ang) * 108 * js.sc;
      var ny = js.y + Math.sin(js.ang) * 108 * js.sc;
      var hx = u.x + (idx === 0 ? -146 : 146);
      var hy = u.y + 6;
      var pulse = 0.75 + 0.25 * Math.sin(t * 70 + idx * 2);
      [["rgba(50,120,255,0.35)", 20], ["rgba(110,190,255,0.85)", 9], ["rgba(240,250,255,1)", 3]].forEach(function (pass) {
        ctx.strokeStyle = pass[0];
        ctx.lineWidth = pass[1] * pulse;
        ctx.beginPath();
        ctx.moveTo(nx, ny);
        ctx.lineTo(hx, hy);
        ctx.stroke();
      });
      blob("blue", nx, ny, 70, 70, 0.9);
      blob("orange", hx, hy, 150 * pulse, 150 * pulse, 0.95);
      blob("white", hx, hy, 60, 60, 0.9);
    });
    ctx.restore();
  }

  function drawGround(ox, oy) {
    drawLandscape(ox, oy);
    var u = ufoState(t);
    var far = u.sc < 0.6; // once it's fleeing, it's behind everything on the ground

    if (far) {
      drawParticles(false);
      drawUFO(u);
    }
    drawLetterShadows();
    drawBeam(u);
    drawRings(false);
    drawLetters();
    drawRings(true);
    drawSub();
    if (!far) {
      drawParticles(false);
      drawUFO(u);
    }
    JETS.forEach(drawContrail);
    JETS.forEach(drawJet);
    drawLasers(u);
    ctx.save();
    ctx.globalCompositeOperation = "lighter";
    drawParticles(true);
    ctx.restore();
  }

  function drawOverlay() {
    screenSpace();
    if (flash > 0.01) {
      ctx.fillStyle = "rgba(225,255,215," + Math.min(1, flash) + ")";
      ctx.fillRect(0, 0, W, H);
    }
    var v = ctx.createRadialGradient(W / 2, H / 2, Math.min(W, H) * 0.35, W / 2, H / 2, Math.max(W, H) * 0.75);
    v.addColorStop(0, "rgba(0,0,0,0)");
    v.addColorStop(1, "rgba(0,0,0,0.5)");
    ctx.fillStyle = v;
    ctx.fillRect(0, 0, W, H);
  }

  function render() {
    var ox = shake > 0.2 ? (Math.random() - 0.5) * 2 * shake * s : 0;
    var oy = shake > 0.2 ? (Math.random() - 0.5) * 2 * shake * s : 0;
    cam = camera(t);
    ctx.setTransform(1, 0, 0, 1, 0, 0);
    ctx.clearRect(0, 0, canvas.width, canvas.height);
    if (t < CUT_GROUND) drawSpace(ox, oy);
    else drawGround(ox, oy);
    drawOverlay();
  }

  // ---------- Loop ----------
  function frame(now) {
    var dt = Math.min(0.05, (now - lastNow) / 1000 || 0);
    lastNow = now;
    if (playing) {
      t = (now - t0) / 1000;
      runEvents(false);
      runEmitters(dt);
      if (!finished && t >= FADE_AT) fadeOut();
    }
    updateParticles(dt);
    shake *= Math.exp(-dt * 7);
    flash *= Math.exp(-dt * 8);
    render();
    requestAnimationFrame(frame);
  }

  // ---------- Sound (synthesised; plays only where autoplay is allowed) ----------
  function makeAudio() {
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    var ac = new AC();
    var master = ac.createGain();
    master.gain.value = 0.4;
    master.connect(ac.destination);
    var len = ac.sampleRate * 2;
    var buf = ac.createBuffer(1, len, ac.sampleRate);
    var data = buf.getChannelData(0);
    for (var i = 0; i < len; i++) data[i] = Math.random() * 2 - 1;
    return { ac: ac, master: master, noise: buf };
  }

  function env(a, g, at, dur, peak) {
    var t1 = a.ac.currentTime + at;
    g.gain.setValueAtTime(0.0001, t1);
    g.gain.exponentialRampToValueAtTime(peak, t1 + Math.min(0.05, dur * 0.2));
    g.gain.exponentialRampToValueAtTime(0.0001, t1 + dur);
    return t1;
  }

  function tone(a, at, dur, f0, f1, type, peak) {
    var o = a.ac.createOscillator();
    var g = a.ac.createGain();
    var t1 = env(a, g, at, dur, peak);
    o.type = type;
    o.frequency.setValueAtTime(f0, t1);
    o.frequency.exponentialRampToValueAtTime(f1, t1 + dur);
    o.connect(g).connect(a.master);
    o.start(t1);
    o.stop(t1 + dur + 0.05);
  }

  function noise(a, at, dur, f0, f1, filterType, peak) {
    var src = a.ac.createBufferSource();
    var f = a.ac.createBiquadFilter();
    var g = a.ac.createGain();
    src.buffer = a.noise;
    src.loop = true;
    f.type = filterType;
    f.Q.value = 1.2;
    var t1 = env(a, g, at, dur, peak);
    f.frequency.setValueAtTime(f0, t1);
    f.frequency.exponentialRampToValueAtTime(f1, t1 + dur);
    src.connect(f).connect(g).connect(a.master);
    src.start(t1);
    src.stop(t1 + dur + 0.05);
  }

  function hum(a, at, dur, freq, type, level) {
    var t1 = a.ac.currentTime + at;
    var o = a.ac.createOscillator();
    var lfo = a.ac.createOscillator();
    var lg = a.ac.createGain();
    var f = a.ac.createBiquadFilter();
    var g = a.ac.createGain();
    o.type = type;
    o.frequency.value = freq;
    lfo.frequency.value = 7;
    lg.gain.value = freq * 0.1;
    lfo.connect(lg).connect(o.frequency);
    f.type = "lowpass";
    f.frequency.value = Math.max(480, freq * 3);
    g.gain.setValueAtTime(0.0001, t1);
    g.gain.exponentialRampToValueAtTime(level, t1 + 0.2);
    g.gain.setValueAtTime(level, t1 + dur - 0.1);
    g.gain.exponentialRampToValueAtTime(0.0001, t1 + dur);
    o.connect(f).connect(g).connect(a.master);
    o.start(t1);
    lfo.start(t1);
    o.stop(t1 + dur + 0.05);
    lfo.stop(t1 + dur + 0.05);
  }

  function playSound() {
    if (audio) {
      try { audio.ac.close(); } catch (e) { /* ignore */ }
    }
    audio = makeAudio();
    if (!audio) return;
    var a = audio;
    var go = function () {
      if (a.ac.state !== "running") return;
      noise(a, 0, 1.0, 2600, 500, "bandpass", 0.2); // fly-by in space
      tone(a, 0, 1.0, 900, 300, "sine", 0.07);
      noise(a, CUT_CLOSE, 1.0, 300, 3200, "bandpass", 0.35); // rush at the camera
      tone(a, CUT_CLOSE, 1.0, 120, 900, "sawtooth", 0.05);
      noise(a, CUT_GROUND, 0.5, 1800, 150, "lowpass", 0.4); // arrival thump
      tone(a, BEAM_ON, 0.4, 200, 900, "triangle", 0.08); // beam on
      hum(a, BEAM_ON, FIRE_OFF - BEAM_ON, 70, "sawtooth", 0.16);
      JETS.forEach(function (j, i) {
        noise(a, JETS_IN + i * 0.08, 1.0, 2400, 500, "bandpass", 0.35); // jets arrive
        noise(a, FLEE_AT + i * 0.08, 1.4, 500, 2800, "bandpass", 0.3); // jets leave
      });
      hum(a, FIRE_ON, FIRE_OFF - FIRE_ON, 620, "square", 0.05); // lasers
      HITS.forEach(function (it) {
        noise(a, it, 0.9, 1200, 80, "lowpass", 0.6); // explosions
        tone(a, it, 0.6, 90, 30, "sine", 0.4);
      });
      tone(a, FLEE_AT, 1.4, 500, 1900, "sawtooth", 0.04); // damaged retreat
      for (var i = 0; i < 3; i++) {
        tone(a, landTime(i), 0.35, i === 2 ? 100 : 130, 36, "sine", 0.6); // crashes
        noise(a, landTime(i), 0.5, 900, 120, "lowpass", 0.35);
      }
      tone(a, 7.2, 0.25, 2400, 2300, "sine", 0.05); // creak
      [261.63, 392.0, 523.25, 659.25, 783.99].forEach(function (f, i) {
        tone(a, ZOOM_AT + i * 0.08, 2.4, f, f * 0.996, "sine", 0.06); // logo chord
      });
    };
    var p = a.ac.resume();
    if (p && p.then) p.then(go, function () {});
    else go();
  }

  // ---------- Control ----------
  function start() {
    clearTimeout(fadeTimer);
    finished = false;
    replayBtn.hidden = true;
    particles = [];
    shake = 0;
    flash = 0;
    buildEvents();
    root.classList.remove("fading", "done");
    root.classList.add("play");
    t0 = performance.now();
    t = 0;
    playing = true;
    if (reduceMotion) jumpTo(FINAL_T);
    else playSound();
  }

  function jumpTo(time) {
    t0 = performance.now() - time * 1000;
    t = time;
    runEvents(true);
    particles = [];
    shake = 0;
    flash = 0;
  }

  function skip() {
    if (finished || !playing || root.classList.contains("fading")) return;
    if (audio) {
      try { audio.ac.close(); } catch (e) { /* ignore */ }
      audio = null;
    }
    if (t < FINAL_T) jumpTo(FINAL_T);
    clearTimeout(fadeTimer);
    fadeTimer = setTimeout(fadeOut, 700);
  }

  function fadeOut() {
    if (finished || root.classList.contains("fading")) return;
    root.classList.add("fading");
    fadeTimer = setTimeout(finish, FADE_MS);
  }

  function finish() {
    if (finished) return;
    finished = true;
    root.classList.add("done");

    window.dispatchEvent(new CustomEvent("ufo-intro-done"));
    if (window.parent !== window) window.parent.postMessage({ type: "ufo-intro-done" }, "*");

    if (next) {
      playing = false;
      location.replace(next);
      return;
    }
    // No game to hand off to: show the settled logo with a Replay button.
    jumpTo(FINAL_T + 0.5);
    root.classList.remove("fading");
    replayBtn.hidden = false;
    replayBtn.focus({ preventScroll: true });
  }

  window.addEventListener("keydown", function (e) {
    if (finished || e.key === "Tab") return;
    skip();
  });
  window.addEventListener("pointerdown", function (e) {
    if (finished || e.target === replayBtn) return;
    skip();
  });
  replayBtn.addEventListener("click", start);

  window.addEventListener("resize", function () {
    resize();
    // Landing times depend on the letter layout; keep already-fired events fired.
    var fired = events.map(function (e) { return e.done; });
    buildEvents();
    events.forEach(function (e, i) { e.done = !!fired[i]; });
  });

  // Wait for the display font (max 1.5s) so the letter sprites use it.
  var fontsReady = document.fonts && document.fonts.load
    ? Promise.race([
        document.fonts.load('100px "Russo One"'),
        new Promise(function (r) { setTimeout(r, 1500); }),
      ])
    : Promise.resolve();

  var booted = false;
  function boot() {
    if (booted) return;
    booted = true;
    resize();
    lastNow = performance.now();
    requestAnimationFrame(frame);
    start();
  }
  fontsReady.then(boot, boot);
})();
