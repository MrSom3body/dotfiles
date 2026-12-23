{ inputs, ... }:
let
  comin = inputs.comin.overlays.default;
  nix-topology = inputs.nix-topology.overlays.default;

  modifications =
    final: prev:
    # let
    #   overrideIfOlder =
    #     pkg: expectedVersion: overrideArgs:
    #     let
    #       noOverride = final.lib.versionAtLeast pkg.version expectedVersion;
    #     in
    #     final.lib.warnIf noOverride ''
    #       ${pkg.pname or pkg.name} >= ${expectedVersion} is now in nixpkgs, the override can be removed.
    #     '' (if noOverride then pkg else pkg.overrideAttrs overrideArgs);
    # in
    {
      # TODO remove when https://github.com/helix-editor/helix/issues/16347 gets fixed
      helix = inputs.helix.packages.${final.stdenv.hostPlatform.system}.default.override {
        grammarOverlays = [
          (_final: previous: {
            perl = previous.perl.overrideAttrs (_old: {
              version = "aa5600c8df1eb9ed111db72e20c741dd73ec336a";
              src = fetchTree {
                type = "github";
                owner = "tree-sitter-perl";
                repo = "tree-sitter-perl";
                rev = "aa5600c8df1eb9ed111db72e20c741dd73ec336a";
              };
            });
          })
        ];
      };

      obsidian = prev.obsidian.overrideAttrs (oldAttrs: {
        postInstall = (oldAttrs.postInstall or "") + ''
          wrapProgram $out/bin/obsidian \
            --prefix PATH : ${final.lib.makeBinPath [ final.pandoc ]}
        '';
      });
    };

  stable-packages = final: _prev: {
    stable = import inputs.nixpkgs-stable {
      inherit (final.stdenv.hostPlatform) system;
      config.allowUnfree = true;
    };
  };
in
{
  flake.overlays = {
    default = inputs.nixpkgs.lib.composeManyExtensions [
      comin
      nix-topology
      modifications
      stable-packages
    ];

    inherit
      comin
      nix-topology
      modifications
      stable-packages
      ;
  };
}
