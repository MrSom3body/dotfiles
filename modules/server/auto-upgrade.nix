{ inputs, ... }: {
  flake.modules.nixos.server =
    {
      config,
      lib,
      pkgs,
      ...
    }:
    let
      cfg = config.services.comin;
      repo = "/var/lib/comin/repository";
      gcroots = "/nix/var/nix/gcroots/tack-patched";
      # the refs comin fetches into its repository, for every remote and branch
      refs = lib.concatMap (
        remote:
        map (branch: "refs/remotes/${remote.name}/${branch.name}") [
          remote.branches.main
          remote.branches.testing
        ]
      ) cfg.remotes;
    in
    {
      imports = [ inputs.comin.nixosModules.comin ];
      services.comin = {
        enable = true;
        grpc.unix_socket_group = "wheel";
        remotes = [
          {
            name = "origin";
            url = "https://github.com/MrSom3body/dotfiles.git";
          }
        ];
      };

      # tack locks patched pins as store paths that only exist where they were
      # materialized, and nix never substitutes them, so comin's evaluation on
      # this host fails. whenever comin fetches, materialize them from the
      # fetched .tack (substituted if cached, patched locally otherwise), and
      # restart comin if that was needed, since it evaluates a commit only once
      systemd = {
        paths.tack-materialize = {
          wantedBy = [ "multi-user.target" ];
          pathConfig.PathChanged = map (remote: "${repo}/refs/remotes/${remote.name}") cfg.remotes;
        };

        services.tack-materialize = {
          description = "Materialize tack's patched pins for comin";
          after = [ "network-online.target" ];
          wants = [ "network-online.target" ];
          path = [
            config.nix.package
            pkgs.git
            pkgs.gnutar
            pkgs.jq
          ];
          serviceConfig.Type = "oneshot";
          script = ''
            git() { command git -c safe.directory='*' -C ${repo} "$@"; }
            heads() { for ref in ${toString refs}; do git rev-parse -q --verify "$ref" || echo none; done; }

            work=$(mktemp -d)
            trap 'rm -rf "$work"' EXIT
            mkdir -p ${gcroots}
            restart=0

            # comin may fetch again while this runs, and that change would not
            # start this unit again, so repeat until the refs stay put
            seen=
            while [ "$(heads)" != "$seen" ]; do
              seen=$(heads)
              for ref in ${toString refs}; do
                name=$(echo "$ref" | tr / -)
                rm -f ${gcroots}/"$name" ${gcroots}/"$name"-*

                # the ref may be missing, or predate tack (like a stale testing branch)
                git cat-file -e "$ref:.tack/pins.lock.json" 2>/dev/null || continue

                dir="$work/$name"
                rm -rf "$dir" && mkdir -p "$dir"
                git archive "$ref" .tack | tar -x -C "$dir" || continue

                paths=$(jq -r '.[] | objects | .patched.path? // empty' "$dir/.tack/pins.lock.json")
                [ -n "$paths" ] || continue

                missing=0
                for path in $paths; do
                  nix-store --check-validity "$path" 2>/dev/null || missing=1
                done

                if nix-build "$dir/.tack" -A _patched -o ${gcroots}/"$name" >/dev/null; then
                  [ "$missing" = 1 ] && restart=1 && echo "materialized patched pins of $ref"
                else
                  echo "failed to materialize patched pins of $ref"
                fi
              done
            done

            if [ "$restart" = 1 ]; then
              echo "restarting comin so it evaluates again"
              systemctl restart comin.service
            fi
          '';
        };
      };
    };
}
