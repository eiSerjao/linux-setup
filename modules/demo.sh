#!/usr/bin/env bash

declare -A step_description=(
    [demo/diretorio]='Criar o diretório da demonstração'
    [demo/marcador]='Gravar o marcador da demonstração'
    [demo-relatorio/relatorio]='Gravar o relatório da demonstração'
)
declare -A demo_contents=(
    [demo/marcador]='Linux Setup: demonstração concluída.'
    [demo-relatorio/relatorio]='Perfil de demonstração validado pelo Linux Setup.'
)

demo_check_directory() {
    if [[ -L $state_dir/demo || ( -e $state_dir/demo && ! -d $state_dir/demo ) ]]; then
        return 2
    fi
    [[ -d $state_dir/demo ]]
}

demo_file() {
    case "$1" in
        demo/marcador) printf '%s\n' "$state_dir/demo/marcador.txt" ;;
        demo-relatorio/relatorio) printf '%s\n' "$state_dir/demo/relatorio.txt" ;;
    esac
}

demo_check() {
    local step=$1 file
    demo_check_directory || return
    if [[ $step == demo/diretorio ]]; then
        return 0
    fi
    file=$(demo_file "$step")
    if [[ -L $file || ( -e $file && ( ! -f $file || ! -r $file ) ) ]]; then
        return 2
    fi
    [[ -f $file ]] || return 1
    printf '%s\n' "${demo_contents[$step]}" | cmp -s -- "$file" -
}

demo_apply() {
    local step=$1
    if [[ $step == demo/diretorio ]]; then
        mkdir -- "$state_dir/demo"
    else
        atomic_write "$(demo_file "$step")" printf '%s\n' "${demo_contents[$step]}"
    fi
}

declare -A step_check=(
    [demo/diretorio]=demo_check [demo/marcador]=demo_check [demo-relatorio/relatorio]=demo_check
)
declare -A step_apply=(
    [demo/diretorio]=demo_apply [demo/marcador]=demo_apply [demo-relatorio/relatorio]=demo_apply
)
