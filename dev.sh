#!/usr/bin/env bash
# Local preview for www.rosskelso.com.
#
# The repo is only content + config: the Apollo theme, the 0xProto webfonts,
# the recipe posts and the tool scripts are generated, not committed (see
# .gitignore). The website-update unit on styx (features/website.nix)
# materialises them before building; this script
# does the same thing locally so `zola serve` sees the tree styx builds from.
#
#   ./dev.sh          set up themes/ + static/fonts/ + recipe posts, then
#                     `zola serve --drafts`
#   ./dev.sh build    set up, then `zola build` into public/
#
# Everything runs through `nix shell`, so no tools need to be installed.
set -euo pipefail
cd "$(dirname "$0")"

# The package set styx builds with: chaos.nix pins nixpkgs to nixos-26.11, so
# that is where `zola` (0.23.6), woff2 and the 0xProto font come from here too.
# Pinned rather than following the local flake registry because zola's
# template engine is not stable across releases — 0.23 replaced Tera 1 with
# Tera 2 and shortcodes with components — so an unpinned nixpkgs can hand you a
# zola that cannot parse these templates, and the failure looks like the site
# being broken rather than the toolchain moving.
# Bump this together with the `nixpkgs` input in chaos.nix's flake.nix.
NIXPKGS="${NIXPKGS:-github:nixos/nixpkgs/nixos-26.11}"

# Apollo commit to check out. Upstream from d452869 ("upgrade to zola 0.23")
# on needs zola 0.23, and templates/base.html is a copy of this commit's
# base.html, so re-copy it when bumping. Bump this together with the `apollo`
# input in chaos.nix's flake.nix.
APOLLO_REV="${APOLLO_REV:-31e30e27638aa68394d8625e5c49ad3b8310bf65}"

# recipe-grid is not in nixpkgs, so it is built from recipe-grid.nix (which
# takes the same pinned nixpkgs) rather than named as an attribute here.
RECIPE_GRID=$(nix build --no-link --print-out-paths --impure \
  --expr "import ./recipe-grid.nix { nixpkgs = builtins.getFlake \"$NIXPKGS\"; }")

# The JS tools in tools/, type-checked, tested and bundled by tools.nix.
TOOLS=$(nix build --no-link --print-out-paths --impure \
  --expr "import ./tools.nix { nixpkgs = builtins.getFlake \"$NIXPKGS\"; }")

nix shell "$NIXPKGS#git" "$NIXPKGS#zola" "$NIXPKGS#woff2" "$RECIPE_GRID" --command bash -euo pipefail -c '
  rev="$1"; cmd="$2"; nixpkgs="$3"; tools="$4"

  if [ ! -d themes/apollo/.git ]; then
    git clone https://github.com/not-matthias/apollo themes/apollo
  fi
  git -C themes/apollo fetch -q origin
  git -C themes/apollo checkout -q "$rev"

  # 0xProto webfonts, built from the nixpkgs font rather than committed as
  # binaries — static/custom.css points its @font-face at these. Mirrors the
  # woff2_compress step in features/website.nix.
  mkdir -p static/fonts
  font=$(nix build --no-link --print-out-paths "$nixpkgs#_0xproto")
  for w in Regular Bold; do
    [ -f "static/fonts/0xProto-$w.woff2" ] && continue
    cp "$font/share/fonts/truetype/0xProto-$w.ttf" static/fonts/
    woff2_compress "static/fonts/0xProto-$w.ttf"
    rm "static/fonts/0xProto-$w.ttf"
  done

  # Recipe posts, compiled from the recipe-grid sources in recipes/ into
  # content/blog/. Regenerated every run: the sources are what is committed,
  # so a stale generated post would otherwise sit there unnoticed.
  python3 build-recipes.py

  # Tool scripts, copied out of the store writable so `npm run watch` in
  # tools/ can rebuild over them while zola serves.
  rm -rf static/tools
  cp -r --no-preserve=mode "$tools" static/tools

  # Posts marked draft = true are never built for the live site; serve them
  # locally so a work in progress is previewable.
  if [ "$cmd" = serve ]; then
    zola serve --drafts
  else
    zola "$cmd"
  fi
' -- "$APOLLO_REV" "${1:-serve}" "$NIXPKGS" "$TOOLS"
