#!/usr/bin/env bash
set -eu

command=${0##*/}
last=${!#}
root=${FAKE_APT_ROOT:?}
case "$command" in
    sudo)
        printf '%s\n' "$*" >> "$root/calls"
        case "$1" in
            mktemp) exec /usr/bin/mktemp -d "$root/privado-XXXXXXXX" ;;
            install) exec /usr/bin/install "${@:2}" ;;
            chmod) exec /usr/bin/chmod "${@:2}" ;;
            rmdir) exec /usr/bin/rmdir "${@:2}" ;;
            sha256sum)
                if [[ ${FAKE_DEB_STAGED_MISMATCH:-0} == 1 ]]; then
                    printf '0  %s\n' "$last"
                else
                    awk '/\.deb SHA256:/{sub(/^SHA256:/,"",$2); hash=$2} END {print hash}' "$root/downloads"
                fi
                exit 0
                ;;
        esac
        exec "$@"
        ;;
    dpkg-query)
        if [[ $last == *'*' ]]; then
            for file in "$root"/installed/$last; do
                [[ -f $file ]] || continue
                printf '%s\tinstall ok installed\t%s\n' "${file##*/}" "$(< "$file")"
            done
        else
            [[ -f $root/installed/$last ]] || exit 1
            printf 'install ok installed\t%s\n' "$(< "$root/installed/$last")"
        fi
        ;;
    apt-get)
        if [[ " $* " == *' indextargets '* ]]; then
            if [[ -f $root/sources/vscode.sources ]]; then
                printf '%s\n' 'https://packages.microsoft.com/repos/code/dists/stable/main/binary-amd64/Packages'
            fi
            if [[ -f $root/sources/linux-setup-dbeaver.sources ]]; then
                printf '%s\n' 'https://dbeaver.io/debs/dbeaver-ce/Packages'
            fi
            if [[ -f $root/sources/brave-browser-release.sources ]]; then
                printf '%s\n' 'https://brave-browser-apt-release.s3.brave.com/dists/stable/main/binary-amd64/Packages'
            fi
        elif [[ $last == update ]]; then
            exit "${FAKE_APT_UPDATE_STATUS:-0}"
        elif [[ " $* " == *' install '* ]]; then
            if [[ $last == /*.deb ]]; then
                package=${last##*/}
                package=${package%.deb}
                version=$(cat -- "$last")
            else
                package=${last%%=*}
                version=${last#*=}
            fi
            [[ $package != "${FAKE_APT_INSTALL_FAIL:-}" ]] || exit 43
            if [[ $package == postgresql ]]; then
                printf '%s\n' 18.6-1ubuntu1 > "$root/installed/postgresql-18"
                printf '%s\n' 18.6-1ubuntu1 > "$root/installed/postgresql-client-18"
            fi
            printf '%s\n' "$version" > "$root/installed/$package"
        else
            exit 95
        fi
        ;;
    apt-cache)
        if [[ ${FAKE_APT_READ_ONLY:-0} == 1 && ( " $* " != *' --no-generate '* || " $* " != *' policy '* ) ]]; then
            printf '%s\n' "$*" >> "$root/cache-mutations"
            exit 97
        fi
        if [[ " $* " == *' show '* ]]; then
            printf 'Installed-Size: 2048\n'
            exit 0
        fi
        source='http://archive.ubuntu.com/ubuntu resolute/main amd64'
        case "$last" in
            git) version=2.53.0-1ubuntu1 ;;
            gh) version=2.46.0-4 ;;
            nodejs) version=22.22.3-1ubuntu1 ;;
            npm) version=9.2.0-1 ;;
            postgresql|postgresql-client) version=18+290ubuntu1 ;;
            code)
                [[ -f $root/sources/vscode.sources ]] || exit 1
                version=1.113.0-1
                source='https://packages.microsoft.com/repos/code stable/main amd64'
                ;;
            dbeaver-ce)
                [[ -f $root/sources/linux-setup-dbeaver.sources ]] || exit 1
                version=26.2.5
                source='https://dbeaver.io/debs/dbeaver-ce'
                ;;
            brave-browser)
                [[ -f $root/sources/brave-browser-release.sources ]] || exit 1
                version=1.89.0
                source='https://brave-browser-apt-release.s3.brave.com stable/main amd64'
                ;;
            *) version=1.0-1 ;;
        esac
        if [[ $last == "${FAKE_APT_MISSING:-}" ]]; then
            printf '%s:\n  Candidate: (none)\n' "$last"
            exit 0
        fi
        if [[ $last == "${FAKE_APT_FOREIGN:-}" ]]; then
            source='https://example.invalid/ubuntu resolute/main amd64'
        fi
        printf '%s:\n  Candidate: %s\n  Version table:\n     %s 500\n        500 %s Packages\n' \
            "$last" "$version" "$version" "$source"
        ;;
    *) exit 96 ;;
esac
