#!/usr/bin/env bash

homelab_alias_state() {
    local target=$1
    [[ -f $target ]] || return 1
    awk '
        {
            sub(/^[[:space:]]+/, "")
            sub(/#.*/, "")
            gsub(/[=[:space:]]+/, " ")
            gsub(/"/, "")
            keyword = tolower($1)
            if (keyword == "include" || keyword == "match") complex = 1
            if (keyword == "host") {
                for (i = 2; i <= NF; i++)
                    if (tolower($i) == "homelab") found = 1
            }
        }
        END { if (!found) exit (complex ? 2 : 1) }
    ' "$target"
}

homelab_alias_check() {
    local target=$HOME/.ssh/config rc=0
    if ! settings_check_file "$target"; then
        step_detail='arquivo SSH inacessível, redirecionado ou fora do escopo seguro'
        return 2
    fi
    homelab_alias_state "$target" || rc=$?
    case "$rc" in
        0) step_detail='entrada homelab existente preservada'; return 0 ;;
        1) step_detail='pedir endereço, usuário e porta e acrescentar o alias local após confirmação'; return 1 ;;
        2) step_detail='Include ou Match requer revisão manual para não ocultar um alias existente. Veja docs/workstation.md.'; return 2 ;;
        *) step_detail='não foi possível ler a configuração do cliente SSH'; return 2 ;;
    esac
}

homelab_read() {
    local prompt=$1
    printf '%s' "$prompt" >&2
    if ! IFS= read -rs REPLY; then
        printf '\n' >&2
        return 1
    fi
    printf '\n' >&2
}

homelab_alias_apply() (
    local target=$HOME/.ssh/config address login port before expected work
    if homelab_alias_check; then
        exit 0
    elif [[ $? != 1 ]]; then
        error "$step_detail"
        exit 1
    fi
    before=$(settings_hash "$target") || exit

    homelab_read 'Endereço do HomeLab (entrada oculta): ' || exit 1
    address=$REPLY
    homelab_read 'Usuário SSH (entrada oculta): ' || exit 1
    login=$REPLY
    homelab_read 'Porta SSH [22] (entrada oculta): ' || exit 1
    port=${REPLY:-22}
    if [[ ! $address =~ ^[a-zA-Z0-9][a-zA-Z0-9.-]*$ &&
          ! $address =~ ^[a-fA-F0-9:.]*:[a-fA-F0-9:.]+$ ]] ||
       [[ ! $login =~ ^[a-zA-Z0-9_][a-zA-Z0-9_.-]*$ ||
          ! $port =~ ^[1-9][0-9]{0,4}$ ]] || (( port > 65535 )); then
        error 'Endereço, usuário ou porta SSH inválidos.'
        exit 1
    fi
    if ! ui_confirm 'Criar o alias local homelab em ~/.ssh/config e salvar uma cópia da configuração anterior?'; then
        cancel
        exit 1
    fi

    work=$(mktemp -d) || exit
    trap 'rm -rf -- "$work"' EXIT
    {
        printf '# Linux Setup\nHost homelab\n    HostName %s\n    User %s\n    Port %s\n' "$address" "$login" "$port"
        if [[ $before != ausente ]]; then
            printf '\nHost *\n'
            cat -- "$target"
        fi
    } > "$work/config" || exit
    expected=$(settings_hash "$work/config") || exit
    settings_replace ssh "$target" "$work/config" "$before" "$expected"
)
