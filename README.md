# UFO Gaming Studios — launch intro

The animated studio logo that plays when the game starts. It runs about 10
seconds and is drawn entirely in code on a canvas (no video or image files):

1. In space, a flying saucer arcs over a planet, then rushes the camera.
2. It drops in over a night landscape and locks its green tractor beam onto the **UFO** letters.
3. The letters float up, ringed in green energy.
4. Two jets flank the saucer and hit it with blue lasers.
5. The beam dies and the saucer flees, trailing smoke, with the jets chasing it.
6. The letters crash down in dust and debris. U and F land straight; the O lands slanted.
7. The camera pushes in on the finished logo, lit green.

Everything lives in `docs/` (plain HTML, CSS and JavaScript, no build step).
The timing for each beat is listed at the top of `docs/intro.js`.

## Preview

Open `docs/index.html` in a browser, or serve the folder:

```bash
npx serve docs
```

Any key, click or tap skips to the end.

## Hooking it up to your game

When the intro finishes it:

- goes to `?next=` if given, e.g. `index.html?next=game.html` (same-site paths only)
- fires a `ufo-intro-done` event on `window`
- sends `{ type: "ufo-intro-done" }` to the parent window when embedded in an iframe

Sound is synthesised in the browser. Browsers only allow it when autoplay is
permitted (for example inside a desktop game wrapper); otherwise it plays silently.

## Deploy

- **GitHub Pages:** the workflow in `.github/workflows/pages.yml` publishes `docs/` on push to `main`.
- **Railway:** the `Dockerfile` serves `docs/` with nginx.
