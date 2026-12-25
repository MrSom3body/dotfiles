{
  self,
  lib,
  inputs,
  ...
}:
let
  runners = {
    x86_64-linux = "ubuntu-latest";
    aarch64-linux = "ubuntu-24.04-arm";
  };

  nixosHosts = lib.mapAttrsToList (
    name: config:
    let
      hostPlatform = config.pkgs.stdenv.hostPlatform.system;
    in
    {
      hostname = name;
      output = "nixosConfigurations.${name}.config.system.build.toplevel";
      inherit hostPlatform;
      runsOn = runners.${hostPlatform};
    }
  ) self.nixosConfigurations or { };

  flakeRef = "git+file:.";

  checkPlatforms =
    nixosHosts
    |> map (c: {
      inherit (c) runsOn hostPlatform;
    })
    |> lib.unique;

  actions = {
    checkout = "actions/checkout@3d3c42e5aac5ba805825da76410c181273ba90b1"; # v7.0.1
    nothing-but-nix = "wimpysworld/nothing-but-nix@b2574ec1cf1462bee0a34de0fb6ff11ad3c43cb2"; # v12
    install-nix-action = "cachix/install-nix-action@f0447bf06aa65bf41cbcb8dc59be1676534b620c"; # v32.1.1
    cachix = "cachix/cachix-action@982fc1dcbd6f7b2fc2fffb14df5755bd482f4a1d"; # v18
    paths-filter = "dorny/paths-filter@ceb8a2b8f2d89434be7ff52d3de7ec3738c5cc9d"; # v4.0.3
    nix-diff-action = "natsukium/nix-diff-action@98f606826342376a063160500a3ebf8664d933e9"; # v1.2.1
    alls-green = "re-actors/alls-green@b5b5b37504aa4183270bd3d855c52a67f212be35"; # v1.3.0
    upload-artifact = "actions/upload-artifact@cf430e030ddbb5b0abf93d22962f4752f3646cd9"; # v7.0.2
    action-gh-release = "softprops/action-gh-release@4b16ca36ffa01f3b44351ceb81325d21f48602d5"; # v3.1.1
    download-artifact = "actions/download-artifact@9000827ccba6bdab643e8b6fd33ac0654aef8333"; # v8.0.2
    create-pull-request = "peter-evans/create-pull-request@197560e40247a4a511e4a792e6dbcfbcabd37b03"; # v8.1.4
    create-github-app-token = "actions/create-github-app-token@acaece7d8da19e4b5d04e168913c70a76932682e"; # v3.5.0
  };

  steps = {
    checkout = {
      name = "Checkout";
      uses = actions.checkout;
      "with" = {
        fetch-depth = 0;
        token = "\${{ secrets.GITHUB_TOKEN }}";
      };
    };
    pathsFilter = {
      id = "filter";
      uses = actions.paths-filter;
      "with" = {
        base = "\${{ github.ref_name }}";
        predicate-quantifier = "some-with-excludes";
        filters = ''
          needs_ci:
            - '**'
            - '!**.md'
            - '!.github/assets/**'
            - '!walls/**'
            - '!LICENSE'
        '';
      };
    };
    purge = {
      name = "Purge non-Nix files";
      uses = actions.nothing-but-nix;
      "with".hatchet-protocol = "rampage";
    };
    installNix = {
      name = "Install Nix";
      uses = actions.install-nix-action;
      "with" = {
        github_access_token = "\${{ secrets.GITHUB_TOKEN }}";
        extra_nix_config = ''
          always-allow-substitutes = true
          builders-use-substitutes = true
          max-jobs = auto
          experimental-features = nix-command flakes pipe-operators
        '';
      };
    };
    cachix = {
      name = "Setup Cachix";
      uses = actions.cachix;
      "with" = {
        name = "som3cache";
        authToken = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
        extraPullNames = "nix-community";
      };
    };
    materialize = {
      name = "Materialize patched pins";
      run = "nix build -f .tack _patched -o .tack/patched";
    };
    materializeBase = {
      name = "Materialize patched pins (base)";
      run = ''
        base="$RUNNER_TEMP/tack-base"
        mkdir -p "$base"
        git archive "origin/''${GITHUB_BASE_REF:-main}" .tack | tar -x -C "$base"
        nix build -f "$base/.tack" _patched -o "$RUNNER_TEMP/patched-base"
      '';
    };
    nixFastBuild = flakeAttr: {
      name = "Nix build";
      run = ''
        nix develop --command -- nix-fast-build \
          --no-nom \
          --skip-cached \
          --retries=3 \
          --cachix-cache som3cache \
          --out-link result \
          --flake="${flakeRef}#${flakeAttr}"
      '';
      env.CACHIX_AUTH_TOKEN = "\${{ secrets.CACHIX_AUTH_TOKEN }}";
    };
    uploadArtifacts = data: {
      name = "Upload artifacts";
      uses = actions.upload-artifact;
      "with" = data;
    };
    downloadArtifacts = data: {
      name = "Download artifacts";
      uses = actions.download-artifact;
      "with" = data;
    };
    generateAppToken = {
      name = "Generate App Token";
      id = "app-token";
      uses = actions.create-github-app-token;
      "with" = {
        client-id = "\${{ secrets.APP_ID }}";
        private-key = "\${{ secrets.APP_PRIVATE_KEY }}";
      };
    };
    createPullRequest = data: {
      name = "Create PR";
      uses = actions.create-pull-request;
      id = "create-pr";
      "with" = {
        token = "\${{ steps.app-token.outputs.token }}";
        delete-branch = true;
      }
      // data;
    };
    automerge = pr: {
      name = "Auto Merge PR (\${{ ${pr} }})";
      env.GH_TOKEN = "\${{ steps.app-token.outputs.token }}";
      run = ''
        if [ -n "''${{ ${pr} }}" ]; then
          gh pr merge --auto --rebase ''${{ ${pr} }}
        fi
      '';
    };
  };

  commonSteps = [
    steps.checkout
    steps.purge
    steps.installNix
    steps.cachix
    steps.materialize
  ];
