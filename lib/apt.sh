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
apt_sources_file=/etc/apt/sources.list
apt_sources_dir=/etc/apt/sources.list.d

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
    local -a sources=(-o "Dir::Etc::sourcelist=$apt_sources_file" -o "Dir::Etc::sourceparts=$apt_sources_dir")
    if (( ${dry_run:-0} )); then
        # "show" pode descomprimir listas em arquivos anônimos, mesmo sem gravar o cache.
        [[ $1 == policy ]] || return 1
        APT_CONFIG=/dev/null LC_ALL=C apt-cache "${sources[@]}" --no-generate "$@" 2>/dev/null
    else
        APT_CONFIG=/dev/null LC_ALL=C apt-cache "${sources[@]}" -o Dir::Cache::pkgcache= -o Dir::Cache::srcpkgcache= "$@" 2>/dev/null
    fi
}

apt_sources_require_signatures() {
    local file rc
    for file in "$apt_sources_file" "$apt_sources_dir/"*.list "$apt_sources_dir/"*.sources; do
        [[ -f $file ]] || continue
        rc=0
        LC_ALL=C awk '
            function close_stanza() {
                if (weak && !disabled) unsafe = 1
                weak = disabled = 0
            }
            {
                line = tolower($0)
                if (FILENAME ~ /\.sources$/) {
                    if (line ~ /^[[:space:]]*$/) close_stanza()
                    if (line ~ /^enabled:[[:space:]]*(no|false|off|0)[[:space:]]*$/) disabled = 1
                    if (line ~ /^(trusted|allow-insecure|allow-weak|allow-downgrade-to-insecure):/ &&
                        line !~ /:[[:space:]]*(no|false|off|0)[[:space:]]*$/) weak = 1
                } else if (line ~ /^[[:space:]]*deb(-src)?[[:space:]]+\[/) {
                    sub(/^[^[]*\[/, "", line)
                    sub(/\].*$/, "", line)
                    gsub(/[[:space:]]*=[[:space:]]*/, "=", line)
                    count = split(line, options)
                    for (i = 1; i <= count; i++)
                        if (options[i] ~ /^(trusted|allow-insecure|allow-weak|allow-downgrade-to-insecure)=/ &&
                            options[i] !~ /=(no|false|off|0)$/) unsafe = 1
                }
            }
            END { close_stanza(); if (unsafe) exit 2 }
        ' "$file" >/dev/null 2>&1 || rc=$?
        if (( rc )); then
            error 'Uma fonte APT está ilegível ou permite dispensar a verificação de assinaturas. Revise as fontes do sistema.'
            return 1
        fi
    done
}

apt_require_authorization() {
    if [[ ${packages_authorized:-0} != 1 ]]; then
        error 'A operação APT exige a autorização administrativa do plano.'
        return 1
    fi
}

apt_refresh() {
    apt_require_authorization || return
    if (( ! apt_indices_current )); then
        apt_sources_require_signatures || return
        sudo env -u APT_CONFIG apt-get -o APT::Update::Error-Mode=any \
            -o "Dir::Etc::sourcelist=$apt_sources_file" -o "Dir::Etc::sourceparts=$apt_sources_dir" \
            -o Acquire::AllowInsecureRepositories=false \
            -o Acquire::AllowWeakRepositories=false \
            -o Acquire::AllowDowngradeToInsecureRepositories=false update || return
        apt_indices_current=1
    fi
}

apt_install_package() {
    apt_require_authorization && apt_sources_require_signatures || return
    sudo env -u APT_CONFIG DEBIAN_FRONTEND=noninteractive apt-get \
        -o "Dir::Etc::sourcelist=$apt_sources_file" -o "Dir::Etc::sourceparts=$apt_sources_dir" \
        -o APT::Get::AllowUnauthenticated=false -o Acquire::AllowInsecureRepositories=false \
        -o Acquire::AllowWeakRepositories=false -o Acquire::AllowDowngradeToInsecureRepositories=false \
        -o Dpkg::Options::=--force-confold \
        install -y --no-install-recommends --no-remove "$1"
}

apt_install_local_deb() (
    local file=$1 expected=$2 work staged actual
    apt_require_authorization || exit
    work=$(sudo mktemp -d /tmp/linux-setup-deb.XXXXXXXX) || exit
    staged=$work/${file##*/}
    trap 'sudo rm -f -- "$staged"; sudo rmdir -- "$work"' EXIT
    sudo install -m 0644 -- "$file" "$staged" || exit
    actual=$(sudo sha256sum -- "$staged") || exit
    if [[ ${actual%% *} != "$expected" ]]; then
        error 'A cópia protegida do DEB não corresponde ao SHA-256 oficial.'
        exit 1
    fi
    sudo chmod 0755 -- "$work" || exit
    apt_install_package "$staged"
)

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
    local input=$1 target=$2 staged expected actual rc=0
    apt_require_authorization || return
    expected=$(sha256sum < "$input") || return
    staged=$(sudo mktemp /etc/apt/sources.list.d/.linux-setup.XXXXXXXX) || return
    if sudo install -m 0644 -- "$input" "$staged" &&
        actual=$(sudo sha256sum -- "$staged") &&
        [[ ${actual%% *} == "${expected%% *}" ]]; then
        sudo ln -T -- "$staged" "$target" || rc=$?
    else
        error 'A cópia protegida da fonte APT não pôde ser conferida.'
        rc=1
    fi
    sudo rm -f -- "$staged" || { (( rc )) || rc=1; }
    return "$rc"
}

apt_prepare_vendor() {
    local vendor=$1 uri indexes filename index prefix
    apt_require_authorization && apt_sources_require_signatures || return
    uri=${apt_vendor_uri[$vendor]}
    filename=${apt_vendor_file[$vendor]}
    # O próprio APT expande a variável URI em cada registro.
    # shellcheck disable=SC2016
    indexes=$(APT_CONFIG=/dev/null apt-get \
        -o "Dir::Etc::sourcelist=$apt_sources_file" -o "Dir::Etc::sourceparts=$apt_sources_dir" \
        indextargets --no-release-info --format '$(URI)') || return
    prefix=$uri/dists/stable/
    if [[ $vendor == dbeaver ]]; then
        prefix=$uri/Packages
    fi
    while IFS= read -r index; do
        if [[ $index == "$prefix"* ]]; then
            return 0
        fi
    done <<< "$indexes"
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
