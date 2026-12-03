/*
 * UFO Gaming Studios — launch intro (plays ufo-intro.mp4).
 *
 * When the video ends it:
 *   - dispatches a "ufo-intro-done" event on window
 *   - posts { type: "ufo-intro-done" } to the parent window (when in an iframe)
 *   - navigates to ?next=<same-site path> if given (e.g. index.html?next=game.html)
 * With no ?next, the final logo stays up with a Replay button.
 *
 * Any key, click or tap skips. Browsers block sound until the player interacts,
 * so the video starts muted there and offers a "Tap for sound" button.
 */
(function () {
  "use strict";

  var HOLD_MS = 900; // linger on the final logo before fading
  var FADE_MS = 800;

  var root = document.documentElement;
  var video = document.getElementById("intro");
  var soundBtn = document.getElementById("sound");
  var replayBtn = document.getElementById("replay");
  var next = safeNext(new URLSearchParams(location.search).get("next"));
  var finished = false;
  var timer = null;

  // Only same-site paths, so the intro can't be used as an open redirect.
  function safeNext(value) {
    if (!value) return null;
    try {
      var url = new URL(value, location.href);
      return url.origin === location.origin ? url.href : null;
    } catch (e) {
      return null;
    }
  }

  function start() {
    clearTimeout(timer);
    finished = false;
    replayBtn.hidden = true;
    root.classList.remove("fading", "done");
    root.classList.add("play");
    video.currentTime = 0;
    video.muted = false;
    var p = video.play();
    if (p && p.catch) {
      p.catch(function () {
        // Autoplay with sound was blocked: play muted and offer sound.
        video.muted = true;
        soundBtn.hidden = false;
        var q = video.play();
        if (q && q.catch) q.catch(function () {});
      });
    }
  }

  function fadeOut() {
    if (finished || root.classList.contains("fading")) return;
    clearTimeout(timer);
    soundBtn.hidden = true;
    root.classList.add("fading");
    timer = setTimeout(finish, FADE_MS);
  }

  function finish() {
    if (finished) return;
    finished = true;
    video.pause();
    root.classList.add("done");

    window.dispatchEvent(new CustomEvent("ufo-intro-done"));
    if (window.parent !== window) window.parent.postMessage({ type: "ufo-intro-done" }, "*");

    if (next) {
      location.replace(next);
      return;
    }
    // No game to hand off to: show the final logo with a Replay button.
    if (video.duration) video.currentTime = Math.max(0, video.duration - 0.05);
    root.classList.remove("fading");
    replayBtn.hidden = false;
  }

  video.addEventListener("ended", function () {
    timer = setTimeout(fadeOut, HOLD_MS);
  });
  video.addEventListener("error", finish);

  soundBtn.addEventListener("click", function () {
    video.muted = false;
    soundBtn.hidden = true;
  });
  replayBtn.addEventListener("click", start);

  window.addEventListener("keydown", function (e) {
    if (finished || e.key === "Tab") return;
    if (document.activeElement === soundBtn && (e.key === "Enter" || e.key === " ")) return;
    fadeOut();
  });
  window.addEventListener("pointerdown", function (e) {
    if (finished || e.target === soundBtn || e.target === replayBtn) return;
    fadeOut();
  });

  start();
})();
