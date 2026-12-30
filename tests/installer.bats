#!/usr/bin/env bats

setup() {
    export PROJECT_ROOT
    PROJECT_ROOT=$(cd "$BATS_TEST_DIRNAME/.." && pwd)
    export XDG_STATE_HOME="$BATS_TEST_TMPDIR/estado isolado"
    export APP_STATE="$XDG_STATE_HOME/linux-setup"
    export STUB_DIR="$BATS_TEST_TMPDIR/bin"
    export TERM=xterm-256color
    mkdir "$STUB_DIR"

    cat > "$BATS_TEST_TMPDIR/pop-fixture" <<'FIXTURE'
source "$PROJECT_ROOT/install.sh"
environment_detect() {
    distro_id=pop
    distro_version=26.04
    distro_name='Pop!_OS 26.04 LTS'
    architecture=x86_64
    desktop=COSMIC
    wsl=0
    machine_id=0123456789abcdef0123456789abcdef
}
main "$@"
FIXTURE
    export POP_FIXTURE="$BATS_TEST_TMPDIR/pop-fixture"
}

run_pop() {
    local keys=$1 args=
    shift
    if (( $# )); then
        printf -v args ' %q' "$@"
    fi
    printf '%s' "$keys" |
        SHELL=/bin/bash script -qefc "exec bash \"\$POP_FIXTURE\"$args" /dev/null
}

run_terminal() {
    local keys=$1 command=$2
    printf '%s' "$keys" | script -qefc "$command" /dev/null
}

@test "ajuda e versão funcionam sem preparar o estado" {
    run bash "$PROJECT_ROOT/install.sh" --help
    [ "$status" -eq 0 ]
    [[ $output == *"Uso:"* && $output == *"--dry-run"* && $output == *"--resume"* ]]
    run bash "$PROJECT_ROOT/install.sh" --version
    [ "$status" -eq 0 ]
    [ "$output" = 'Linux Setup 0.2.0' ]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "rejeita argumentos inválidos e aplicação sem terminal" {
    run bash "$PROJECT_ROOT/install.sh" --inexistente
    [ "$status" -eq 2 ]
    run bash "$PROJECT_ROOT/install.sh" --module
    [ "$status" -eq 2 ]
    run bash "$PROJECT_ROOT/install.sh" --resume --module demo
    [ "$status" -eq 2 ]
    run bash "$PROJECT_ROOT/install.sh" --module demo
    [ "$status" -eq 2 ]
    run bash "$PROJECT_ROOT/install.sh" --dry-run --module desconhecido
    [ "$status" -eq 2 ]
    [[ $output == *'Módulo desconhecido'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "identifica distribuição, arquitetura e WSL pelo kernel" {
    cat > "$BATS_TEST_TMPDIR/os-release" <<'RELEASE'
ID=ubuntu
VERSION_ID=26.04
PRETTY_NAME="Ubuntu de teste"
RELEASE
    cat > "$STUB_DIR/uname" <<'STUB'
#!/bin/bash
case "$1" in
    -m) printf 'aarch64\n' ;;
    -r) printf '6.18.33.2-microsoft-standard-WSL2\n' ;;
esac
STUB
    chmod +x "$STUB_DIR/uname"
    run env PATH="$STUB_DIR:$PATH" bash -c '
        source "$PROJECT_ROOT/install.sh"
        environment_detect "$1" && ui_environment
    ' bash "$BATS_TEST_TMPDIR/os-release"
    [ "$status" -eq 0 ]
    [[ $output == *'Ubuntu de teste (ubuntu 26.04)'* ]]
    [[ $output == *'Arquitetura: aarch64'* ]]
    [[ $output == *'WSL: detectado'* ]]
}

@test "simulação resolve dependências e prescinde de gravação, rede e privilégios" {
    export SIDE_EFFECT="$BATS_TEST_TMPDIR/efeito"
    for command in apt apt-get curl wget sudo su mkdir mktemp mv rm touch flock; do
        cat > "$STUB_DIR/$command" <<'STUB'
#!/bin/bash
printf '%s\n' "$0" >> "$SIDE_EFFECT"
exit 91
STUB
        chmod +x "$STUB_DIR/$command"
    done

    run env PATH="$STUB_DIR:$PATH" bash "$PROJECT_ROOT/install.sh" \
        --dry-run --module demo-relatorio --module demo-relatorio
    [ "$status" -eq 0 ]
    [[ $output == *'demo/diretorio'*'demo/marcador'*'demo-relatorio/relatorio'* ]]
    [ "$(printf '%s\n' "$output" | grep -c '^  demo')" -eq 3 ]
    [ ! -e "$SIDE_EFFECT" ]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "menu textual aceita seleção múltipla e corrige entrada inválida" {
    run run_terminal $'99\n2 1\n' 'exec bash "$PROJECT_ROOT/install.sh" --text --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'Seleção inválida'* ]]
    [[ $output == *'demo/diretorio'*'demo/marcador'*'demo-relatorio/relatorio'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "seleciona o menu textual quando Gum está ausente do PATH" {
    ln -s /usr/bin/bash "$STUB_DIR/bash"
    ln -s /usr/bin/uname "$STUB_DIR/uname"
    ln -s /usr/bin/dirname "$STUB_DIR/dirname"
    run run_terminal $'1\n' 'PATH="$STUB_DIR" exec bash "$PROJECT_ROOT/install.sh" --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'Digite os números'*'demo/marcador'* ]]
    [[ $output != *'demo-relatorio/relatorio'* ]]
}

@test "Gum recebe opções em português e seleção múltipla produz o mesmo plano" {
    cat > "$STUB_DIR/gum" <<'STUB'
#!/bin/bash
[[ $1 == choose && " $* " == *' --no-limit '* && $* == *'Relatório de demonstração:demo-relatorio'* ]] || exit 91
printf '%s\n' demo-relatorio demo
STUB
    chmod +x "$STUB_DIR/gum"
    run run_terminal '' 'PATH="$STUB_DIR:$PATH" exec bash "$PROJECT_ROOT/install.sh" --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'demo/diretorio'*'demo/marcador'*'demo-relatorio/relatorio'* ]]
    [[ $output != *'Digite os números'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "aplicação no WSL é bloqueada mesmo com terminal" {
    run run_terminal $'s\n' 'WSL_DISTRO_NAME=Ubuntu exec bash "$PROJECT_ROOT/install.sh" --text --module demo'
    [ "$status" -eq 1 ]
    [[ $output == *'fora do WSL'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "recusar a confirmação ou encerrar a entrada preserva o estado" {
    run run_pop $'n\n' --text --module demo
    [ "$status" -eq 0 ]
    [[ $output == *'Executar o plano acima?'*'Operação cancelada.'* ]]
    run run_pop $'\004' --text --module demo
    [ "$status" -eq 0 ]
    [[ $output == *'Operação cancelada.'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "aplica todos os passos e repete o plano sem regravar os artefatos" {
    run run_pop $'s\n' --text --module demo-relatorio --module demo
    [ "$status" -eq 0 ]
    [[ $output == *'Plano concluído'* ]]
    local marker="$APP_STATE/demo/marcador.txt"
    local report="$APP_STATE/demo/relatorio.txt"
    [ -f "$marker" ]
    [ -f "$report" ]
    [ "$(grep -c $'\tconcluida$' "$APP_STATE/checkpoint.tsv")" -eq 3 ]
    [ "$(stat -c '%a' "$APP_STATE/checkpoint.tsv")" = 600 ]
    local before
    before=$(stat -c '%i:%y' "$marker" "$report")
    run run_pop $'s\n' --text --module demo --module demo-relatorio
    [ "$status" -eq 0 ]
    [[ $output == *'Substituir o checkpoint existente'* ]]
    [[ $output == *'demo-relatorio/relatorio [já atendida]'* ]]
    [ "$(stat -c '%i:%y' "$marker" "$report")" = "$before" ]
    [ "$(find "$APP_STATE/logs" -type f | wc -l)" -eq 2 ]
}

@test "checkpoint de falha preserva etapa concluída e retoma pelo menu" {
    cat > "$STUB_DIR/mv" <<'STUB'
#!/bin/bash
if [[ "${!#}" == */marcador.txt ]]; then
    exit 42
fi
exec /usr/bin/mv "$@"
STUB
    chmod +x "$STUB_DIR/mv"
    local original_path=$PATH
    export PATH="$STUB_DIR:$PATH"
    run run_pop $'s\n' --text --module demo
    export PATH="$original_path"
    [ "$status" -eq 1 ]
    [[ $output == *'falha na aplicação (código 42)'* ]]
    grep -q $'^etapa\tdemo/diretorio\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tdemo/marcador\tpendente$' "$APP_STATE/checkpoint.tsv"
    grep -q $'demo\tmarcador\tfalha na aplicação\t42' "$APP_STATE"/logs/*.log

    run run_pop $'1\ns\n' --text
    [ "$status" -eq 0 ]
    [[ $output == *'demo/diretorio [já atendida]'*'demo/marcador [concluída]'* ]]
    grep -q $'^etapa\tdemo/marcador\tconcluida$' "$APP_STATE/checkpoint.tsv"
}

@test "falha ao salvar preserva checkpoint e retomada aproveita a alteração anterior" {
    cat > "$STUB_DIR/mv" <<'STUB'
#!/bin/bash
if [[ "${!#}" == */checkpoint.tsv && -e $APP_STATE/demo/marcador.txt ]]; then
    exit 43
fi
exec /usr/bin/mv "$@"
STUB
    chmod +x "$STUB_DIR/mv"
    local original_path=$PATH
    export PATH="$STUB_DIR:$PATH"
    run run_pop $'s\n' --text --module demo
    export PATH="$original_path"
    [ "$status" -eq 1 ]
    [[ $output == *'falha ao gravar o checkpoint (código 43)'* ]]
    [ -f "$APP_STATE/demo/marcador.txt" ]
    grep -q $'^etapa\tdemo/marcador\tpendente$' "$APP_STATE/checkpoint.tsv"

    run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'demo/marcador [já atendida]'* ]]
    grep -q $'^etapa\tdemo/marcador\tconcluida$' "$APP_STATE/checkpoint.tsv"
}

@test "interrupção por SIGTERM preserva o último checkpoint e permite retomar" {
    cat > "$STUB_DIR/mv" <<'STUB'
#!/bin/bash
/usr/bin/mv "$@" || exit
if [[ "${!#}" == */marcador.txt ]]; then
    kill -TERM "$PPID"
fi
STUB
    chmod +x "$STUB_DIR/mv"
    local original_path=$PATH
    export PATH="$STUB_DIR:$PATH"
    run run_pop $'s\n' --text --module demo
    export PATH="$original_path"
    [ "$status" -eq 143 ]
    [[ $output == *'Execução interrompida'* ]]
    grep -q $'^etapa\tdemo/marcador\tpendente$' "$APP_STATE/checkpoint.tsv"
    grep -q $'execucao\tgeral\tinterrompida\t143' "$APP_STATE"/logs/*.log

    run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'demo/marcador [já atendida]'* ]]
}

@test "simulação de retomada preserva checkpoint e logs e execução corrige o estado" {
    run run_pop $'s\n' --text --module demo-relatorio
    [ "$status" -eq 0 ]
    printf 'arquivo alterado\n' > "$APP_STATE/demo/marcador.txt"
    local persisted
    persisted=$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log)
    run bash "$POP_FIXTURE" --dry-run --resume
    [ "$status" -eq 0 ]
    [[ $output == *'demo/marcador [alteração prevista]'* ]]
    [ "$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log)" = "$persisted" ]
    [ "$(cat "$APP_STATE/demo/marcador.txt")" = 'arquivo alterado' ]

    run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'demo/marcador [concluída]'* ]]
    [ "$(cat "$APP_STATE/demo/marcador.txt")" = 'Linux Setup: demonstração concluída.' ]
}

@test "retomada recusa checkpoint incompatível ou etapas fora de ordem" {
    run run_pop $'s\n' --text --module demo
    [ "$status" -eq 0 ]
    local checkpoint="$APP_STATE/checkpoint.tsv"
    sed -i 's/0123456789abcdef0123456789abcdef/1123456789abcdef0123456789abcdef/' "$checkpoint"
    run bash "$POP_FIXTURE" --dry-run --resume
    [ "$status" -eq 1 ]
    [[ $output == *'Checkpoint incompatível'* ]]

    sed -i 's/1123456789abcdef0123456789abcdef/0123456789abcdef0123456789abcdef/; /demo\/diretorio/s/concluida/pendente/' "$checkpoint"
    run bash "$POP_FIXTURE" --dry-run --resume
    [ "$status" -eq 1 ]
    [[ $output == *'Progresso fora de ordem'* ]]
}

@test "bloqueio impede aplicações simultâneas" {
    mkdir -p -m 700 "$APP_STATE"
    exec 9>> "$APP_STATE/execucao.lock"
    flock -n 9
    run run_pop $'s\n' --text --module demo
    exec 9>&-
    [ "$status" -eq 1 ]
    [[ $output == *'outra execução em andamento'* ]]
    [ ! -e "$APP_STATE/checkpoint.tsv" ]
    [ ! -d "$APP_STATE/logs" ]
}

@test "catálogo rejeita dependência ausente e circular" {
    run bash -c '
        source "$PROJECT_ROOT/install.sh"
        module_dependencies[demo]=ausente
        catalog_plan demo
    '
    [ "$status" -eq 1 ]
    [[ $output == *'Dependência ausente'* ]]
    run bash -c '
        source "$PROJECT_ROOT/install.sh"
        module_dependencies[demo]=demo-relatorio
        catalog_plan demo
    '
    [ "$status" -eq 1 ]
    [[ $output == *'Dependência circular'* ]]
}
