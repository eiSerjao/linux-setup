#!/usr/bin/env bash

declare -Ar apt_vendor_uri=(
    [vscode]='https://packages.microsoft.com/repos/code'
    [dbeaver]='https://dbeaver.io/debs/dbeaver-ce'
    [brave]='https://brave-browser-apt-release.s3.brave.com'
)
declare -Ar apt_vendor_key=(
    [vscode]='https://packages.microsoft.com/keys/microsoft.asc'
    [dbeaver]='https://dbeaver.io/debs/dbeaver.gpg.key'
    [brave]='https://brave-browser-apt-release.s3.brave.com/brave-browser-archive-keyring.gpg'
)
declare -Ar apt_vendor_key_hash=(
    [vscode]='2fa9c05d591a1582a9aba276272478c262e95ad00acf60eaee1644d93941e3c6'
    [dbeaver]='4ed8026c636015491be5abd7fc69fc31c9f2626f0d0e4655873e546f5fab7d60'
    [brave]='c85e85aa3d1783ffaa649ee8dbbc22af7f87192d304602d37e3018226b394788'
)
declare -A apt_vendor_file=(
    [vscode]='/etc/apt/sources.list.d/vscode.sources'
    [dbeaver]='/etc/apt/sources.list.d/linux-setup-dbeaver.sources'
    [brave]='/etc/apt/sources.list.d/brave-browser-release.sources'
)
apt_indices_current=0

apt_installed_version() {
    local info
    info=$(dpkg-query -W -f='${Status}\t${Version}\n' -- "$1" 2>/dev/null) || return 1
    if [[ $info =~ ^[a-z]+[[:space:]]ok[[:space:]]installed$'\t'([0-9][A-Za-z0-9.+:~_-]*)$ ]]; then
        printf '%s\n' "${BASH_REMATCH[1]}"
        return 0
    fi
    return 1
}

apt_installed_postgresql() {
    local name status version
    while IFS=$'\t' read -r name status version; do
        if [[ $name =~ ^postgresql(-client)?-[0-9]+$ && $status == *' ok installed' &&
              $version =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]]; then
            printf '%s %s\n' "$name" "$version"
            return 0
        fi
    done < <(dpkg-query -W -f='${Package}\t${Status}\t${Version}\n' -- "$1" 2>/dev/null)
    return 1
}

apt_official_candidate() {
    local package=$1 vendor=$2
    apt_cache_local policy -- "$package" |
        LC_ALL=C awk -v vendor="$vendor" -v uri="${apt_vendor_uri[${vendor:-distribution}]:-}" '
            $1 == "Candidate:" { candidate = $2 }
            $1 == "***" { selected = ($2 == candidate) }
            NF == 2 && $2 ~ /^-?[0-9]+$/ { selected = ($1 == candidate) }
            selected && $NF == "Packages" {
                source = $2
                sub(/\/$/, "", source)
                if ((vendor == "vscode" || vendor == "brave") && source == uri && $3 == "stable/main")
                    approved = 1
                else if (vendor == "dbeaver" && source == uri)
                    approved = 1
                else if (vendor == "" &&
                    (source ~ /^https?:\/\/((([a-z][a-z]\.)?archive|security)\.ubuntu\.com\/ubuntu|apt\.pop-os\.org\/(ubuntu|release))$/) &&
                    $3 ~ /^resolute(-updates|-security|-backports)?\/(main|universe|restricted|multiverse)$/)
                    approved = 1
                else
                    foreign = 1
            }
            END {
                if (approved && !foreign && candidate ~ /^[0-9][A-Za-z0-9.+:~_-]*$/)
                    print candidate
                else
                    exit 1
            }'
}

apt_cache_local() {
    LC_ALL=C apt-cache -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= "$@" 2>/dev/null
}

apt_refresh() {
    if (( ! apt_indices_current )); then
        sudo apt-get -o APT::Update::Error-Mode=any \
            -o Acquire::AllowInsecureRepositories=false \
            -o Acquire::AllowDowngradeToInsecureRepositories=false update || return
        apt_indices_current=1
    fi
}

apt_install_package() {
    sudo env DEBIAN_FRONTEND=noninteractive apt-get \
        -o APT::Get::AllowUnauthenticated=false -o Dpkg::Options::=--force-confold \
        install -y --no-install-recommends --no-remove "$1"
}

download_verified() {
    /usr/lib/apt/apt-helper -o Acquire::Retries=1 -o Acquire::https::Timeout=30 \
        download-file "$@"
}

apt_download_key() {
    download_verified "$@"
}

apt_vendor_source() {
    local vendor=$1 key=$2
    printf 'Types: deb\nURIs: %s\nArchitectures: amd64\n' "${apt_vendor_uri[$vendor]}"
    if [[ $vendor != dbeaver ]]; then
        printf 'Suites: stable\nComponents: main\n'
    else
        printf 'Suites: /\n'
    fi
    printf 'Signed-By:\n'
    if [[ $vendor == brave ]]; then
        printf ' %s\n .\n' '-----BEGIN PGP PUBLIC KEY BLOCK-----'
        base64 -w 64 -- "$key" | sed 's/^/ /' || return
        printf ' %s\n' '-----END PGP PUBLIC KEY BLOCK-----'
    else
        sed -e 's/\r$//' -e 's/^$/./' -e 's/^/ /' "$key"
    fi
}

apt_publish_source() {
    local input=$1 target=$2 staged rc=0
    staged=$(sudo mktemp /etc/apt/sources.list.d/.linux-setup.XXXXXXXX) || return
    sudo install -m 0644 -- "$input" "$staged" && sudo ln -T -- "$staged" "$target" || rc=$?
    sudo rm -f -- "$staged" || { (( rc )) || rc=1; }
    return "$rc"
}

apt_prepare_vendor() {
    local vendor=$1 uri indexes filename
    uri=${apt_vendor_uri[$vendor]}
    filename=${apt_vendor_file[$vendor]}
    # O próprio APT expande a variável URI em cada registro.
    # shellcheck disable=SC2016
    indexes=$(apt-get indextargets --no-release-info --format '$(URI)') || return
    if [[ $vendor != dbeaver && $indexes == *"$uri/dists/stable/"* ||
          $vendor == dbeaver && $indexes == *"$uri/Packages"* ]]; then
        return 0
    fi
    if [[ -e $filename || -L $filename ]]; then
        error "A fonte existente em $filename foi preservada. Revise a configuração APT."
        return 1
    fi

    # O diretório temporário e o arquivo de publicação só existem após o consentimento.
    (
        local work
        work=$(mktemp -d) || exit
        trap 'rm -rf -- "$work"' EXIT
        apt_download_key "${apt_vendor_key[$vendor]}" "$work/key.asc" \
            "SHA256:${apt_vendor_key_hash[$vendor]}" || exit
        apt_vendor_source "$vendor" "$work/key.asc" > "$work/vendor.sources" || exit
        apt_publish_source "$work/vendor.sources" "$filename"
    ) || return
    apt_indices_current=0
}
