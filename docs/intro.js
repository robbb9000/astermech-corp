/*
 * UFO Gaming Studios — launch intro.
 *
 * Plays once on load, then hands off to the game:
 *   - dispatches a "ufo-intro-done" event on window
 *   - posts { type: "ufo-intro-done" } to the parent window (when embedded in an iframe)
 *   - navigates to ?next=<relative path> if one is given (e.g. index.html?next=game.html)
 * With no ?next, a Replay button appears.
 *
 * Any key, click or tap skips to the end.
 */
(function () {
  "use strict";

  var INTRO_MS = 7400; // when the fade-out starts
  var FADE_MS = 800;

  var root = document.documentElement;
  var replayBtn = document.getElementById("replay");
  var params = new URLSearchParams(location.search);
  var next = safeNext(params.get("next"));
  var reduceMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;

  var timers = [];
  var finished = false;
  var audio = null;

  // Only allow same-site relative paths so the intro can't be used as an open redirect.
  function safeNext(value) {
    if (!value) return null;
    try {
      var url = new URL(value, location.href);
      return url.origin === location.origin ? url.href : null;
    } catch (e) {
      return null;
    }
  }

  function later(fn, ms) {
    timers.push(setTimeout(fn, ms));
  }

  function clearTimers() {
    timers.forEach(clearTimeout);
    timers = [];
  }

  // ---------- Starfield ----------
  var canvas = document.getElementById("stars");
  var ctx = canvas.getContext("2d");
  var stars = [];
  var dpr = 1;
  var startTime = performance.now();

  function resize() {
    dpr = Math.min(window.devicePixelRatio || 1, 2);
    canvas.width = Math.floor(innerWidth * dpr);
    canvas.height = Math.floor(innerHeight * dpr);
    var count = Math.round((innerWidth * innerHeight) / 2600);
    stars = [];
    for (var i = 0; i < count; i++) {
      stars.push({
        x: Math.random(),
        y: Math.random(),
        z: Math.random() * 0.9 + 0.1, // depth: bigger = closer
        tw: Math.random() * Math.PI * 2,
      });
    }
  }

  function drawStars(now) {
    var t = (now - startTime) / 1000;
    var w = canvas.width;
    var h = canvas.height;
    ctx.clearRect(0, 0, w, h);

    // Faint nebula glow behind the logo.
    var g = ctx.createRadialGradient(w / 2, h * 0.58, 0, w / 2, h * 0.58, Math.max(w, h) * 0.55);
    g.addColorStop(0, "rgba(25, 201, 143, 0.10)");
    g.addColorStop(1, "rgba(2, 3, 8, 0)");
    ctx.fillStyle = g;
    ctx.fillRect(0, 0, w, h);

    var drift = reduceMotion ? 0 : t * 0.006;
    for (var i = 0; i < stars.length; i++) {
      var s = stars[i];
      var x = ((s.x + drift * s.z) % 1) * w;
      var y = s.y * h;
      var twinkle = reduceMotion ? 0.8 : 0.55 + 0.45 * Math.sin(t * 2 * s.z + s.tw);
      ctx.globalAlpha = twinkle * (0.25 + s.z * 0.75);
      ctx.fillStyle = s.z > 0.85 ? "#d7fff0" : "#ffffff";
      var r = (0.35 + s.z * 1.1) * dpr;
      ctx.beginPath();
      ctx.arc(x, y, r, 0, Math.PI * 2);
      ctx.fill();
    }
    ctx.globalAlpha = 1;
    requestAnimationFrame(drawStars);
  }

  // ---------- Sound (synthesised, no files) ----------
  // Browsers block audio until the player interacts, so this only plays where
  // autoplay is allowed (e.g. inside a desktop game wrapper). Otherwise it stays silent.
  function makeAudio() {
    var AC = window.AudioContext || window.webkitAudioContext;
    if (!AC) return null;
    var ac = new AC();
    var master = ac.createGain();
    master.gain.value = 0.35;
    master.connect(ac.destination);
    return { ac: ac, master: master };
  }

  function sweep(a, at, dur, f0, f1, type, peak) {
    var o = a.ac.createOscillator();
    var g = a.ac.createGain();
    var t = a.ac.currentTime + at;
    o.type = type;
    o.frequency.setValueAtTime(f0, t);
    o.frequency.exponentialRampToValueAtTime(f1, t + dur);
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(peak, t + dur * 0.2);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(g).connect(a.master);
    o.start(t);
    o.stop(t + dur + 0.05);
  }

  function hum(a, at, dur) {
    var t = a.ac.currentTime + at;
    var o = a.ac.createOscillator();
    var lfo = a.ac.createOscillator();
    var lfoGain = a.ac.createGain();
    var filter = a.ac.createBiquadFilter();
    var g = a.ac.createGain();
    o.type = "sawtooth";
    o.frequency.value = 72;
    lfo.frequency.value = 7;
    lfoGain.gain.value = 6;
    lfo.connect(lfoGain).connect(o.frequency);
    filter.type = "lowpass";
    filter.frequency.value = 420;
    g.gain.setValueAtTime(0.0001, t);
    g.gain.exponentialRampToValueAtTime(0.18, t + 0.4);
    g.gain.setValueAtTime(0.18, t + dur - 0.4);
    g.gain.exponentialRampToValueAtTime(0.0001, t + dur);
    o.connect(filter).connect(g).connect(a.master);
    o.start(t);
    lfo.start(t);
    o.stop(t + dur + 0.05);
    lfo.stop(t + dur + 0.05);
  }

  function chime(a, at) {
    [523.25, 659.25, 783.99, 1046.5].forEach(function (f, i) {
      sweep(a, at + i * 0.06, 1.8, f, f * 0.995, "sine", 0.09);
    });
  }

  function playSound() {
    if (reduceMotion) return;
    audio = audio || makeAudio();
    if (!audio) return;
    var a = audio;
    var go = function () {
      if (a.ac.state !== "running") return;
      sweep(a, 0.35, 1.9, 1800, 160, "sine", 0.12); // fly-in whoosh
      hum(a, 2.1, 2.9); // hover + beam
      sweep(a, 2.25, 0.5, 200, 900, "triangle", 0.08); // beam on
      [2.6, 2.88, 3.16].forEach(function (s) {
        sweep(a, s + 0.45, 0.25, 420, 140, "square", 0.05); // letters land
      });
      sweep(a, 5.0, 0.8, 300, 2600, "sine", 0.1); // zip away
      chime(a, 5.1);
    };
    var p = a.ac.resume();
    if (p && p.then) p.then(go, function () {});
    else go();
  }

  // ---------- Timeline ----------
  function start() {
    clearTimers();
    finished = false;
    replayBtn.hidden = true;
    root.classList.remove("play", "skipped", "fading", "done");
    void root.offsetWidth; // restart CSS animations
    root.classList.add("play");
    playSound();
    later(fadeOut, reduceMotion ? 3200 : INTRO_MS);
  }

  function fadeOut() {
    if (finished) return;
    root.classList.add("fading");
    later(finish, FADE_MS);
  }

  function skip() {
    if (finished || root.classList.contains("fading")) return;
    clearTimers();
    if (audio) audio.ac.suspend();
    root.classList.add("skipped");
    later(fadeOut, 350);
  }

  function finish() {
    if (finished) return;
    finished = true;
    root.classList.add("done");

    window.dispatchEvent(new CustomEvent("ufo-intro-done"));
    if (window.parent !== window) {
      window.parent.postMessage({ type: "ufo-intro-done" }, "*");
    }

    if (next) {
      location.replace(next);
      return;
    }

    // No game to hand off to: show the logo again with a replay button.
    root.classList.remove("fading");
    replayBtn.hidden = false;
    replayBtn.focus({ preventScroll: true });
  }

  window.addEventListener("keydown", function (e) {
    if (finished) return;
    if (e.key === "Tab") return;
    skip();
  });
  window.addEventListener("pointerdown", function (e) {
    if (finished || e.target === replayBtn) return;
    skip();
  });
  replayBtn.addEventListener("click", function () {
    if (audio) audio.ac.resume();
    start();
  });

  window.addEventListener("resize", resize);
  resize();
  requestAnimationFrame(drawStars);

  // Wait for the display font (max 1.5s) so letters don't swap mid-animation.
  var fontsReady = document.fonts && document.fonts.load
    ? Promise.race([
        document.fonts.load('900 1em "Orbitron"'),
        new Promise(function (r) { setTimeout(r, 1500); }),
      ])
    : Promise.resolve();
  fontsReady.then(start, start);
})();
