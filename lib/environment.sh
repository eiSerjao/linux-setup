#!/usr/bin/env bash

environment_detect() {
    local release_file=${1:-/etc/os-release} kernel kernel_version
    local ID=unknown VERSION_ID=unknown PRETTY_NAME='Distribuição desconhecida'

    if [[ ! -f $release_file ]]; then
        release_file=${1:-/usr/lib/os-release}
    fi
    if [[ -r $release_file ]]; then
        # shellcheck source=/dev/null
        source "$release_file" || { error 'Falha ao ler a identificação do sistema.'; return 1; }
    fi

    architecture=$(uname -m) || { error 'Falha ao identificar a arquitetura.'; return 1; }
    kernel=$(uname -r) || { error 'Falha ao identificar a versão do kernel.'; return 1; }
    distro_id=$ID
    distro_version=$VERSION_ID
    distro_name=$PRETTY_NAME
    desktop=${XDG_CURRENT_DESKTOP:-}
    machine_id=
    if [[ -r /etc/machine-id ]]; then
        IFS= read -r machine_id < /etc/machine-id || :
    fi

    kernel_version=${kernel,,}
    wsl=0
    if [[ $kernel_version == *microsoft* || $kernel_version == *wsl* || -n ${WSL_INTEROP:-}${WSL_DISTRO_NAME:-} ]]; then
        wsl=1
    fi
}

environment_can_apply() {
    if (( wsl )) || [[ $distro_id != pop || $distro_version != 26.04 || :${desktop,,}: != *:cosmic:* ]]; then
        error 'A execução requer Pop!_OS 26.04 com uma sessão COSMIC fora do WSL. Neste ambiente, use --dry-run.'
        return 1
    fi
    if [[ $architecture != x86_64 && $architecture != aarch64 ]]; then
        error "Arquitetura incompatível com a execução: $architecture."
        return 1
    fi
    if [[ ! $machine_id =~ ^[0-9a-f]{32}$ ]]; then
        error 'Não foi possível identificar a máquina para gravar o checkpoint.'
        return 1
    fi
}

environment_command_path() {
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
