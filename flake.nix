# www.rosskelso.com, built entirely from this repo: the toolchain (zola,
# recipe-grid, woff2, the 0xProto font) and the Apollo theme are locked here in
# flake.lock, so a toolchain bump and the template changes it needs land in one
# commit.
#
#   nix build        the built site, in ./result
#   nix run          `zola serve --drafts` on the working tree, with live reload
#   nix flake check  build the site, running the tools' type check and tests
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    # templates/base.html copies this commit's base.html: re-copy it, keeping
    # the footer, when bumping.
    apollo = {
      url = "github:not-matthias/apollo/31e30e27638aa68394d8625e5c49ad3b8310bf65";
      flake = false;
    };
  };

  outputs = { self, nixpkgs, apollo }:
    let
      forAllSystems = f: nixpkgs.lib.genAttrs [ "x86_64-linux" "aarch64-linux" ]
        (system: f (import ./site.nix { pkgs = nixpkgs.legacyPackages.${system}; inherit apollo; }));
    in
    {
      packages = forAllSystems (site: { default = site.build; });
      apps = forAllSystems (site: {
        default = { type = "app"; program = "${site.serve}/bin/serve-site"; };
      });
      checks = forAllSystems (site: { default = site.build; });
    };
}
