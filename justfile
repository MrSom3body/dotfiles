flake := env("NH_FLAKE", justfile_directory())
machine_hostname := shell("hostname -s")

alias b := boot
alias s := switch
alias t := test
alias fl := fix-lanzaboote
alias fh := fix-hyprlock
alias d := deploy

[private]
default:
    @just --list

todo:
    @echo TO-DOs in:
    @rg -g !justfile -C 5 TODO || echo "Everything's done!"


# ---------- dev ---------- #

[group("dev")]
up *inputs:
    #!/usr/bin/env bash
    set -euo pipefail
    cd {{flake}}
    tack update {{inputs}}
    git add .tack
    git commit -m "pins: update {{ if inputs != "" { inputs } else { "" } }}" -- .tack

[group("dev")]
check *args:
    nix flake check {{args}}

# ---------- local ---------- #

[group("local")]
build *args: (builder "build" args)

[group("local")]
test *args: (builder "test" args)

[group("local")]
boot *args: (builder "boot" args)

[group("local")]
switch *args: (builder "switch" args)

[group("local")]
fix-lanzaboote: && boot
    nh clean all -k 3 -K 4d
    sudo rm /boot/EFI/nixos/ -rf

[group("local")]
fix-hyprlock:
    pkill hyprlock || true
    hyprctl --instance 0 'keyword misc:allow_session_lock_restore 1'
    hyprctl --instance 0 'dispatch exec hyprlock'
    pidwait -n hyprlock
    hyprctl --instance 0 'keyword misc:allow_session_lock_restore 0'


# ---------- deploy ---------- #

[group("deploy")]
install hostname ip=hostname:
    #!/usr/bin/env bash
    set -euo pipefail

    KEYS_DIR=$(mktemp -d)
    trap "rm -rf $KEYS_DIR" EXIT

    ssh-keygen -t ed25519 -N "" -f "$KEYS_DIR/ssh_host_ed25519_key" -C "{{hostname}}"
    AGE_KEY=$(ssh-to-age < "$KEYS_DIR/ssh_host_ed25519_key.pub")

    echo ""
    echo "Age public key for {{hostname}}:"
    echo "  $AGE_KEY"
    echo ""
    read -rp "Press Enter to continue..."

    mkdir -p "$KEYS_DIR/etc/ssh"
    mv "$KEYS_DIR/ssh_host_ed25519_key" "$KEYS_DIR/etc/ssh/"
    mv "$KEYS_DIR/ssh_host_ed25519_key.pub" "$KEYS_DIR/etc/ssh/"
    chmod 600 "$KEYS_DIR/etc/ssh/ssh_host_ed25519_key"

    # nixos-anywhere evaluates locally, so patched pins must be in this store
    nix build -f .tack _patched -o .tack/patched

    nix run github:nix-community/nixos-anywhere -- \
        --flake "{{flake}}#{{hostname}}" \
        --target-host "root@{{ip}}" \
        --extra-files "$KEYS_DIR" \
        --generate-hardware-config nixos-generate-config "{{flake}}/modules/hosts/{{hostname}}/hardware-configuration.nix"


[group("deploy")]
deploy hostname *args:
    just builder switch \
        --hostname "{{hostname}}" \
        --target-host "{{hostname}}" \
        {{args}}

[group("deploy")]
deploy-all *args:
    just deploy pandora {{args}}


# ---------- iso ---------- #

[group("iso")]
build-iso iso_name="sanctuary":
    nix-fast-build --skip-cached --flake "{{flake}}#images.{{iso_name}}" --out-link result


# ---------- secrets ---------- #

# Verify all secrets can be decrypted with current keys
[group("secrets")]
check-secrets:
    @echo "Checking secrets..."
    @fd -e yaml -e env -e json . secrets -x sh -c 'sops --decrypt "$1" > /dev/null && echo "  OK  $1" || echo "  FAIL  $1"' -- {}

# Re-encrypt all secrets with current keys from .sops.yaml (run after adding/removing a host key)
[group("secrets")]
rotate-secrets: check-secrets
    @echo "Rotating secrets..."
    @fd -e yaml -e env -e json . secrets -x sops updatekeys -y {}
    @echo "Done. Commit the updated secret files."


# ---------- others ---------- #

[group("others")]
builder mode *args:
    tack materialize
    nh os {{mode}} {{args}}
