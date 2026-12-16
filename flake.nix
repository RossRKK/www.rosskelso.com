# Toolchain and theme are locked here so a bump and the template changes it
# needs land in one commit.
{
  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-26.11";
    # templates/base.html is this rev's base.html plus a footer; re-copy it when bumping.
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
      # So `nix flake check` builds the site, running the tools' type check and
      # tests, and runs build-cv.py's tests.
      checks = forAllSystems (site: { default = site.build; cv = site.cvTests; });
    };
}
