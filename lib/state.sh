#!/usr/bin/env bash

readonly CHECKPOINT_SCHEMA=1
checkpoint_present=0
checkpoint_data=
completed_count=0
log_file=
temp_file=

state_init() {
    local state_home=${XDG_STATE_HOME:-${HOME:-}/.local/state} physical
    if [[ $state_home != /* || ( -z ${XDG_STATE_HOME:-} && -z ${HOME:-} ) ]]; then
        error 'Defina HOME ou um caminho absoluto para XDG_STATE_HOME.'
        return 1
    fi
    state_dir=$state_home/linux-setup
    physical=$(realpath -m -- "$state_dir") || return 1
    if [[ $physical == "$PROJECT_DIR" || $physical == "$PROJECT_DIR/"* ]]; then
        error 'O estado, os logs e as cópias privadas devem ficar fora do repositório.'
        return 1
    fi
    checkpoint_file=$state_dir/checkpoint.tsv
    if [[ -L $state_dir || ( -e $state_dir && ( ! -d $state_dir || ! -O $state_dir ) ) ]]; then
        error "Diretório de estado inválido: $state_dir."
        return 1
    fi
}

state_read_checkpoint() {
    checkpoint_present=0
    checkpoint_data=
    if [[ -L $checkpoint_file || ( -e $checkpoint_file && ( ! -f $checkpoint_file || ! -O $checkpoint_file ) ) ]]; then
        error 'O checkpoint precisa ser um arquivo regular.'
        return 1
    fi
    if [[ -f $checkpoint_file ]]; then
        checkpoint_data=$(cat -- "$checkpoint_file") ||
            { error 'Não foi possível ler o checkpoint.'; return 1; }
        checkpoint_present=1
    fi
}

checkpoint_header() {
    local revision=1 profile=demonstracao
    if (( plan_has_workstation )); then
        revision=4
        profile=estacao
    elif (( plan_has_applications )); then
        revision=3
        profile=aplicativos
    elif (( plan_has_development )); then
        revision=2
        profile=desenvolvimento
    fi
    printf 'esquema\t%s\nplano\t%s\nambiente\t%s:%s:%s:%s:%s\nperfil\t%s\n' \
        "$CHECKPOINT_SCHEMA" "$revision" "$machine_id" "$distro_id" "$distro_version" \
        "$architecture" "$wsl" "$profile"
}

checkpoint_load() {
    local index=4 step seen_pending=0 line
    local -a lines header saved_modules=()
    if (( ! checkpoint_present )); then
        error 'Nenhum checkpoint encontrado para retomar.'
        return 1
    fi

    mapfile -t lines < <(printf '%s\n' "$checkpoint_data")
    while [[ ${lines[$index]:-} == modulo$'\t'* ]]; do
        saved_modules+=("${lines[$index]#*$'\t'}")
        (( index += 1 ))
    done
    catalog_plan "${saved_modules[@]}" || return 1
    mapfile -t header < <(checkpoint_header)
    if [[ ${lines[0]:-} != "${header[0]}" || ${lines[1]:-} != "${header[1]}" ||
          ${lines[2]:-} != "${header[2]}" || ${lines[3]:-} != "${header[3]}" ]]; then
        error 'Checkpoint incompatível com o esquema, o plano ou o ambiente atual.'
        return 1
    fi
    if [[ ${saved_modules[*]} != "${plan_modules[*]}" ]]; then
        error 'Seleção inválida no checkpoint.'
        return 1
    fi

    completed_count=0
    for step in "${plan_steps[@]}"; do
        line=${lines[$index]:-}
        case "$line" in
            "etapa"$'\t'"$step"$'\t'"pendente") seen_pending=1 ;;
            "etapa"$'\t'"$step"$'\t'"concluida")
                if (( seen_pending )); then
                    error 'Progresso fora de ordem no checkpoint.'
                    return 1
                fi
                (( completed_count += 1 ))
                ;;
            *) error "Etapa inválida no checkpoint: $step."; return 1 ;;
        esac
        (( index += 1 ))
    done
    if (( index != ${#lines[@]} )); then
        error 'O checkpoint contém registros adicionais.'
        return 1
    fi
}

checkpoint_print() {
    local id index status
    checkpoint_header || return
    for id in "${plan_modules[@]}"; do
        printf 'modulo\t%s\n' "$id" || return
    done
    for index in "${!plan_steps[@]}"; do
        status=pendente
        if (( index < completed_count )); then
            status=concluida
        fi
        printf 'etapa\t%s\t%s\n' "${plan_steps[$index]}" "$status" || return
    done
}

atomic_write() {
    local target=$1 rc=0
    shift
    temp_file=$(mktemp -- "$target.XXXXXXXX") || return
    "$@" > "$temp_file" && mv -fT -- "$temp_file" "$target" || rc=$?
    if (( rc )); then
        rm -f -- "$temp_file" || return "$rc"
    fi
    temp_file=
    return "$rc"
}

state_cleanup() {
    if [[ -n $temp_file ]]; then
        rm -f -- "$temp_file"
    fi
}

state_prepare_directory() {
    local directory=$1 mode
    if [[ -L $directory ]]; then
        error "Diretório de estado inválido: $directory."
        return 1
    fi
    mkdir -p -- "$directory" || return
    mode=$(stat -c '%a' -- "$directory") || return
    if [[ ! -O $directory || $mode != 700 ]]; then
        error "O diretório deve pertencer ao usuário e ter permissão 700: $directory."
        return 1
    fi
}

state_lock() {
    local lock=$state_dir/execucao.lock
    state_prepare_directory "$state_dir" || return
    if [[ -L $lock || ( -e $lock && ! -f $lock ) ]]; then
        error 'Arquivo de bloqueio inválido.'
        return 1
    fi
    local lock_fd
    exec {lock_fd}>> "$lock" || { error 'Não foi possível abrir o bloqueio de execução.'; return 1; }
    if ! flock -n "$lock_fd"; then
        exec {lock_fd}>&-
        error 'Não foi possível obter o bloqueio. Verifique se há outra execução em andamento.'
        return 1
    fi
}

log_open() {
    state_prepare_directory "$state_dir/logs" || return
    log_file=$(mktemp -- "$state_dir/logs/execucao-XXXXXXXX.log") ||
        { error 'Não foi possível abrir o log de execução.'; return 1; }
}

log_event() {
    local module=$1 step=$2 result=$3 code=$4 detail=${5:-}
    printf '%(%Y-%m-%dT%H:%M:%S%z)T\t%s\t%s\t%s\t%s%s\n' \
        -1 "$module" "$step" "$result" "$code" "${detail:+$'\t'$detail}" >> "$log_file"
}
