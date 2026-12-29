# www.rosskelso.com

The content and configuration for [www.rosskelso.com](https://www.rosskelso.com),
a static site built with [Zola](https://www.getzola.org/) and the
[Apollo](https://github.com/not-matthias/apollo) theme.

```
config.toml       site config + Apollo menu/theme settings
content/          the markdown — the blog section + pages (cv, downloads)
recipes/          recipe sources, compiled into content/blog/ at build time
templates/        site-level template overrides (homepage, footer)
static/           static assets (e.g. downloadable files)
build-recipes.py  compiles recipes/ into the recipe posts in content/blog/
recipe-grid.nix   the recipe-grid compiler, built from its PyPI sdists
build-cv.py       typesets content/cv.md into static/files/cv.pdf
cv.css            the CV PDF's print stylesheet
front_matter.py   splits a page's TOML front matter, for both build scripts
tools/            the JS tools (Svelte + TypeScript), one script per tool
tools.nix         type-checks, tests and bundles tools/ into static/tools/
flake.nix         pins nixpkgs (zola etc.) and the Apollo theme
site.nix          the build: materialises the generated bits, runs zola
```

## Recipes

Posts tagged `recipes` are written as
[recipe tables](https://recipetables.com/) — the merge-table layout from
Cooking for Engineers. Ingredients are rows, ordered by first use; each step is
a column whose cell spans exactly the rows it acts on, so separate components
stay apart until the column where they join and the last cell spans everything.
The shape of the merges is the shape of the recipe.

The tables are not written by hand. A recipe lives in `recipes/<slug>.md` as
Zola front matter followed by the
[Recipe Grid](https://mossblaser.github.io/recipe_grid/tutorial.html)
description language, where the recipe is a tree of steps and their inputs:

```
"Fry a small ladleful at a time in a frying pan"(
    "Mix together in a large mixing bowl"(
        1 egg,
        100g "plain flour",
        300ml milk,
    ),
    "butter, for frying",
)
```

The nesting *is* the table: `build-recipes.py` hands the block to recipe-grid,
which works out the columns and row spans and writes the HTML into
`content/blog/<slug>.md`. Those generated posts are gitignored — the file in
`recipes/` is the source of truth, and **a new recipe needs its generated post
adding to `.gitignore`** or it gets committed alongside its source.

A few things worth knowing when writing one:

- The recipe goes in a ```` ```recipe ```` fenced block. Everything outside the
  fences is ordinary markdown and is passed straight through to Zola, so
  footnotes, links and components all work as they do in any other post — only
  the fenced blocks are compiled. (recipe-grid will also read a plain indented
  code block as a recipe, which is why the fences are worth the noise: an
  indented block is indistinguishable from a footnote's continuation lines.)
- Give no `#` heading: the title comes from the front matter, via the theme.
- A step name containing a comma, a bracket or an apostrophe has to be quoted,
  and so does an ingredient whose name has a comma in it —
  `125g "plain flour, plus extra for rolling"`. Unquoted, the comma reads as an argument
  separator and the rest of the name lands on its own row.
- Leave the quantity outside the quotes (`100g "plain flour"`) so recipe-grid
  recognises the unit and offers the conversions on hover. A quantity it
  cannot parse — a range like `4–5 cloves` — goes inside the quotes and is
  shown verbatim.
- Keep the step names to a word or two — `peel`, `skim`, `dry fry 3–4 min a
  side` — and split a compound instruction into a column each rather than
  writing a sentence in a cell. Passive waits (`cool`, `rest`) and steps the
  merge already implies are better left out entirely. Anything the cell can't
  carry goes in the notes.
- A recipe with enough steps makes a table too wide for the column. Split it
  into named stages rather than letting it scroll: end a block with
  `dough := "mix in"(...)`, then an HTML comment between the fences, then start
  the next block from `dough`. That renders as two stacked tables — the first captioned
  `dough`, the second opening with a `dough` cell linking back to it — and the
  name gives the intermediate the recipe never bothered to name out loud. The
  comment is load-bearing and invisible: with nothing between them the two
  blocks merge back into one wide table, because recipe-grid inlines a
  sub-recipe that is only used once.
- A table that is an aside rather than part of the recipe — the chilli's dried
  beans, say — goes in a ```` ```new-recipe ```` fence instead. That starts a
  fresh namespace, so its names cannot collide with the main recipe's and it
  will not try to merge into it.
- Under the tables, a `**Method**` list carries the instructions in full
  sentences. The table is the shape of the recipe and the method is the prose
  of it; the cells stay terse because the method says the rest. The method text
  is the original prose from before these were tables — worth keeping verbatim
  rather than re-editing it to match the cells.

Anything that will not compress into a cell — a variation, a warning, an
ingredient substitution — goes in a `**Notes**` list under the table.

## Tools

Interactive pages live in `content/tools/`. Each is a Svelte + TypeScript app
in `tools/src/<name>/`, bundled by Vite into one self-contained
`static/tools/<name>.js` and mounted into its page with
`{{ tool(name="<name>") }}`. A new tool also needs its name adding to the
list in `tools/vite.config.ts`.

```sh
cd tools
npm install
npm test          # vitest
npm run check     # svelte-check: types
npm run watch     # rebuild into static/tools/ while `nix run` serves
```

`tools.nix` runs the same check, tests and build in the nix sandbox, so a
failing test fails `nix build` and the deploy. After changing dependencies,
update its `npmDepsHash`:

```sh
nix run nixpkgs#prefetch-npm-deps -- tools/package-lock.json
```

## Drafts

An unfinished post lives in `content/blog/` like any other, with
`draft = true` in its front matter. Zola skips draft pages entirely: they are
not built, so they cannot appear in the homepage listing, `/tags`,
`sitemap.xml`, `atom.xml` or the search index, and there is no URL to leak.

`nix run` serves drafts locally (it passes `--drafts` to `zola serve`), so a
draft is visible while writing and nowhere else. To publish, delete the
`draft = true` line and set the date to the publication date.

## Local preview

```sh
nix run           # serve on http://127.0.0.1:1111 with live reload
nix build         # one-off build into result/
nix flake check   # build, including the tools' type check and tests, and
                  # run build-cv.py's tests
```

Everything comes from the flake, so nothing needs to be installed first.
`nix build` only sees files git tracks, so `git add` a new post or recipe
before building it; `nix run` serves the working tree as it is.

The repo holds only content and config. Five things the site needs are
generated rather than committed, and are gitignored:

- `themes/apollo` — linked from the pinned theme in the Nix store.
- `static/fonts/*.woff2` — 0xProto, compressed from the nixpkgs font package.
  `static/custom.css` declares the `@font-face` rules that point at them.
- `content/blog/<recipe>.md` — compiled from `recipes/` by `build-recipes.py`.
- `static/tools/*.js` — bundled from `tools/` by `tools.nix`.
- `static/files/cv.pdf` — typeset from `content/cv.md` by `build-cv.py`, with
  `cv.css` as its stylesheet.

`prepare-site` in `site.nix` puts them in place, for both `nix build` and
`nix run`, so a preview is built exactly the way the deployed site is.
`nix run` generates them once, at startup: an edit to a recipe or to
`content/cv.md` reaches its generated post or PDF only when it is restarted.

### Bumping the toolchain or theme

`flake.lock` pins nixpkgs (zola, recipe-grid's Python, woff2, the font) and
Apollo. Bump with `nix flake update`, or change the `apollo` rev in
`flake.nix`; any template changes the new zola or theme needs go in the same
commit, and it deploys like any other push. When bumping Apollo, re-copy its
`base.html` into `templates/base.html`, keeping the footer.

## Deploying

Push to `main`. styx builds the site itself: `features/website.nix` in
[chaos.nix](https://github.com/RossRKK/chaos.nix) defines a `website-update`
unit that runs `nix build` on this repo's `main` and swaps the result in
atomically; a timer runs it every five minutes.

```sh
./deploy.sh           # push main, then trigger the build on styx and tail it
./deploy.sh --status  # what's live right now
```

`deploy.sh` reaches styx over the tailnet, so Tailscale has to be up.

Everything the build needs is pinned in this repo's `flake.lock`, so a typo
fix, a zola bump and a theme bump are all just a push — no `nixos-rebuild`.

A failed build leaves the previous one serving — the symlink nginx follows only
moves after `nix build` succeeds. `./deploy.sh` surfaces the failure, and the
state lives in `/var/lib/website` on styx (`a` and `b` the two build slots, each
a link to a built site in the Nix store, `current` the symlink).

The previous Grav (PHP CMS) install is archived on the `archive/full-install` branch.
