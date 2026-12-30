#!/usr/bin/env bash

ui_init() {
    ui_backend=text
    if (( ! $1 )) && [[ ${TERM:-dumb} != dumb ]] && command -v gum >/dev/null; then
        ui_backend=gum
    fi
}

ui_environment() {
    local wsl_label='não detectado'
    if (( wsl )); then
        wsl_label='detectado'
    fi
    printf 'Linux Setup %s\nDistribuição: %s (%s %s)\nArquitetura: %s\nWSL: %s\n' \
        "$LINUX_SETUP_VERSION" "$distro_name" "$distro_id" "$distro_version" "$architecture" "$wsl_label"
}

ui_select_action() {
    local option
    if [[ $ui_backend == gum ]]; then
        gum choose --no-show-help --timeout=0s --label-delimiter=: \
            --header 'Use as setas e Enter. Esc para cancelar.' \
            'Retomar execução:retomar' 'Novo plano:novo' 'Sair:sair'
        return
    fi

    while :; do
        printf '\n1) Retomar execução\n2) Novo plano\n0) Sair\nOpção: ' >&2
        IFS= read -r option || return 1
        case "$option" in
            1) printf 'retomar\n'; return 0 ;;
            2) printf 'novo\n'; return 0 ;;
            0) printf 'sair\n'; return 0 ;;
            *) printf 'Opção inválida.\n' >&2 ;;
        esac
    done
}

ui_select_modules() {
    local choice number id index raw
    local -a options=() numbers=()
    local -A module_by_number=()
    menu_modules=()

    if [[ $ui_backend == gum ]]; then
        for id in "${module_ids[@]}"; do
            options+=("${module_label[$id]}:$id")
        done
        local rc
        raw=$(gum choose --no-limit --no-show-help --timeout=0s --label-delimiter=: \
            --header 'Use as setas e Espaço para marcar. Enter para continuar. Esc para cancelar.' \
            --selected-prefix='[x] ' --unselected-prefix='[ ] ' "${options[@]}") ||
            { rc=$?; return "$rc"; }
        [[ -n $raw ]] || return 1
        mapfile -t menu_modules < <(printf '%s\n' "$raw")
        return 0
    fi

    printf '\nMódulos disponíveis\n'
    for index in "${!module_ids[@]}"; do
        id=${module_ids[$index]}
        number=$(( index + 1 ))
        module_by_number[$number]=$id
        printf '%s) %s\n' "$number" "${module_label[$id]}"
    done
    while :; do
        printf '\nDigite os números separados por espaço, ou 0 para sair: '
        read -r -a numbers || return 1
        if [[ ${numbers[*]} == 0 ]]; then
            return 1
        fi
        menu_modules=()
        for choice in "${numbers[@]}"; do
            if [[ ! $choice =~ ^[1-9][0-9]*$ || ! ${module_by_number[$choice]+existe} ]]; then
                menu_modules=()
                break
            fi
            menu_modules+=("${module_by_number[$choice]}")
        done
        if (( ${#menu_modules[@]} )); then
            return 0
        fi
        printf 'Seleção inválida. Escolha pelo menos um módulo da lista.\n' >&2
    done
}

ui_confirm() {
    local answer
    if [[ $ui_backend == gum ]]; then
        gum confirm --default=false --no-show-help --timeout=0s --affirmative 'Sim' --negative 'Não' \
            "$1 Use as setas e Enter."
        return
    fi
    printf '\n%s [s/N] ' "$1"
    IFS= read -r answer || return 1
    [[ ${answer,,} == s || ${answer,,} == sim ]]
}

ui_selection_failed() {
    case "$1" in
        1) cancel ;;
        130) cancel; return 130 ;;
        *) error "Falha na interface (código $1). Tente --text."; return 1 ;;
    esac
}
