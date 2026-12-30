#!/usr/bin/env bash

declare -A reviewed_privileged_steps=()

plan_show() {
    local dry_run=$1 step rc status step_detail verification_failed=0
    plan_requires_privilege=0
    reviewed_privileged_steps=()
    printf '\nPlano de execução\n'
    if (( dry_run )); then
        printf 'Modo de simulação. As etapas pendentes podem depender das anteriores.\n'
    fi
    for step in "${plan_steps[@]}"; do
        rc=0
        step_detail=
        "${step_check[$step]}" "$step" || rc=$?
        case "$rc" in
            0) status=${step_information[$step]:-já atendida} ;;
            1) status='alteração prevista' ;;
            *) status="falha na verificação (código $rc)"; verification_failed=1 ;;
        esac
        printf '  %s [%s] %s%s\n' "$step" "$status" "${step_description[$step]}" "${step_detail:+ — $step_detail}"
        if (( rc == 1 && ${step_privileged[$step]:-0} )); then
            plan_requires_privilege=1
            reviewed_privileged_steps[$step]=1
        fi
    done
    if (( verification_failed )); then
        error 'Revise as falhas de verificação antes de executar o plano.'
        return 1
    fi
}

run_failure() {
    local step=$1 reason=$2 rc=$3
    log_event "${step%/*}" "${step#*/}" "$reason" "$rc" || :
    error "$step: $reason (código $rc). Log: $log_file."
    printf 'Após corrigir a causa, use --resume se houver um checkpoint válido.\n' >&2
    return 1
}

checkpoint_save() {
    local rc
    atomic_write "$checkpoint_file" checkpoint_print ||
        { rc=$?; run_failure "$1" 'falha ao gravar o checkpoint' "$rc"; return 1; }
}

record_step() {
    local step=$1 result=$2 detail=$3 rc
    log_event "${step%/*}" "${step#*/}" "$result" 0 "$detail" ||
        { rc=$?; run_failure "$step" 'falha ao escrever o log' "$rc"; return 1; }
    printf '  %s [%s]%s\n' "$step" "$result" "${detail:+ $detail}"
}

execute_steps() {
    local index step rc result step_detail
    for index in "${!plan_steps[@]}"; do
        step=${plan_steps[$index]}
        rc=0
        step_detail=
        "${step_check[$step]}" "$step" || rc=$?
        if (( rc && index < completed_count )); then
            completed_count=$index
            checkpoint_save "$step" || return
        fi

        result=${step_information[$step]:-já atendida}
        case "$rc" in
            0) ;;
            1)
                if [[ ${step_privileged[$step]:-0} == 1 ]] &&
                    [[ ${packages_authorized:-0} != 1 || ! ${reviewed_privileged_steps[$step]+reviewed} ]]; then
                    run_failure "$step" 'alteração administrativa fora da prévia aprovada; revise o plano' 1
                    return 1
                fi
                "${step_apply[$step]}" "$step" ||
                    { rc=$?; run_failure "$step" 'falha na aplicação' "$rc"; return 1; }
                "${step_check[$step]}" "$step" ||
                    { rc=$?; run_failure "$step" 'falha na verificação do resultado' "$rc"; return 1; }
                result='concluída'
                ;;
            *)
                if [[ -n $step_detail ]]; then
                    error "$step_detail"
                fi
                run_failure "$step" 'falha na verificação' "$rc"
                return 1
                ;;
        esac

        if (( index >= completed_count )); then
            completed_count=$(( index + 1 ))
            checkpoint_save "$step" || return
        fi
        record_step "$step" "$result" "$step_detail" || return
    done
}

execution_interrupted() {
    local rc=$1
    log_event execucao geral interrompida "$rc" || :
    printf '\nExecução interrompida. Log: %s. Use --resume para retomar.\n' "$log_file" >&2
    exit "$rc"
}

apply_plan() {
    local reviewed_presence=$1 reviewed_data=$2 resume=$3 rc
    umask 077
    state_lock || return 1
    state_read_checkpoint || return 1
    if [[ $reviewed_presence != "$checkpoint_present" || $reviewed_data != "$checkpoint_data" ]]; then
        error 'O checkpoint mudou após a revisão. Abra o plano atual e confirme novamente.'
        return 1
    fi

    log_open || return 1
    trap state_cleanup EXIT
    trap 'execution_interrupted 130' INT
    trap 'execution_interrupted 143' TERM

    log_event execucao geral iniciada 0 ||
        { rc=$?; run_failure execucao/geral 'falha ao escrever o log' "$rc"; return 1; }
    printf '\nExecutando plano. Log: %s\n' "$log_file"
    if (( ! resume )); then
        checkpoint_save execucao/geral || return 1
    fi
    execute_steps || return 1
    log_event execucao geral concluida 0 ||
        { rc=$?; run_failure execucao/geral 'falha ao escrever o log' "$rc"; return 1; }
    printf 'Plano concluído. Checkpoint: %s\n' "$checkpoint_file"
}
