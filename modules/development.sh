#!/usr/bin/env bash

development_ids=(
    dev-git dev-gh dev-build-essential dev-vscode dev-dotnet dev-nodejs dev-npm
    dev-python dev-pip dev-venv dev-docker dev-compose dev-shellcheck dev-bats
    dev-curl dev-wget dev-jq dev-postgresql dev-psql dev-dbeaver
)
declare -A module_label module_dependencies module_steps step_description step_check step_apply step_privileged
module_ids+=(desenvolvimento "${development_ids[@]}")
module_label[desenvolvimento]='Desenvolvimento completo (inclui bancos de dados)'
module_dependencies[desenvolvimento]="${development_ids[*]}"
module_steps[desenvolvimento]=''

declare -A development_label=(
    [git]='Git' [gh]='GitHub CLI' [build-essential]='Build Essential' [vscode]='VS Code Stable'
    [dotnet]='.NET SDK 10 LTS' [nodejs]='Node.js LTS' [npm]='npm'
    [python]='Python 3' [pip]='pip para Python 3' [venv]='venv para Python 3'
    [docker]='Docker Engine' [compose]='Docker Compose v2' [shellcheck]='ShellCheck' [bats]='Bats'
    [curl]='curl' [wget]='wget' [jq]='jq' [postgresql]='PostgreSQL'
    [psql]='Cliente psql' [dbeaver]='DBeaver Community'
)
declare -A development_package=(
    [git]=git [gh]=gh [build-essential]=build-essential [vscode]=code [dotnet]=dotnet-sdk-10.0
    [nodejs]=nodejs [npm]=npm [python]=python3 [pip]=python3-pip [venv]=python3-venv
    [docker]=docker.io [compose]=docker-compose-v2 [shellcheck]=shellcheck [bats]=bats
    [curl]=curl [wget]=wget [jq]=jq [postgresql]=postgresql [psql]=postgresql-client [dbeaver]=dbeaver-ce
)
declare -A development_vendor=([vscode]=vscode [dbeaver]=dbeaver)
declare -A development_command=(
    [git]=git [gh]=gh [vscode]=code [dotnet]=dotnet [nodejs]=node [npm]=npm
    [docker]=docker [shellcheck]=shellcheck [bats]=bats
    [curl]=curl [wget]=wget [jq]=jq [dbeaver]=dbeaver
)
declare -A development_dependencies=([npm]=dev-nodejs [pip]=dev-python [venv]=dev-python [compose]=dev-docker)

