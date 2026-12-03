# UFO Gaming Studios — launch intro

The animated studio logo that plays when the game starts: a UFO flies in, beams
down the **UFO** letters, reveals **GAMING STUDIOS**, and zips away.

Everything lives in `docs/` — plain HTML, CSS and JavaScript, no build step.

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
