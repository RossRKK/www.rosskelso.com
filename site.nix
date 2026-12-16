# How the site is built, for flake.nix. The repo commits only content and
# config; prepare-site puts the generated parts of the tree (theme, webfonts,
# tool scripts, recipe posts) in place, and both the sandboxed build and the
# local preview run it, so the two cannot drift.
{ pkgs, apollo }:

let
  inherit (pkgs) lib;

  recipeGrid = import ./recipe-grid.nix { inherit pkgs; };

  tools = import ./tools.nix { inherit pkgs; };

  # static/custom.css points its @font-face rules at these.
  fonts = pkgs.runCommand "0xproto-woff2" { nativeBuildInputs = [ pkgs.woff2 ]; } ''
    mkdir "$out"
    for w in Regular Bold; do
      cp ${pkgs._0xproto}/share/fonts/truetype/0xProto-"$w".ttf "$out/"
      # woff2_compress writes beside its input; keep only the .woff2.
      woff2_compress "$out/0xProto-$w.ttf"
      rm "$out/0xProto-$w.ttf"
    done
  '';

  # Run from the site root. Copies rather than links fonts and tools so they
  # are writable: `npm run watch` in tools/ rebuilds over static/tools/.
  prepare = pkgs.writeShellApplication {
    name = "prepare-site";
    runtimeInputs = [ recipeGrid pkgs.coreutils ];
    text = ''
      # It deletes and rewrites paths relative to the working directory.
      if [ ! -f build-recipes.py ] || [ ! -f config.toml ]; then
        echo "prepare-site: run from the www.rosskelso.com repo root" >&2
        exit 1
      fi
      mkdir -p themes
      rm -rf themes/apollo static/fonts static/tools
      ln -s ${apollo} themes/apollo
      cp -r --no-preserve=mode ${fonts} static/fonts
      cp -r --no-preserve=mode ${tools} static/tools
      python3 build-recipes.py
    '';
  };
in
{
  build = pkgs.stdenvNoCC.mkDerivation {
    name = "www.rosskelso.com";
    src = lib.fileset.toSource {
      root = ./.;
      fileset = lib.fileset.unions [
        ./config.toml
        ./content
        ./static
        ./templates
        ./recipes
        ./build-recipes.py
      ];
    };
    # zola builds load_data's HTTPS client at startup and panics without CA
    # certificates, even though the site loads nothing remote.
    nativeBuildInputs = [ prepare pkgs.zola pkgs.cacert ];
    buildPhase = ''
      runHook preBuild
      prepare-site
      zola build --output-dir "$out"
      runHook postBuild
    '';
    dontInstall = true;
    # The output is a static site; fixup only rewrites binaries and shebangs.
    dontFixup = true;
  };

  # Drafts are served so a work in progress is previewable; the build skips them.
  serve = pkgs.writeShellApplication {
    name = "serve-site";
    runtimeInputs = [ prepare pkgs.zola ];
    text = ''
      prepare-site
      zola serve --drafts "$@"
    '';
  };
}