for development_id in "${development_ids[@]}"; do
    development_tool=${development_id#dev-}
    development_step=$development_id/pacote
    module_label[$development_id]=${development_label[$development_tool]}
    module_dependencies[$development_id]=${development_dependencies[$development_tool]:-}
    module_steps[$development_id]=$development_step
    step_description[$development_step]="Instalar ${development_label[$development_tool]} (${development_package[$development_tool]})"
    step_check[$development_step]=development_check
    step_apply[$development_step]=development_apply
    step_privileged[$development_step]=1
done
unset development_id development_tool development_step

development_lts_node() {
    [[ ${1#*:} =~ ^(22|24|26)\. ]]
}

development_command_path() {
    local path resolved
    path=$(type -P "$1") || return 1
    if (( wsl )); then
        resolved=$(readlink -f -- "$path") || return 1
        case "$resolved" in
            /mnt/[a-z]/*|/mnt/wsl/*) return 1 ;;
        esac
    fi
    printf '%s\n' "$path"
}

development_external_version() {
    local tool=$1 path=$2 real root sdk version
    real=$(readlink -f -- "$path") || return 1
    case "$tool" in
        nodejs)
            if [[ $real =~ /v([0-9]+\.[0-9]+\.[0-9]+)/bin/node$ ]]; then
                printf '%s\n' "${BASH_REMATCH[1]}"
                return 0
            fi
            ;;
        dotnet)
            root=${real%/*}
            for sdk in "$root"/sdk/10.*/dotnet.dll; do
                [[ -f $sdk ]] || continue
                version=${sdk%/*}
                version=${version##*/}
                if [[ $version =~ ^10\.[0-9]+\.[0-9]+$ ]]; then
                    printf '%s\n' "$version"
                    return 0
                fi
            done
            ;;
        npm)
            root=${real%/*}/..
            if [[ -f $root/package.json ]]; then
                version=$(sed -nE 's/^[[:space:]]*"version":[[:space:]]*"([0-9]+\.[0-9]+\.[0-9]+)".*/\1/p' "$root/package.json")
                if [[ $version =~ ^[0-9]+\.[0-9]+\.[0-9]+$ ]]; then
                    printf '%s\n' "$version"
                    return 0
                fi
            fi
            ;;
    esac
    return 1
}

development_check() {
    local tool=${1#dev-} package version command path vendor source candidate record
    tool=${tool%/*}
    package=${development_package[$tool]}
    vendor=${development_vendor[$tool]:-}
    command=${development_command[$tool]:-}
    step_detail=

    # Instalações compatíveis da mesma família evitam metapacotes ou pilhas duplicadas.
    case "$tool" in
        docker)
            if version=$(apt_installed_version docker-ce); then
                step_detail="docker-ce $version já instalado"
                return 0
            fi
            if apt_installed_version podman-docker >/dev/null; then
                step_detail='podman-docker ocupa o comando docker. Revise a pilha antes de prosseguir.'
                return 2
            fi
            ;;
        compose)
            if version=$(apt_installed_version docker-compose-plugin); then
                step_detail="docker-compose-plugin $version já instalado"
                return 0
            fi
            if apt_installed_version docker-ce >/dev/null; then
                step_detail='Docker CE existente. Instale o plugin Compose da mesma origem.'
                return 2
            fi
            ;;
        postgresql|psql)
            if [[ $tool == postgresql ]]; then
                record='postgresql-[0-9]*'
            else
                record='postgresql-client-[0-9]*'
            fi
            if record=$(apt_installed_postgresql "$record"); then
                step_detail="$record já instalado"
                return 0
            fi
            ;;
    esac

    if version=$(apt_installed_version "$package"); then
        if [[ $tool != nodejs ]] || development_lts_node "$version"; then
            step_detail="$package $version já instalado"
            return 0
        fi
        step_detail="versão instalada $version"
    fi

    if [[ -n $command ]] && path=$(development_command_path "$command") &&
        [[ $path != /usr/bin/"$command" || ( -z $version && $tool != dotnet ) ]]; then
        if record=$(development_external_version "$tool" "$path"); then
            step_detail="instalação externa, versão $record"
            if [[ $tool != nodejs ]] || development_lts_node "$record"; then
                return 0
            fi
            step_detail+=". Selecione uma versão LTS no gerenciador já usado."
            return 2
        fi
        step_detail='instalação externa preservada, versão indisponível sem executar o binário'
        case "$tool" in
            nodejs|dotnet)
                step_detail+='; confirme a linha LTS no gerenciador já usado.'
                return 2
                ;;
            docker)
                step_detail+='; confirme a engine e o plugin no gerenciador já usado.'
                return 2
                ;;
        esac
        return 0
    fi

    if [[ $tool == npm ]] && ! apt_installed_version nodejs >/dev/null &&
        path=$(development_command_path node) && [[ $path != /usr/bin/node ]]; then
        step_detail='Node.js externo sem npm detectável. Instale o npm pelo mesmo gerenciador.'
        return 2
    fi

    source='APT oficial do Pop!_OS/Ubuntu 26.04'
    if [[ -n $vendor ]]; then
        source=${apt_vendor_uri[$vendor]}
    fi
    if candidate=$(apt_official_candidate "$package" "$vendor") &&
        { [[ $tool != nodejs ]] || development_lts_node "$candidate"; }; then
        step_detail="${step_detail:+$step_detail; }candidato local $candidate em $source"
    elif [[ -n $vendor ]]; then
        step_detail="$source; configurar fonte assinada se ausente e resolver a versão após confirmar"
    else
        step_detail="${step_detail:+$step_detail; }$source; candidato compatível a confirmar após atualizar os índices"
    fi
    if [[ $tool == docker || $tool == postgresql ]]; then
        step_detail+='; o pacote pode iniciar um serviço do sistema'
    fi
    return 1
}

development_apply() {
    local tool=${1#dev-} package vendor candidate
    tool=${tool%/*}
    package=${development_package[$tool]}
    vendor=${development_vendor[$tool]:-}
    if [[ ${packages_authorized:-0} != 1 ]]; then
        error 'O estado mudou após a revisão. Confirme novamente antes de alterar pacotes.'
        return 1
    fi
    if [[ -n $vendor ]]; then
        apt_prepare_vendor "$vendor" || return
    fi
    apt_refresh || return
    if ! candidate=$(apt_official_candidate "$package" "$vendor"); then
        error "Sem candidato de fonte oficial compatível para $package. Revise as fontes APT da distribuição."
        return 1
    fi
    if [[ $tool == nodejs ]] && ! development_lts_node "$candidate"; then
        error "Candidato $candidate de Node.js fora das linhas LTS aceitas nesta versão."
        return 1
    fi
    printf '  APT: %s=%s\n' "$package" "$candidate"
    sudo env DEBIAN_FRONTEND=noninteractive apt-get \
        -o APT::Get::AllowUnauthenticated=false -o Dpkg::Options::=--force-confold \
        install -y --no-install-recommends --no-remove "$package=$candidate"
}
