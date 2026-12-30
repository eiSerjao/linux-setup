#!/usr/bin/env bash

declare -A settings_verified=()

settings_safe_path() {
    local path=$1 physical lexical
    physical=$(realpath -m -- "$path") || return 1
    lexical=$(realpath -ms -- "$path") || return 1
    if [[ $path != /* || $physical != "$lexical" || $physical == "$PROJECT_DIR" ||
          $physical == "$PROJECT_DIR/"* || $path == *[$'\r\n\t']* ]]; then
        return 1
    fi
}

settings_check_file() {
    local path=$1
    settings_safe_path "$path" || return 1
    [[ ! -e $path || ( -f $path && -O $path && -r $path ) ]]
}

settings_hash() {
    local result
    if [[ ! -e $1 ]]; then
        printf 'ausente\n'
    else
        result=$(sha256sum < "$1") || return
        printf '%s\n' "${result%% *}"
    fi
}

settings_record() {
    local target=$2 base=$state_dir/backups/$1 name record after before
    settings_safe_path "$base" || return 1
    [[ -f $base/current && ! -L $base/current ]] || return 1
    IFS= read -r name < "$base/current" || return 1
    [[ $name =~ ^backup-[A-Za-z0-9]{8}$ ]] || return 1
    record=$base/$name
    settings_safe_path "$record" || return 1
    [[ ! -L $record/target && -f $record/target && ! -L $record/after && -f $record/after &&
       ! -L $record/before-hash && -f $record/before-hash &&
       ! -L $record/before && $(< "$record/target") == "$target" ]] || return 1
    after=$(< "$record/after")
    before=$(< "$record/before-hash")
    [[ $after =~ ^[0-9a-f]{64}$ ]] || return 1
    if [[ $before == "$after" && ! -e $record/before ]]; then
        # Uma seleção idêntica é registrada sem duplicar o conteúdo do usuário.
        :
    elif [[ $before != "$(settings_hash "$record/before")" ]]; then
        return 1
    fi
    printf '%s\n' "$record"
}

settings_replace() {
    local key=$1 target=$2 source=$3 before=$4 expected=$5
    local base=$state_dir/backups/$1 record actual
    if ! settings_check_file "$target" || ! settings_safe_path "$base" ||
        [[ $(settings_hash "$target") != "$before" || $(settings_hash "$source") != "$expected" ]]; then
        error 'O backup ou o destino mudou desde a confirmação. Revise a operação.'
        return 1
    fi
    if [[ $before == "$expected" ]] && record=$(settings_record "$key" "$target") &&
        [[ "$(< "$record/after")" == "$expected" ]]; then
            settings_verified[$key]=$expected
            return 0
    fi

    state_prepare_directory "$state_dir/backups" && state_prepare_directory "$base" || return
    record=$(mktemp -d -- "$base/backup-XXXXXXXX") || return
    if [[ $before != ausente && $before != "$expected" ]]; then
        cat -- "$target" > "$record/before" || return
        actual=$(settings_hash "$record/before") || return
        [[ $actual == "$before" ]] || { error 'O destino mudou durante a cópia de segurança.'; return 1; }
    fi
    printf '%s\n' "$target" > "$record/target" &&
        printf '%s\n' "$before" > "$record/before-hash" &&
        printf '%s\n' "$expected" > "$record/after" || return

    atomic_write "$base/current" printf '%s\n' "${record##*/}" || return
    if [[ $before == "$expected" ]]; then
        settings_verified[$key]=$expected
        return 0
    fi
    mkdir -p -- "${target%/*}" || return
    if ! settings_check_file "$target" || [[ $(settings_hash "$target") != "$before" ]]; then
        error 'O destino mudou antes da publicação. A cópia foi preservada.'
        return 1
    fi
    atomic_write "$target" settings_copy_verified "$source" "$expected" "$target" "$before" || return
    settings_verified[$key]=$expected
}

settings_copy_verified() {
    cat -- "$1" || return
    [[ $(settings_hash "$temp_file") == "$2" ]] &&
        settings_check_file "$3" && [[ $(settings_hash "$3") == "$4" ]]
}

settings_revert_check() {
    local key=$1 target=$2 record current before
    if ! settings_check_file "$target"; then
        step_detail='destino não regular, redirecionado ou fora do escopo seguro'
        return 2
    fi
    if ! record=$(settings_record "$key" "$target"); then
        if [[ -e $state_dir/backups/$key/current || -L $state_dir/backups/$key/current ]]; then
            step_detail='cópia anterior inválida ou associada a outro caminho; revise manualmente'
            return 2
        fi
        step_detail='nenhuma cópia aplicável criada pelo Linux Setup'
        return 0
    fi
    current=$(settings_hash "$target") || return 2
    before=$(< "$record/before-hash")
    if [[ $current == "$before" ]]; then
        step_detail='estado anterior já presente'
        return 0
    fi
    if [[ $current != "$(< "$record/after")" ]]; then
        step_detail='configuração alterada após a aplicação; confira a cópia privada e faça a reversão manual'
        return 2
    fi
    step_detail='restaurar o conteúdo anterior ou retirar o arquivo criado pelo instalador'
    return 1
}

settings_revert() {
    local key=$1 target=$2 record before rc
    if ! ui_confirm 'Reverter o arquivo indicado à cópia anterior?'; then
        cancel
        return 1
    fi
    if settings_revert_check "$key" "$target"; then
        return 0
    else
        rc=$?
        if (( rc != 1 )); then
            error "$step_detail"
            return 1
        fi
    fi
    record=$(settings_record "$key" "$target") || return
    before=$(< "$record/before-hash")
    local after
    after=$(< "$record/after")
    if [[ $(settings_hash "$target") != "$after" ]]; then
        error 'O destino mudou antes da reversão. A cópia foi preservada.'
        return 1
    fi
    if [[ $before == ausente ]]; then
        rm -- "$target"
    else
        atomic_write "$target" settings_copy_verified "$record/before" "$before" "$target" "$after"
    fi
}
