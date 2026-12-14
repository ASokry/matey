# Project notes

## To figure out: serving the web build from `web/` on GitHub Pages

The playable web build is exported to `web/` (open `web/index.html`; rebuild
with Project > Export > Web). I'd like GitHub Pages to serve it straight from
that folder, keeping the name `web/`.

What's known so far:

- GitHub Pages "Deploy from a branch" only serves a branch's root or a `docs/`
  folder, not `web/`.
- The way to keep `web/` is a GitHub Actions workflow
  (`.github/workflows/pages.yml`) that uploads `web/` to Pages on each push,
  with Settings > Pages > Source set to "GitHub Actions".
- Turning Pages on needs admin access to the repo (ASokry/matey), and the repo
  must be public on a free plan.
- Pages publishes from one branch, so decide which (`main` or `james`).
- The build has threads switched off, so it works on Pages without the special
  server headers that threaded Godot web builds need.
- If it's published, the address would be https://asokry.github.io/matey/
- Fallback if the workflow is a hassle: rename `web/` to `docs/`, point the Web
  export preset at `docs/index.html`, add an empty `docs/.nojekyll`.
