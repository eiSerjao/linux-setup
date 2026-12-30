#!/usr/bin/env bash
set +x
set -uo pipefail

readonly LINUX_SETUP_VERSION=0.6.0
PROJECT_DIR=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd -P) || exit 1
readonly PROJECT_DIR
# shellcheck source=lib/environment.sh
source "$PROJECT_DIR/lib/environment.sh"
# shellcheck source=lib/apt.sh
source "$PROJECT_DIR/lib/apt.sh"
# shellcheck source=lib/catalog.sh
source "$PROJECT_DIR/lib/catalog.sh"
# shellcheck source=lib/ui.sh
source "$PROJECT_DIR/lib/ui.sh"
# shellcheck source=lib/state.sh
source "$PROJECT_DIR/lib/state.sh"
# shellcheck source=lib/executor.sh
source "$PROJECT_DIR/lib/executor.sh"

usage() {
    printf '%s\n' \
        "Linux Setup $LINUX_SETUP_VERSION" \
        'Uso: bash install.sh [opções]' \
        '  --help        Exibir esta ajuda' \
        '  --version     Mostrar a versão' \
        '  --dry-run     Mostrar o plano e verificar o estado local sem alterações' \
        '  --text        Usar o menu textual' \
        '  --module ID   Selecionar um módulo (opção repetível)' \
        '  --resume      Retomar o plano salvo' \
        '' \
        'Perfis: demo, demo-relatorio e desenvolvimento.' \
        'Categorias: produtividade, criativos, multimidia, comunicacao e utilitarios.' \
        'Outros perfis: homelab, hardware, migracao e cosmic.' \
        'Ferramentas e aplicativos individuais:'
    local id
    for id in "${development_ids[@]}" "${application_ids[@]}" "${workstation_ids[@]}"; do
        printf '  %-20s %s\n' "$id" "${module_label[$id]}"
    done
    printf '%s\n' '' \
        'Sem terminal interativo, use --dry-run com --module ou --resume.'
}

error() {
    printf 'Erro: %s\n' "$*" >&2
}

cancel() {
    printf 'Operação cancelada.\n'
}

main() {
    local dry_run=0 force_text=0 resume=0 action rc packages_authorized=0
    local -a requested=()
    while (( $# )); do
        case "$1" in
            --help) usage; return 0 ;;
            --version) printf 'Linux Setup %s\n' "$LINUX_SETUP_VERSION"; return 0 ;;
            --dry-run) dry_run=1 ;;
            --text) force_text=1 ;;
            --resume) resume=1 ;;
            --module)
                if [[ ! ${2:-} =~ ^[a-z][a-z0-9-]*$ ]]; then
                    error 'Informe um identificador de módulo após --module.'
                    return 2
                fi
                requested+=("$2")
                shift
                ;;
            *) error "Opção desconhecida: $1. Consulte --help."; return 2 ;;
        esac
        shift
    done

    if (( resume && ${#requested[@]} )); then
        error 'Use --resume ou --module.'
        return 2
    fi
    if (( EUID == 0 && ! dry_run )); then
        error 'Execute o Linux Setup com seu usuário. Autorize sudo apenas para etapas administrativas.'
        return 1
    fi
    if [[ -t 0 && -t 1 && -t 2 ]]; then
        ui_init "$force_text"
    elif ! (( dry_run && (resume || ${#requested[@]}) )); then
        error 'Use um terminal interativo ou combine --dry-run com --module ou --resume.'
        return 2
    fi

    environment_detect || return 1
    state_init || return 1
    if (( resume || ! dry_run || ! ${#requested[@]} )); then
        state_read_checkpoint || return 1
    fi
    local reviewed_presence=$checkpoint_present reviewed_data=$checkpoint_data

    ui_environment
    if (( ! resume && ! ${#requested[@]} )); then
        if (( checkpoint_present )); then
            action=$(ui_select_action) || { rc=$?; ui_selection_failed "$rc"; return $?; }
            case "$action" in
                retomar) resume=1 ;;
                novo) ;;
                sair) cancel; return 0 ;;
                *) error 'O menu retornou uma ação inválida.'; return 1 ;;
            esac
        fi
        if (( ! resume )); then
            ui_select_modules || { rc=$?; ui_selection_failed "$rc"; return $?; }
            requested=("${menu_modules[@]}")
        fi
    fi

    if (( resume )); then
        checkpoint_load || return 1
    else
        catalog_plan "${requested[@]}" || return 2
        completed_count=0
    fi
    plan_show "$dry_run" || return 1
    if (( dry_run || ! plan_has_actions )); then
        return 0
    fi

    environment_can_apply || return 1
    if (( plan_has_development || plan_has_applications || plan_has_workstation )) && [[ $architecture != x86_64 ]]; then
        error 'Este perfil exige x86_64 (amd64). Use --dry-run para revisar.'
        return 1
    fi
    if (( checkpoint_present && ! resume )); then
        ui_confirm 'Substituir o checkpoint existente pelo novo plano e executar?' ||
            { rc=$?; ui_selection_failed "$rc"; return $?; }
    else
        ui_confirm 'Executar o plano acima?' ||
            { rc=$?; ui_selection_failed "$rc"; return $?; }
    fi
    if (( plan_requires_privilege )); then
        ui_confirm 'Autoriza sudo para atualizar índices APT, configurar as fontes oficiais necessárias e instalar os pacotes previstos?' ||
            { rc=$?; ui_selection_failed "$rc"; return $?; }
        packages_authorized=1
    fi
    apply_plan "$reviewed_presence" "$reviewed_data" "$resume"
}

if [[ ${BASH_SOURCE[0]} == "$0" ]]; then
    main "$@"
fi
