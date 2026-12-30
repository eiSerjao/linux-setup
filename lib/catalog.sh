#!/usr/bin/env bash

# A ordem do catálogo desempata módulos sem dependências entre si.
module_ids=(demo demo-relatorio)
declare -A module_label=(
    [demo]='Demonstração'
    [demo-relatorio]='Relatório de demonstração'
)
declare -A module_dependencies=(
    [demo]=''
    [demo-relatorio]='demo'
)
declare -A module_steps=(
    [demo]='demo/diretorio demo/marcador'
    [demo-relatorio]='demo-relatorio/relatorio'
)

# shellcheck source=modules/demo.sh
source "$PROJECT_DIR/modules/demo.sh"
declare -A step_privileged=()
declare -A step_information=()
# shellcheck source=modules/development.sh
source "$PROJECT_DIR/modules/development.sh"
# shellcheck source=modules/applications.sh
source "$PROJECT_DIR/modules/applications.sh"
# shellcheck source=modules/workstation.sh
source "$PROJECT_DIR/modules/workstation.sh"

catalog_visit() {
    local id=$1 dependency
    local -a dependencies steps
    case ${visited[$id]:-} in
        concluido) return 0 ;;
        visitando) error "Dependência circular em $id."; return 1 ;;
    esac
    if [[ ! ${module_label[$id]+existe} ]]; then
        error "Dependência ausente no catálogo: $id."
        return 1
    fi
    visited[$id]=visitando
    read -r -a dependencies < <(printf '%s\n' "${module_dependencies[$id]}")
    for dependency in "${dependencies[@]}"; do
        catalog_visit "$dependency" || return
    done
    read -r -a steps < <(printf '%s\n' "${module_steps[$id]}")
    plan_steps+=("${steps[@]}")
    visited[$id]=concluido
}

catalog_plan() {
    local id
    local -A selected=() visited=()
    plan_modules=()
    plan_steps=()
    plan_has_workstation=0

    for id in "$@"; do
        if [[ ! $id =~ ^[a-z][a-z0-9-]*$ || ! ${module_label[$id]+existe} ]]; then
            error "Módulo desconhecido: $id."
            return 1
        fi
        selected[$id]=1
    done

    for id in "${module_ids[@]}"; do
        if [[ ${selected[$id]+existe} ]]; then
            plan_modules+=("$id")
            if [[ ${workstation_labels[$id]+existe} ]]; then
                plan_has_workstation=1
            fi
            catalog_visit "$id" || return
        fi
    done
    if (( ! ${#plan_steps[@]} )); then
        error 'Selecione pelo menos um módulo.'
        return 1
    fi
    plan_has_development=0
    plan_has_applications=0
    plan_has_actions=0
    for id in "${plan_steps[@]}"; do
        case "$id" in
            dev-*/*) plan_has_development=1 ;;
            app-*/*) plan_has_applications=1 ;;
        esac
        if [[ ! ${step_information[$id]+existe} ]]; then
            plan_has_actions=1
        fi
    done
}
