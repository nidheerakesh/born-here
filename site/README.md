# The Born Here page

One page: a small 3D town you can walk around, the story of a first day, and a one minute film.

```bash
npm install
npm run dev
```

- `npm run build` writes the finished page to `out/`. `node scripts/pack.mjs <folder>` copies it with relative paths.
- `scripts/build-assets.mjs` makes the light models in `public/3d` from the game's own exports.
- `scripts/copy-rules.mjs` copies the cooking rules from `reference/cook.js`, so the pot on the page cooks like the game.
- `scripts/make-tune.py` writes the tune. `/?film=1` draws the film one still at a time.

The town here is made by code in `src/world/town.ts`, on the same map as `data/places.json`. It stands in for the game's own art until that is finished. The page's mini day is simpler than the game: only the cooking follows the real rules.
