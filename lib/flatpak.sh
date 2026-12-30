#!/usr/bin/env bash

readonly FLATHUB_DESCRIPTOR=https://dl.flathub.org/repo/flathub.flatpakrepo
readonly FLATHUB_DESCRIPTOR_HASH=3371dd250e61d9e1633630073fefda153cd4426f72f4afa0c3373ae2e8fea03a

flatpak_installation_path() {
    if [[ $1 == user ]]; then
        printf '%s/flatpak\n' "${XDG_DATA_HOME:-$HOME/.local/share}"
    else
        printf '/var/lib/flatpak\n'
    fi
}

flatpak_remote_state() {
    local path
    path=$(flatpak_installation_path "$1")
    [[ -r $path/repo/config ]] || return 1
    awk '
        /^\[/ { within = ($0 == "[remote \"flathub\"]"); if (within) seen = 1 }
        within && /^url=https:\/\/(dl\.)?flathub\.org\/repo\/?$/ { official = 1 }
        within && /^gpg-verify=true$/ { verified = 1 }
        within && /^(xa\.disable=true|gpg-verify-summary=false)$/ { invalid = 1 }
        END {
            if (!seen) exit 1
            if (!official || !verified || invalid) exit 2
        }
    ' "$path/repo/config"
}

flatpak_installed() {
    local app_id=$1 scope path active version
    for scope in user system; do
        path=$(flatpak_installation_path "$scope")
        for active in "$path/app/$app_id/x86_64/"*/active/metadata; do
            [[ -f $active ]] || continue
            version=$(flatpak info "--$scope" --show-version "$app_id" 2>/dev/null) || version=
            if [[ $version =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]]; then
                printf 'Flatpak %s (%s)\n' "$version" "$scope"
            else
                printf 'Flatpak existente (%s), versão indisponível\n' "$scope"
            fi
            return 0
        done
    done
    return 1
}

flatpak_add_flathub() (
    local work rc=0
    flatpak_remote_state user || rc=$?
    case "$rc" in
        0) exit 0 ;;
        1) ;;
        *) error 'Flathub do usuário tem configuração conflitante. Revise URL e verificação GPG.'; exit 1 ;;
    esac
    work=$(mktemp -d) || exit
    trap 'rm -rf -- "$work"' EXIT
    download_verified "$FLATHUB_DESCRIPTOR" "$work/flathub.flatpakrepo" "SHA256:$FLATHUB_DESCRIPTOR_HASH" || exit
    flatpak remote-add --user --if-not-exists flathub "$work/flathub.flatpakrepo"
)
