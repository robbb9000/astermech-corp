# UFO Gaming Studios — launch intro

The animated studio logo that plays when the game starts: a 7-second video
(`docs/ufo-intro.mp4`, 1080p with sound).

1. In space, a flying saucer streaks past Earth.
2. Over a sunset city, it locks a green tractor beam onto the stone **UFO** letters.
3. The letters float up, ringed in green energy.
4. Two jets hit the saucer with blue lasers.
5. The saucer flees trailing smoke and the letters crash back down in a cloud of dust.
6. The finished logo holds: **UFO** over a **GAMING STUDIOS** plate.

`docs/ufo-logo.jpg` is the final frame as a still.

## Preview

Open `docs/index.html` in a browser, or serve the folder:

```bash
npx serve docs
```

Any key, click or tap skips to the end.

## Hooking it up to your game

In a game engine, play `docs/ufo-intro.mp4` as the first scene. On the web, use
the page in `docs/`. When the video finishes, the page:

- goes to `?next=` if given, e.g. `index.html?next=game.html` (same-site paths only)
- fires a `ufo-intro-done` event on `window`
- sends `{ type: "ufo-intro-done" }` to the parent window when embedded in an iframe

Browsers block sound until the player interacts, so on the web the video starts
muted with a "Tap for sound" button. Inside a game engine or desktop wrapper it
plays with sound.

## Deploy

- **GitHub Pages:** the workflow in `.github/workflows/pages.yml` publishes `docs/` on push to `main`.
- **Railway:** the `Dockerfile` serves `docs/` with nginx.
