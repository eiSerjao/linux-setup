#!/usr/bin/env bash

declare -A settings_verified

migration_target() {
    local config=${XDG_CONFIG_HOME:-$HOME/.config}
    case "$1" in
        ssh) printf '%s/.ssh/config\n' "$HOME" ;;
        git)
            [[ -z ${GIT_CONFIG_GLOBAL:-} || $GIT_CONFIG_GLOBAL == "$HOME/.gitconfig" ]] || return 1
            printf '%s/.gitconfig\n' "$HOME"
            ;;
        vscode) printf '%s/Code/User/settings.json\n' "$config" ;;
        rclone)
            [[ -z ${RCLONE_CONFIG:-} || $RCLONE_CONFIG == "$config/rclone/rclone.conf" ]] || return 1
            [[ -e $config/rclone/rclone.conf || ! -e $HOME/.rclone.conf ]] || return 1
            printf '%s/rclone/rclone.conf\n' "$config"
            ;;
        bashrc) printf '%s/.bashrc\n' "$HOME" ;;
    esac
}

migration_file_check() {
    local key=$1 target record
    target=$(migration_target "$key") || {
        step_detail='caminho personalizado ativo; use a restauração manual descrita no guia'
        return 2
    }
    if ! settings_check_file "$target" || ! settings_safe_path "$state_dir/backups"; then
        step_detail='destino ou local de cópia de segurança fora do escopo seguro'
        return 2
    fi
    if [[ -n ${settings_verified[$key]:-} && $(settings_hash "$target") == "${settings_verified[$key]}" ]]; then
        step_detail='conteúdo local verificado'
        return 0
    fi
    if (( ${resume:-0} )) && record=$(settings_record "$key" "$target") &&
        [[ $(settings_hash "$target") == "$(< "$record/after")" ]]; then
        step_detail='restauração anterior verificada'
        return 0
    fi
    step_detail='pedir um arquivo de backup local e copiar a configuração atual antes de substituí-la'
    return 1
}

migration_file_apply() {
    local key=$1 target source before expected
    target=$(migration_target "$key") || return
    settings_check_file "$target" || return
    before=$(settings_hash "$target") || return
    homelab_read 'Caminho absoluto do seu arquivo de backup local (entrada oculta): ' || return 1
    source=$REPLY
    if [[ $source != /* || ! -f $source || ! -r $source ]]; then
        error 'Forneça um arquivo local regular e legível.'
        return 1
    fi
    expected=$(settings_hash "$source") || return
    if [[ $expected == "$before" ]]; then
        settings_replace "$key" "$target" "$source" "$before" "$expected"
        return
    fi
    if ! ui_confirm 'Aplicar o arquivo escolhido ao destino indicado e salvar uma cópia privada do arquivo anterior?'; then
        cancel
        return 1
    fi
    settings_replace "$key" "$target" "$source" "$before" "$expected"
}
