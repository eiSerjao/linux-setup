#!/usr/bin/env bash
set -eu

root=${FAKE_APT_ROOT:?}
case "${0##*/}" in
    dpkg-deb)
        case "$3" in
            Package) filename=${2##*/}; printf '%s\n' "${filename%.deb}" ;;
            Architecture) printf '%s\n' "${FAKE_DEB_ARCH:-amd64}" ;;
            Version) cat -- "$2" ;;
            *) exit 93 ;;
        esac
        ;;
    flatpak)
        case "$1" in
            info) printf '1.2.3\n' ;;
            remote-add)
                printf '%s\n' "$*" >> "$root/flatpak-calls"
                mkdir -p "$XDG_DATA_HOME/flatpak/repo"
                printf '%s\n' '[remote "flathub"]' 'url=https://dl.flathub.org/repo/' \
                    'gpg-verify=true' 'gpg-verify-summary=true' > "$XDG_DATA_HOME/flatpak/repo/config"
                ;;
            install)
                printf '%s\n' "$*" >> "$root/flatpak-calls"
                path="$XDG_DATA_HOME/flatpak/${!#}/active"
                mkdir -p "$path"
                : > "$path/metadata"
                ;;
            *) exit 94 ;;
        esac
        ;;
    *) exit 96 ;;
esac
