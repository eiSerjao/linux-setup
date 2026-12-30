#!/usr/bin/env bash

cosmic_preferences() {
    printf '%s/cosmic\n' "${XDG_CONFIG_HOME:-$HOME/.config}"
}

cosmic_snapshot_check() {
    local source base=$state_dir/backups/cosmic name
    source=$(cosmic_preferences)
    if ! settings_safe_path "$source" || ! settings_safe_path "$base"; then
        step_detail='caminho COSMIC ou diretório de cópias de segurança fora do escopo seguro'
        return 2
    fi
    if [[ ! -d $source ]]; then
        step_detail='diretório de preferências COSMIC ausente'
        return 0
    fi
    if [[ -f $base/current && ! -L $base/current ]] &&
        IFS= read -r name < "$base/current" &&
        [[ $name =~ ^backup-[A-Za-z0-9]{8}$ ]] &&
        settings_safe_path "$base/$name/preferences" &&
        diff -qr --no-dereference -- "$source" "$base/$name/preferences" >/dev/null 2>&1; then
        step_detail='cópia COSMIC atualizada; reversão guiada em docs/workstation.md'
        return 0
    fi
    step_detail='criar cópia privada das preferências COSMIC antes de editar pela interface oficial'
    return 1
}

cosmic_snapshot_apply() {
    local source base=$state_dir/backups/cosmic record rc
    if cosmic_snapshot_check; then
        return 0
    else
        rc=$?
        (( rc == 1 )) || return "$rc"
    fi
    source=$(cosmic_preferences)
    state_prepare_directory "$state_dir/backups" && state_prepare_directory "$base" || return
    record=$(mktemp -d -- "$base/backup-XXXXXXXX") || return
    cp -a -- "$source" "$record/preferences" || return
    if ! diff -qr --no-dereference -- "$source" "$record/preferences" >/dev/null 2>&1; then
        error 'As preferências mudaram durante a cópia. Feche as configurações do COSMIC e retome.'
        return 1
    fi
    atomic_write "$base/current" printf '%s\n' "${record##*/}"
}