in
{
  imports = [ inputs.actions-nix.flakeModules.default ];
  flake.actions-nix = {
    pre-commit.enable = true;
    defaultValues = {
      jobs = {
        runs-on = runners.x86_64-linux;
      };
    };
    workflows = {
      ".github/workflows/ci.yaml" = {
        name = "CI";
        on = {
          push.branches = [
            "main"
            "testing-*"
          ];
          pull_request = { };
          workflow_dispatch = { };
        };

        concurrency = {
          group = "ci-\${{ github.head_ref || github.ref_name }}";
          cancel-in-progress = "\${{ github.event_name == 'pull_request' }}";
        };

        jobs = {
          changes = {
            name = "Check for changed files";
            runs-on = "ubuntu-latest";
            outputs.needs_ci = "\${{ steps.filter.outputs.needs_ci }}";
            steps = [
              steps.checkout
              steps.pathsFilter
            ];
          };

          flake-check = {
            name = "Flake check (\${{ matrix.systems.hostPlatform }})";
            needs = [ "changes" ];
            "if" =
              "\${{ needs.changes.outputs.needs_ci == 'true' || github.event_name == 'workflow_dispatch' }}";
            strategy = {
              fail-fast = false;
              matrix.systems = checkPlatforms;
            };
            runs-on = "\${{ matrix.systems.runsOn }}";
            steps = commonSteps ++ [
              {
                name = "nix flake check";
                run = "nix flake check '${flakeRef}'";
              }
              {
                name = "nix flake show";
                run = "nix flake show '${flakeRef}'";
              }
            ];
          };

          build = {
            name = "Build \${{ matrix.attrs.hostname }} (\${{ matrix.attrs.hostPlatform }})";
            needs = [ "changes" ];
            "if" =
              "\${{ needs.changes.outputs.needs_ci == 'true' || github.event_name == 'workflow_dispatch' }}";
            strategy = {
              fail-fast = false;
              matrix.attrs = nixosHosts;
            };
            runs-on = "\${{ matrix.attrs.runsOn }}";
            steps = commonSteps ++ [ (steps.nixFastBuild "\${{ matrix.attrs.output }}") ];
          };

          check = {
            name = "All checks";
            needs = [
              "changes"
              "flake-check"
              "build"
            ];
            "if" = "always()";
            steps = [
              {
                uses = actions.alls-green;
                "with" = {
                  jobs = "\${{ toJSON(needs) }}";
                  allowed-skips = "flake-check, build";
                };
              }
            ];
          };
        };
      };

      ".github/workflows/diff.yaml" = {
        name = "Diff";
        on = {
          pull_request.paths = [
            ".tack/pins.lock.json"
            ".tack/pins.toml"
          ];
          workflow_dispatch = { };
        };

        concurrency = {
          group = "diff-\${{ github.head_ref || github.ref_name }}";
          cancel-in-progress = "\${{ github.event_name == 'pull_request' }}";
        };

        jobs = {
          generate-diffs = {
            name = "Generate Diff (\${{ matrix.attrs.hostname }})";
            runs-on = "\${{ matrix.attrs.runsOn }}";
            permissions.contents = "read";
            strategy = {
              fail-fast = false;
              matrix.attrs = nixosHosts;
            };
            steps = commonSteps ++ [
              steps.materializeBase
              {
                name = "Generate diff (\${{ matrix.attrs.hostname }})";
                uses = actions.nix-diff-action;
                "with" = {
                  mode = "diff-only";
                  attributes = ''
                    - displayName: ''${{ matrix.attrs.hostname }}
                      attribute: ''${{ matrix.attrs.output }}
                  '';
                };
              }
            ];
          };
          post-diff-comment = {
            name = "Post comment";
            needs = [ "generate-diffs" ];
            permissions = {
              actions = "read";
              pull-requests = "write";
            };
            steps = [
              {
                name = "Post diff comment";
                uses = actions.nix-diff-action;
                "with".mode = "comment-only";
              }
            ];
          };
        };
      };

      ".github/workflows/iso-build.yaml" = {
        name = "ISO Build";
        on = {
          schedule = [ { cron = "0 0 * * mon"; } ];
          workflow_dispatch = { };
        };

        jobs = {
          build-images = {
            name = "Build ISO (\${{ matrix.image }})";
            strategy.matrix.image = [ "sanctuary" ];
            steps = commonSteps ++ [
              (steps.nixFastBuild "images.\${{ matrix.image }}")
              {
                name = "Copy ISO to root dir";
                run = "cp result-*/iso/*.iso .";
              }
              (steps.uploadArtifacts {
                name = "\${{ matrix.image }}-iso-image";
                path = "*.iso";
              })
            ];
          };
          publish-images = {
            name = "Publish ISOs";
            needs = [ "build-images" ];
            permissions.contents = "write";
            env.GITHUB_TOKEN = "\${{ secrets.GITHUB_TOKEN }}";
            steps = [
              (steps.downloadArtifacts { merge-multiple = true; })
              {
                name = "Generate date";
                id = "get-date";
                run = ''echo "date=$(date +'%Y-%m-%d-%H%M%S')" >> "''${GITHUB_OUTPUT}"'';
              }
              {
                name = "Generate checksums";
                run = "sha256sum *.iso > checksums.txt";
              }
              {
                name = "Create release";
                uses = actions.action-gh-release;
                "with" = {
                  name = "🛠  Weekly ISO Release — \${{ steps.get-date.outputs.date }}";
                  tag_name = "iso-\${{ steps.get-date.outputs.date }}";
                  files = ''
                    *.iso
                    checksums.txt
                  '';
                  body = ''
                    > [!CAUTION]
                    > These ISOs have my public keys added. This means I can SSH into them without any password.

                    These ISOs are built straight from my NixOS configs in [MrSom3body/dotfiles](https://github.com/MrSom3body/dotfiles) and meant **only** for me to be able to just plug these in and run `nixos-anywhere`.

                    ## 📦 What’s inside

                    | Image         | Purpose                                      |
                    | ------------- | -------------------------------------------- |
                    | **sanctuary** | ISO to install NixOS with my public SSH keys |

                    ## 🔒 Verify checksum

                    ```bash
                    sha256sum -c checksums.txt
                    ```
                  '';
                };
              }
            ];
          };
        };
      };

      ".github/workflows/topology-update.yaml" = {
        name = "Topology Update";
        on = {
          schedule = [ { cron = "0 0 1,15 * *"; } ];
          workflow_dispatch = { };
        };

        jobs = {
          update-topology = {
            steps = commonSteps ++ [
              steps.generateAppToken
              {
                name = "Build topology";
                run = "nix build .#topology.x86_64-linux.config.output";
              }
              {
                name = "Generate WebP";
                run = "nix run nixpkgs#librsvg -- -o .github/assets/topology.webp ./result/main.svg";
              }
              (steps.createPullRequest {
                commit-message = "assets: update topology image";
                title = "assets: update topology image";
                body = "This PR updates the network topology image generated from the latest Nix configuration.";
                labels = ''
                  automated
                '';
              })
              (steps.automerge "steps.create-pr.outputs.pull-request-number")
            ];
          };
        };
      };

      ".github/workflows/update-pins.yaml" = {
        name = "Update pins";
        on = {
          schedule = [ { cron = "0 3 * * *"; } ];
          workflow_dispatch = { };
        };

        concurrency = {
          group = "update-pins";
          cancel-in-progress = false;
        };

        jobs.update-pins = {
          steps = commonSteps ++ [
            steps.generateAppToken
            {
              name = "Update pins";
              run = "nix develop --command tack update";
              env.GH_TOKEN = "\${{ secrets.GITHUB_TOKEN }}";
            }
            {
              name = "Regenerate workflows";
              run = "nix run .#render-workflows";
            }
            (steps.createPullRequest {
              branch = "update-pins";
              commit-message = "pins: update";
              title = "pins: update";
              body = "This PR updates the tack pins in `.tack/pins.lock.json`.";
              add-paths = ''
                .tack/pins.lock.json
                .github/workflows/*
              '';
              labels = ''
                dependencies
                automated
              '';
            })
            (steps.automerge "steps.create-pr.outputs.pull-request-number")
          ];
        };
      };

      ".github/workflows/regenerate-workflows.yaml" = {
        name = "Regenerate workflows";
        on = {
          pull_request.paths = [ "modules/flake/actions.nix" ];
          workflow_dispatch = { };
        };

        permissions = {
          contents = "write";
          pull-requests = "write";
        };

        jobs.regenerate = {
          # Only run for Renovate PRs or manual dispatch
          "if" = "github.actor == 'renovate[bot]' || github.event_name == 'workflow_dispatch'";
          steps = [
            steps.generateAppToken
            (
              steps.checkout
              // {
                "with" = {
                  ref = "\${{ github.head_ref || github.ref_name }}";
                  token = "\${{ steps.app-token.outputs.token }}";
                  fetch-depth = 2;
                };
              }
            )
            steps.installNix
            steps.cachix
            steps.materialize
            {
              name = "Regenerate workflows";
              run = "nix run .#render-workflows";
            }
            {
              name = "Amend commit with regenerated workflows";
              run = ''
                git config user.name "mrsom3body-bot[bot]"
                git config user.email "261862837+MrSom3body-Bot[bot]@users.noreply.github.com"
                git add .github/workflows/
                git diff --staged --quiet || git commit --amend --no-edit
                git push --force-with-lease
              '';
            }
            (steps.automerge "github.event.pull_request.number")
          ];
        };
      };
    };
  };
}
