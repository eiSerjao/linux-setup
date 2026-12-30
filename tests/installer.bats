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
if [[ -n ${APT_TEST_HOOK:-} ]]; then
    source "$APT_TEST_HOOK"
fi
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
    [ "$output" = 'Linux Setup 0.3.0' ]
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

setup_apt() {
    export FAKE_APT_ROOT="$BATS_TEST_TMPDIR/fake-apt"
    mkdir -p "$FAKE_APT_ROOT/installed" "$FAKE_APT_ROOT/sources"
    local command
    for command in bash dirname uname stat flock mktemp mv mkdir rm awk sed readlink cat env script cp; do
        ln -s "/usr/bin/$command" "$STUB_DIR/$command"
    done
    for command in apt-cache apt-get dpkg-query sudo; do
        ln -s "$PROJECT_ROOT/tests/fake-apt.bash" "$STUB_DIR/$command"
    done
    cat > "$BATS_TEST_TMPDIR/apt-hook" <<'FIXTURE'
apt_vendor_file[vscode]=$FAKE_APT_ROOT/sources/vscode.sources
apt_vendor_file[dbeaver]=$FAKE_APT_ROOT/sources/linux-setup-dbeaver.sources
apt_download_key() {
    printf '%s %s\n' "$1" "$3" >> "$FAKE_APT_ROOT/downloads"
    printf '%s\n\n%s\n' '-----BEGIN PGP PUBLIC KEY BLOCK-----' '-----END PGP PUBLIC KEY BLOCK-----' > "$2"
}
apt_publish_source() {
    local name=${2##*/}
    if [[ -e $FAKE_APT_ROOT/sources/$name ]]; then
        return 72
    fi
    cp -- "$1" "$FAKE_APT_ROOT/sources/$name"
}
FIXTURE
    export APT_TEST_HOOK="$BATS_TEST_TMPDIR/apt-hook"
}

@test "perfil de desenvolvimento resolve 20 ferramentas e mantém a simulação somente leitura" {
    setup_apt
    run env PATH="$STUB_DIR" bash "$POP_FIXTURE" --dry-run --module desenvolvimento --module dev-psql
    [ "$status" -eq 0 ]
    [[ $output == *'dev-postgresql/pacote'*'dev-psql/pacote'*'dev-dbeaver/pacote'* ]]
    [ "$(printf '%s\n' "$output" | grep -c '^  dev-')" -eq 20 ]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "menu textual seleciona Git individualmente e recusar sudo mantém o estado intacto" {
    setup_apt
    PATH="$STUB_DIR" run run_pop $'4\ns\nn\n' --text
    [ "$status" -eq 0 ]
    [[ $output == *'dev-git/pacote'*'Autoriza sudo'*'cancelada'* ]]
    [[ $output != *'dev-gh/pacote'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "Gum oferece perfil completo e ferramentas individuais selecionáveis" {
    setup_apt
    cat > "$STUB_DIR/gum" <<'STUB'
#!/bin/bash
[[ $1 == choose && $* == *'Desenvolvimento completo'*':desenvolvimento'* &&
   $* == *'Cliente psql:dev-psql'* && $* == *'DBeaver Community:dev-dbeaver'* ]] || exit 91
printf '%s\n' dev-psql dev-jq
STUB
    chmod +x "$STUB_DIR/gum"
    PATH="$STUB_DIR" run run_terminal '' 'exec bash "$POP_FIXTURE" --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'dev-jq/pacote'*'dev-psql/pacote'* ]]
    [[ $output != *'dev-postgresql/pacote'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "instala apenas ferramentas selecionadas e não repete APT se já estão presentes" {
    setup_apt
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-npm --module dev-git
    [ "$status" -eq 0 ]
    [ "$(grep -c ' update$' "$FAKE_APT_ROOT/calls")" -eq 1 ]
    grep -q 'git=2.53.0-1ubuntu1' "$FAKE_APT_ROOT/calls"
    grep -q 'nodejs=22.22.3-1ubuntu1' "$FAKE_APT_ROOT/calls"
    grep -q 'npm=9.2.0-1' "$FAKE_APT_ROOT/calls"
    ! grep -q 'gh=' "$FAKE_APT_ROOT/calls"
    grep -q $'^plano\t2$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^perfil\tdesenvolvimento$' "$APP_STATE/checkpoint.tsv"
    grep -q $'dev-nodejs\tpacote\tconcluída\t0\tnodejs 22.22.3-1ubuntu1 já instalado' "$APP_STATE"/logs/*.log

    local before
    before=$(cat "$FAKE_APT_ROOT/calls")
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'dev-nodejs/pacote [já atendida]'* && $output != *'Autoriza sudo'* ]]
    [ "$(cat "$FAKE_APT_ROOT/calls")" = "$before" ]
}

@test "instala cliente psql sem servidor e perfil conjunto reaproveita cliente da engine" {
    setup_apt
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-psql
    [ "$status" -eq 0 ]
    grep -q 'postgresql-client=18+290ubuntu1' "$FAKE_APT_ROOT/calls"
    ! grep -q 'postgresql=' "$FAKE_APT_ROOT/calls"

    rm "$FAKE_APT_ROOT/installed/postgresql-client" "$FAKE_APT_ROOT/calls"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-postgresql --module dev-psql
    [ "$status" -eq 0 ]
    grep -q 'postgresql=18+290ubuntu1' "$FAKE_APT_ROOT/calls"
    ! grep -q 'postgresql-client=' "$FAKE_APT_ROOT/calls"
    [[ $output == *'postgresql-client-18 18.6-1ubuntu1 já instalado'* ]]
}

@test "prepara apenas as fontes assinadas de VS Code e DBeaver selecionadas" {
    setup_apt
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-vscode --module dev-dbeaver
    [ "$status" -eq 0 ]
    grep -q 'code=1.113.0-1' "$FAKE_APT_ROOT/calls"
    grep -q 'dbeaver-ce=26.2.5' "$FAKE_APT_ROOT/calls"
    grep -q 'https://packages.microsoft.com/keys/microsoft.asc SHA256:' "$FAKE_APT_ROOT/downloads"
    grep -q 'https://dbeaver.io/debs/dbeaver.gpg.key SHA256:' "$FAKE_APT_ROOT/downloads"
    grep -q '^Signed-By:$' "$FAKE_APT_ROOT/sources/vscode.sources"
    grep -q '^Suites: /$' "$FAKE_APT_ROOT/sources/linux-setup-dbeaver.sources"

    rm "$FAKE_APT_ROOT/installed/dbeaver-ce"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    [ "$(wc -l < "$FAKE_APT_ROOT/downloads")" -eq 2 ]
}

@test "dependência ausente ou fonte fora da lista não permite instalar npm" {
    setup_apt
    export FAKE_APT_MISSING=nodejs
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-npm
    [ "$status" -eq 1 ]
    [[ $output == *'Sem candidato de fonte oficial compatível para nodejs'* ]]
    ! grep -q ' install ' "$FAKE_APT_ROOT/calls"
    grep -q $'^etapa\tdev-npm/pacote\tpendente$' "$APP_STATE/checkpoint.tsv"

    unset FAKE_APT_MISSING
    export FAKE_APT_FOREIGN=nodejs
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 1 ]
    ! grep -q ' install ' "$FAKE_APT_ROOT/calls"
}

@test "falha de rede na atualização preserva o checkpoint e permite retomar" {
    setup_apt
    export FAKE_APT_UPDATE_STATUS=42
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-git
    [ "$status" -eq 1 ]
    [[ $output == *'falha na aplicação (código 42)'* ]]
    grep -q $'^etapa\tdev-git/pacote\tpendente$' "$APP_STATE/checkpoint.tsv"
    ! grep -q ' install ' "$FAKE_APT_ROOT/calls"

    unset FAKE_APT_UPDATE_STATUS
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q $'^etapa\tdev-git/pacote\tconcluida$' "$APP_STATE/checkpoint.tsv"
}

@test "retomada de falha de instalação mantém a ferramenta anterior e registra versões" {
    setup_apt
    export FAKE_APT_INSTALL_FAIL=gh
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-gh --module dev-git
    [ "$status" -eq 1 ]
    grep -q $'^etapa\tdev-git/pacote\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tdev-gh/pacote\tpendente$' "$APP_STATE/checkpoint.tsv"

    unset FAKE_APT_INSTALL_FAIL
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    [ "$(grep -c 'git=' "$FAKE_APT_ROOT/calls")" -eq 1 ]
    [ "$(grep -c 'gh=' "$FAKE_APT_ROOT/calls")" -eq 2 ]
    [[ $output == *'dev-gh/pacote [concluída]'* ]]
}

@test "retoma checkpoint de demonstração da v0.2 no formato original" {
    mkdir -p -m 700 "$APP_STATE"
    printf '%s\n' $'esquema\t1' $'plano\t1' \
        $'ambiente\t0123456789abcdef0123456789abcdef:pop:26.04:x86_64:0' \
        $'perfil\tdemonstracao' $'modulo\tdemo' \
        $'etapa\tdemo/diretorio\tpendente' $'etapa\tdemo/marcador\tpendente' \
        > "$APP_STATE/checkpoint.tsv"
    run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q $'^plano\t1$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tdemo/marcador\tconcluida$' "$APP_STATE/checkpoint.tsv"
}
