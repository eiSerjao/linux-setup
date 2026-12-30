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
    [ "$output" = 'Linux Setup 0.6.0' ]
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
    ln -s /usr/bin/realpath "$STUB_DIR/realpath"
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
    for command in bash dirname uname stat flock mktemp mv mkdir rm awk sed readlink realpath cat env script cp cmp; do
        ln -s "/usr/bin/$command" "$STUB_DIR/$command"
    done
    for command in apt-cache apt-get dpkg-query sudo; do
        ln -s "$PROJECT_ROOT/tests/fake-apt.bash" "$STUB_DIR/$command"
    done
    cat > "$BATS_TEST_TMPDIR/apt-hook" <<'FIXTURE'
apt_sources_file=$FAKE_APT_ROOT/sources.list
apt_sources_dir=$FAKE_APT_ROOT/sources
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

setup_apps() {
    setup_apt
    export HOME="$BATS_TEST_TMPDIR/app-home"
    export XDG_DATA_HOME="$HOME/.local/share"
    mkdir -p "$HOME" "$FAKE_APT_ROOT/system-flatpak"
    local command
    for command in ln tar base64; do
        ln -s "/usr/bin/$command" "$STUB_DIR/$command"
    done
    for command in dpkg-deb flatpak; do
        ln -s "$PROJECT_ROOT/tests/fake-apps.bash" "$STUB_DIR/$command"
    done
    cat >> "$APT_TEST_HOOK" <<'FIXTURE'
apt_vendor_file[brave]=$FAKE_APT_ROOT/sources/brave-browser-release.sources
environment_command_path() {
    if [[ $1 == flatpak && ! -f $FAKE_APT_ROOT/installed/flatpak ]]; then
        return 1
    fi
    type -P "$1"
}
flatpak_installation_path() {
    if [[ $1 == user ]]; then
        printf '%s/flatpak\n' "$XDG_DATA_HOME"
    else
        printf '%s/system-flatpak\n' "$FAKE_APT_ROOT"
    fi
}
download_verified() {
    printf '%s %s\n' "$1" "$3" >> "$FAKE_APT_ROOT/downloads"
    case "$1" in
        *"${FAKE_DOWNLOAD_FAIL:-impossible-download-match}"*) return 44 ;;
        *persistent.oaistatic.com/*/chatgpt_26.1218.102019_amd64.deb)
            [[ $3 == SHA256:1b51bd484ca2c148fd7bee1f10254dce95750dc8c8853d6e8aa9c10072b6e90b ]] || return 45
            printf '26.1218.102019\n' > "$2"
            ;;
        *artcraft*) printf '0.21.3-1\n' > "$2" ;;
        *obsidian*) printf '1.16.2\n' > "$2" ;;
        *flathub*) printf 'descritor\n' > "$2" ;;
        *reaper*)
            mkdir -p "$FAKE_APT_ROOT/reaper_linux_x86_64/REAPER" || return
            printf '#!/bin/bash\nexit 0\n' > "$FAKE_APT_ROOT/reaper_linux_x86_64/REAPER/reaper" || return
            /usr/bin/chmod +x "$FAKE_APT_ROOT/reaper_linux_x86_64/REAPER/reaper" || return
            tar -cJf "$2" -C "$FAKE_APT_ROOT" reaper_linux_x86_64/REAPER
            ;;
        *) return 95 ;;
    esac
}
FIXTURE
    # GNU tar usa xz para compactar e descompactar o arquivo de teste.
    ln -s /usr/bin/xz "$STUB_DIR/xz"
}

@test "categorias de aplicativos preservam a prévia offline e mostram tamanho e orientações" {
    setup_apps
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run \
        --module produtividade --module criativos --module utilitarios
    [ "$status" -eq 0 ]
    [[ $output == *'app-chatgpt/instalacao [alteração prevista]'*'Linux Preview'*'Pop!_OS fora do suporte formal'* ]]
    [[ $output == *'app-resolve/instalacao [orientação oficial]'*'32 GB RAM'* ]]
    [[ $output == *'app-artcraft/instalacao'*'pacote ≈ 53 MiB instalado'* ]]
    [[ $output == *'app-rclone/instalacao'*'candidato local 1.0-1'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$XDG_DATA_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
    [ ! -e "$FAKE_APT_ROOT/flatpak-calls" ]
}

@test "seleção manual no menu textual só exibe as referências oficiais" {
    setup_apps
    PATH="$STUB_DIR" run run_pop $'34\n' --text
    [ "$status" -eq 0 ]
    [[ $output == *'app-resolve/instalacao [orientação oficial]'* ]]
    [[ $output != *'Executar o plano acima?'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "comunicação via Flatpak instala somente os apps selecionados e seus pré-requisitos" {
    setup_apps
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module comunicacao --module app-discord
    [ "$status" -eq 0 ]
    grep -q 'flatpak=1.0-1' "$FAKE_APT_ROOT/calls"
    grep -q 'remote-add --user --if-not-exists flathub' "$FAKE_APT_ROOT/flatpak-calls"
    grep -q 'flathub app/com.discordapp.Discord/x86_64/stable' "$FAKE_APT_ROOT/flatpak-calls"
    grep -q 'flathub app/org.telegram.desktop/x86_64/stable' "$FAKE_APT_ROOT/flatpak-calls"
    ! grep -q 'com.obsproject.Studio' "$FAKE_APT_ROOT/flatpak-calls"
    grep -q $'^plano\t3$' "$APP_STATE/checkpoint.tsv"
    grep -q $'app-discord\tinstalacao\tconcluída\t0\tFlatpak 1.2.3 (user)' "$APP_STATE"/logs/*.log

    local before
    before=$(cat "$FAKE_APT_ROOT/flatpak-calls")
    local state_before
    state_before=$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log)
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --resume
    [ "$status" -eq 0 ]
    [ "$(cat "$FAKE_APT_ROOT/flatpak-calls")" = "$before" ]
    [ "$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log)" = "$state_before" ]
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output != *'Autoriza sudo'* ]]
    [ "$(cat "$FAKE_APT_ROOT/flatpak-calls")" = "$before" ]
}

@test "Discord em DEB e Telegram em Flatpak de sistema são preservados sem duplicar dependências" {
    setup_apps
    printf '0.0.99\n' > "$FAKE_APT_ROOT/installed/discord"
    local check_file="$FAKE_APT_ROOT/system-flatpak/app/org.telegram.desktop/x86_64/stable/active/metadata"
    mkdir -p "${check_file%/*}"
    touch "$check_file"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module comunicacao
    [ "$status" -eq 0 ]
    [[ $output == *'discord 0.0.99 (dpkg)'*'Flatpak 1.2.3 (system)'* ]]
    [[ $output == *'dispensado: os aplicativos selecionados já estão instalados'* ]]
    [[ $output != *'Autoriza sudo'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/flatpak-calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "Brave existente em Flatpak do usuário dispensa APT e troca de canal" {
    setup_apps
    local check_file="$XDG_DATA_HOME/flatpak/app/com.brave.Browser/x86_64/stable/active/metadata"
    mkdir -p "${check_file%/*}"
    touch "$check_file"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module app-brave
    [ "$status" -eq 0 ]
    [[ $output == *'Flatpak 1.2.3 (user)'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "Brave em APT usa apenas o repositório oficial estável" {
    setup_apps
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-brave
    [ "$status" -eq 0 ]
    grep -q '^URIs: https://brave-browser-apt-release.s3.brave.com$' \
        "$FAKE_APT_ROOT/sources/brave-browser-release.sources"
    grep -q '^Suites: stable$' "$FAKE_APT_ROOT/sources/brave-browser-release.sources"
    grep -q '^Signed-By:$' "$FAKE_APT_ROOT/sources/brave-browser-release.sources"
    grep -q 'brave-browser=1.89.0' "$FAKE_APT_ROOT/calls"
}

@test "falha no download do launcher mantém a etapa anterior e retomada instala somente o DEB oficial" {
    setup_apps
    export FAKE_DOWNLOAD_FAIL=artcraft
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-libreoffice --module app-artcraft
    [ "$status" -eq 1 ]
    [[ $output == *'falha na aplicação (código 44)'* ]]
    grep -q $'^etapa\tapp-libreoffice/instalacao\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tapp-artcraft/instalacao\tpendente$' "$APP_STATE/checkpoint.tsv"

    unset FAKE_DOWNLOAD_FAIL
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    [ "$(grep -c 'libreoffice=' "$FAKE_APT_ROOT/calls")" -eq 1 ]
    grep -q 'github.com/storytold/craft-launcher/releases/download/v0.21.3/.* SHA256:' "$FAKE_APT_ROOT/downloads"
    grep -q '/artcraft-launcher.deb$' "$FAKE_APT_ROOT/calls"
    [ "$(cat "$FAKE_APT_ROOT/installed/artcraft-launcher")" = '0.21.3-1' ]
}

@test "DEB com arquitetura divergente falha antes de executar APT privilegiado" {
    setup_apps
    export FAKE_DEB_ARCH=arm64
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-obsidian
    [ "$status" -eq 1 ]
    [[ $output == *'não corresponde ao pacote, à versão ou à arquitetura esperada'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    grep -q $'^etapa\tapp-obsidian/instalacao\tpendente$' "$APP_STATE/checkpoint.tsv"
}

@test "REAPER instala localmente e checkpoint retoma instalação e atalho sem sudo" {
    setup_apps
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module app-reaper
    [ "$status" -eq 0 ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ -x "$HOME/.local/bin/reaper" ]
    grep -q $'^etapa\tapp-reaper/instalacao\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tapp-reaper/atalho\tconcluida$' "$APP_STATE/checkpoint.tsv"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [ "$(wc -l < "$FAKE_APT_ROOT/downloads")" -eq 1 ]
}

@test "Flathub inseguro no escopo do usuário bloqueia a nova instalação sem alterar a origem" {
    setup_apps
    mkdir -p "$XDG_DATA_HOME/flatpak/repo"
    local config="$XDG_DATA_HOME/flatpak/repo/config"
    printf '%s\n' '[remote "flathub"]' 'url=https://dl.flathub.org/repo/' \
        'gpg-verify=true' 'gpg-verify-summary=true' 'gpg-verify=false' > "$config"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-discord
    [ "$status" -eq 1 ]
    [[ $output == *'configuração conflitante'* ]]
    grep -q '^gpg-verify=false$' "$config"
    printf '%s\n' '[remote "flathub"]' 'url=https://dl.flathub.org/repo/' 'gpg-verify=true' > "$config"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-discord
    [ "$status" -eq 1 ]
    [[ $output == *'configuração conflitante'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "Flatpak já disponível permite adicionar Flathub e OBS sem pedir sudo" {
    setup_apps
    printf '1.16.6-1\n' > "$FAKE_APT_ROOT/installed/flatpak"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module app-obs
    [ "$status" -eq 0 ]
    [[ $output != *'Autoriza sudo'* ]]
    grep -q 'app/com.obsproject.Studio/x86_64/stable' "$FAKE_APT_ROOT/flatpak-calls"
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "Gum oferece a categoria nova e itens informativos no mesmo plano" {
    setup_apps
    cat > "$STUB_DIR/gum" <<'STUB'
#!/bin/bash
[[ $1 == choose && $* == *'Ferramentas criativas completas:criativos'* &&
   $* == *'ChatGPT Desktop oficial:app-chatgpt'* ]] || exit 91
printf '%s\n' criativos app-chatgpt
STUB
    chmod +x "$STUB_DIR/gum"
    PATH="$STUB_DIR" run run_terminal '' 'exec bash "$POP_FIXTURE" --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'app-artcraft/instalacao'* && $output == *'app-chatgpt/instalacao [alteração prevista]'* ]]
    [[ $output == *'app-resolve/instalacao [orientação oficial]'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "ChatGPT instala o DEB oficial versionado após autorização e reaproveita a instalação" {
    setup_apps
    PATH="$STUB_DIR" run run_pop $'s\nn\n' --text --module app-chatgpt
    [ "$status" -eq 0 ]
    [[ $output == *'Autoriza sudo'*'Operação cancelada.'* ]]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$XDG_STATE_HOME" ]

    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-chatgpt
    [ "$status" -eq 0 ]
    [[ $output == *'app-chatgpt/instalacao [concluída]'*'26.1218.102019 (dpkg)'* ]]
    grep -q 'https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1218.102019_amd64.deb SHA256:' "$FAKE_APT_ROOT/downloads"
    grep -q '/chatgpt.deb$' "$FAKE_APT_ROOT/calls"
    grep -q $'^etapa\tapp-chatgpt/instalacao\tconcluida$' "$APP_STATE/checkpoint.tsv"

    local apt_calls
    apt_calls=$(cat "$FAKE_APT_ROOT/calls")
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'app-chatgpt/instalacao [já atendida]'* ]]
    [[ $output != *'Autoriza sudo'* ]]
    [ "$(cat "$FAKE_APT_ROOT/calls")" = "$apt_calls" ]
    [ "$(wc -l < "$FAKE_APT_ROOT/downloads")" -eq 1 ]
}

@test "falha de validação do ChatGPT preserva a etapa pendente e indica a instalação manual" {
    setup_apps
    export FAKE_DOWNLOAD_FAIL=chatgpt
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-chatgpt
    [ "$status" -eq 1 ]
    [[ $output == *'instalação manual do ChatGPT Desktop'*'https://learn.chatgpt.com/docs/linux/linux-app'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    grep -q $'^etapa\tapp-chatgpt/instalacao\tpendente$' "$APP_STATE/checkpoint.tsv"

    unset FAKE_DOWNLOAD_FAIL
    export FAKE_DEB_ARCH=arm64
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 1 ]
    [[ $output == *'não corresponde ao pacote, à versão ou à arquitetura esperada'*'instalação manual do ChatGPT Desktop'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    grep -q $'^etapa\tapp-chatgpt/instalacao\tpendente$' "$APP_STATE/checkpoint.tsv"
}

@test "checkpoints de orientação da v0.4.0 revalidam o ChatGPT antes da instalação" {
    setup_apps
    mkdir -p -m 700 "$APP_STATE"
    printf '%s\n' $'esquema\t1' $'plano\t3' \
        $'ambiente\t0123456789abcdef0123456789abcdef:pop:26.04:x86_64:0' \
        $'perfil\taplicativos' $'modulo\tapp-chatgpt' $'modulo\tapp-vlc' \
        $'etapa\tapp-chatgpt/instalacao\tconcluida' $'etapa\tapp-vlc/instalacao\tconcluida' \
        > "$APP_STATE/checkpoint.tsv"
    printf '3.0.23-1\n' > "$FAKE_APT_ROOT/installed/vlc"
    local checkpoint_before
    checkpoint_before=$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv")
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --resume
    [ "$status" -eq 0 ]
    [[ $output == *'app-chatgpt/instalacao [alteração prevista]'*'app-vlc/instalacao [já atendida]'* ]]
    [ "$(stat -c '%i:%y:%s' "$APP_STATE/checkpoint.tsv")" = "$checkpoint_before" ]
    [ ! -e "$APP_STATE/logs" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]

    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q '/chatgpt.deb$' "$FAKE_APT_ROOT/calls"
    ! grep -q 'vlc=' "$FAKE_APT_ROOT/calls"
    grep -q $'^plano\t3$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tapp-chatgpt/instalacao\tconcluida$' "$APP_STATE/checkpoint.tsv"
}

setup_workstation() {
    setup_apps
    export XDG_CONFIG_HOME="$HOME/.config"
    export PROBE_ROOT="$BATS_TEST_TMPDIR/inventario"
    mkdir -p "$XDG_CONFIG_HOME" "$PROBE_ROOT/sys" "$PROBE_ROOT/proc"
    local command
    for command in realpath sha256sum diff grep readlink timeout lsblk; do
        [[ -e "$STUB_DIR/$command" ]] || ln -s "/usr/bin/$command" "$STUB_DIR/$command"
    done
    cat >> "$APT_TEST_HOOK" <<'FIXTURE'
hardware_sys_root=$PROBE_ROOT/sys
hardware_proc_root=$PROBE_ROOT/proc
FIXTURE
}

@test "HomeLab reusa o rclone existente e resolve apenas pacotes dos clientes" {
    setup_workstation
    printf '1.60.1-1\n' > "$FAKE_APT_ROOT/installed/rclone"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module homelab
    [ "$status" -eq 0 ]
    [[ $output == *'rclone 1.60.1-1 (dpkg)'* ]]
    for package in openssh-client rsync smbclient sshfs remmina wakeonlan; do
        grep -q "install .* $package=" "$FAKE_APT_ROOT/calls"
    done
    ! grep -Eq ' (rclone|openssh-server|samba)=' "$FAKE_APT_ROOT/calls"
    [ ! -e "$HOME/.ssh/config" ]
    grep -q $'^plano\t4$' "$APP_STATE/checkpoint.tsv"
}

@test "alias HomeLab preserva verificações SSH e reverte a configuração com cópia privada" {
    setup_workstation
    mkdir "$HOME/.ssh"
    local original=$BATS_TEST_TMPDIR/original-ssh
    printf 'Host *\n    StrictHostKeyChecking yes\n    UserKnownHostsFile ~/.ssh/known_hosts\n' > "$original"
    cp "$original" "$HOME/.ssh/config"
    printf '1:10.2p1-2\n' > "$FAKE_APT_ROOT/installed/openssh-client"
    cat > "$STUB_DIR/ssh" <<'STUB'
#!/bin/bash
printf 'conexão indevida\n' > "$FAKE_APT_ROOT/ssh-called"
exit 99
STUB
    chmod +x "$STUB_DIR/ssh"

    PATH="$STUB_DIR" run run_pop $'s\nhost-exclusivo.invalid\nusuario-teste\n2222\ns\n' --text --module hl-alias
    [ "$status" -eq 0 ]
    grep -q '^Host homelab$' "$HOME/.ssh/config"
    grep -q '^    Port 2222$' "$HOME/.ssh/config"
    grep -q '^    StrictHostKeyChecking yes$' "$HOME/.ssh/config"
    cmp "$original" "$APP_STATE/backups/ssh/"backup-*/before
    [ "$(stat -c '%a' "$HOME/.ssh/config")" = 600 ]
    ! grep -Eq 'host-exclusivo|usuario-teste' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log
    [ ! -e "$FAKE_APT_ROOT/ssh-called" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]

    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'entrada homelab existente preservada'* ]]
    [ "$(find "$APP_STATE/backups/ssh" -name before | wc -l)" -eq 1 ]

    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module undo-ssh
    [ "$status" -eq 0 ]
    cmp "$original" "$HOME/.ssh/config"
}

@test "alias HomeLab rejeita diretivas inseridas no endereço e retoma sem configurar servidor" {
    setup_workstation
    printf '1:10.2p1-2\n' > "$FAKE_APT_ROOT/installed/openssh-client"
    PATH="$STUB_DIR" run run_pop $'s\nhost.org ProxyCommand=unsafe\noperador\n22\n' --text --module hl-alias
    [ "$status" -eq 1 ]
    [[ $output == *'Endereço, usuário ou porta SSH inválidos'* ]]
    [ ! -e "$HOME/.ssh/config" ]
    grep -q $'^etapa\thl-alias/configuracao\tpendente$' "$APP_STATE/checkpoint.tsv"
    PATH="$STUB_DIR" run run_pop $'s\n192.0.2.12\noperador\n\ns\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q '^    Port 22$' "$HOME/.ssh/config"
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "alias SSH com Include pede revisão manual e preserva o arquivo existente" {
    setup_workstation
    mkdir "$HOME/.ssh"
    printf 'Include ~/.ssh/conf.d/*\n' > "$HOME/.ssh/config"
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --module hl-alias
    [ "$status" -eq 1 ]
    [[ $output == *'Include ou Match requer revisão manual'* ]]
    [ "$(cat "$HOME/.ssh/config")" = 'Include ~/.ssh/conf.d/*' ]
    [ ! -e "$XDG_STATE_HOME" ]
}

@test "diagnóstico de AudioBox e COSMIC no dry-run não solicita arquivo, rede ou gravação" {
    setup_workstation
    local usb="$PROBE_ROOT/sys/bus/usb/devices/1-1"
    mkdir -p "$usb" "$usb:1.0" "$PROBE_ROOT/proc/asound"
    printf '194f\n' > "$usb/idVendor"
    printf '0302\n' > "$usb/idProduct"
    printf 'AudioBox USB 96\n' > "$usb/product"
    printf '01\n' > "$usb:1.0/bInterfaceClass"
    ln -s '/mock/drivers/snd-usb-audio' "$usb:1.0/driver"
    printf 'AudioBox (placa de teste)\n' > "$PROBE_ROOT/proc/asound/cards"
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --module hardware --module migracao --module cosmic
    [ "$status" -eq 0 ]
    [[ $output == *'AudioBox USB 96 (194f:0302), driver snd-usb-audio'* ]]
    [[ $output == *'Brave Sync'*'pedir um arquivo de backup local'* ]]
    [[ $output == *'COSMIC > Área de trabalho > Aparência'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
}

@test "consulta de firmware usa o modo de leitura e pode ser retomada após falha" {
    setup_workstation
    cat > "$STUB_DIR/fwupdmgr" <<'STUB'
#!/bin/bash
printf '%s\n' "$*" >> "$FAKE_APT_ROOT/firmware"
[[ $* == '--no-metadata-check --no-unreported-check get-updates' ]] || exit 93
exit "${FAKE_FW_STATUS:-2}"
STUB
    chmod +x "$STUB_DIR/fwupdmgr"
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --module hw-firmware
    [ "$status" -eq 0 ]
    [ ! -e "$FAKE_APT_ROOT/firmware" ]
    export FAKE_FW_STATUS=42
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module hw-firmware
    [ "$status" -eq 1 ]
    grep -q $'^etapa\thw-firmware/configuracao\tpendente$' "$APP_STATE/checkpoint.tsv"
    unset FAKE_FW_STATUS
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q $'^etapa\thw-firmware/configuracao\tconcluida$' "$APP_STATE/checkpoint.tsv"
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "migração copia Git e rclone sem expor dados e reaproveita checkpoints completos" {
    setup_workstation
    local git_source="$BATS_TEST_TMPDIR/backup git" rclone_source="$BATS_TEST_TMPDIR/backup rclone"
    printf '[user]\nname = CONFIG-PRIVADA-TESTE\n' > "$git_source"
    printf '[remote]\ntoken = CONFIG-PRIVADA-TESTE\n' > "$rclone_source"
    printf '# anterior\n' > "$HOME/.gitconfig"
    PATH="$STUB_DIR" run run_pop "$(printf 's\n%s\ns\n%s\ns' "$git_source" "$rclone_source")"$'\n' \
        --text --module mig-git --module mig-rclone
    [ "$status" -eq 0 ]
    cmp "$git_source" "$HOME/.gitconfig"
    cmp "$rclone_source" "$XDG_CONFIG_HOME/rclone/rclone.conf"
    [ "$(stat -c '%a' "$XDG_CONFIG_HOME/rclone/rclone.conf")" = 600 ]
    ! grep -Eq 'CONFIG-PRIVADA-TESTE|backup git|backup rclone' "$APP_STATE/checkpoint.tsv" "$APP_STATE"/logs/*.log
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'restauração anterior verificada'* ]]
    [[ $output != *'Caminho absoluto'* ]]
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module undo-rclone
    [ "$status" -eq 0 ]
    [ ! -e "$XDG_CONFIG_HOME/rclone/rclone.conf" ]
}

@test "falha de publicação no VS Code preserva original e permite retomar" {
    setup_workstation
    local target="$XDG_CONFIG_HOME/Code/User/settings.json"
    local source="$BATS_TEST_TMPDIR/config-vscode.json"
    mkdir -p "${target%/*}"
    printf '{"editor.fontSize": 12}\n' > "$target"
    printf '{"editor.fontSize": 14}\n' > "$source"
    rm "$STUB_DIR/mv"
    cat > "$STUB_DIR/mv" <<'STUB'
#!/bin/bash
if [[ "${!#}" == */settings.json ]]; then
    exit 43
fi
exec /usr/bin/mv "$@"
STUB
    chmod +x "$STUB_DIR/mv"
    PATH="$STUB_DIR" run run_pop "$(printf 's\n%s\ns' "$source")"$'\n' --text --module mig-vscode
    [ "$status" -eq 1 ]
    [[ $output == *'código 43'* ]]
    grep -q '12' "$target"
    grep -q $'^etapa\tmig-vscode/configuracao\tpendente$' "$APP_STATE/checkpoint.tsv"
    rm "$STUB_DIR/mv"
    ln -s /usr/bin/mv "$STUB_DIR/mv"
    PATH="$STUB_DIR" run run_pop "$(printf 's\n%s\ns' "$source")"$'\n' --text --resume
    [ "$status" -eq 0 ]
    cmp "$source" "$target"
    printf '{"editor.fontSize": 15}\n' > "$target"
    PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run --module undo-vscode
    [ "$status" -eq 1 ]
    [[ $output == *'configuração alterada após a aplicação'* ]]
    grep -q '15' "$target"
}

@test "cópia COSMIC preserva a árvore ativa e não repete snapshot de conteúdo idêntico" {
    setup_workstation
    mkdir -p "$XDG_CONFIG_HOME/cosmic/com.system76.CosmicTerm/v1"
    local live="$XDG_CONFIG_HOME/cosmic/com.system76.CosmicTerm/v1/font_name"
    printf '"JetBrains Mono"\n' > "$live"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --module cosmic-backup
    [ "$status" -eq 0 ]
    local record
    record=$(cat "$APP_STATE/backups/cosmic/current")
    cmp "$live" "$APP_STATE/backups/cosmic/$record/preferences/com.system76.CosmicTerm/v1/font_name"
    [ "$(stat -c '%a' "$APP_STATE/backups/cosmic/$record")" = 700 ]
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'cópia COSMIC atualizada'* ]]
    [ "$(cat "$APP_STATE/backups/cosmic/current")" = "$record" ]
    [ "$(find "$APP_STATE/backups/cosmic" -type d -name 'backup-*' | wc -l)" -eq 1 ]
}

@test "Gum apresenta opções dos quatro módulos da estação" {
    setup_workstation
    cat > "$STUB_DIR/gum" <<'STUB'
#!/bin/bash
[[ $1 == choose && $* == *':hl-alias'* && $* == *':hw-audio'* &&
   $* == *':mig-brave-html'* && $* == *':cosmic-backup'* ]] || exit 91
printf '%s\n' hl-rclone cosmic-tema
STUB
    chmod +x "$STUB_DIR/gum"
    PATH="$STUB_DIR" run run_terminal '' 'exec bash "$POP_FIXTURE" --dry-run'
    [ "$status" -eq 0 ]
    [[ $output == *'app-rclone/instalacao'*'cosmic-tema/configuracao [orientação]'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
}

@test "uma etapa administrativa nova após a prévia exige outra autorização" {
    setup_apt
    printf '2.53.0-1ubuntu1\n' > "$FAKE_APT_ROOT/installed/git"
    cat >> "$APT_TEST_HOOK" <<'FIXTURE'
ui_confirm() {
    if [[ $1 == 'Autoriza sudo'* ]]; then
        rm -- "$FAKE_APT_ROOT/installed/git"
    fi
}
FIXTURE
    PATH="$STUB_DIR" run run_pop '' --text --module dev-git --module dev-gh
    [ "$status" -eq 1 ]
    [[ $output == *'alteração administrativa fora da prévia aprovada'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    grep -q $'^etapa\tdev-git/pacote\tpendente$' "$APP_STATE/checkpoint.tsv"
}

@test "APT rejeita fonte ativa com dispensa de assinatura e ignora a entrada desativada" {
    setup_apt
    printf '%s\n' 'deb [arch=amd64 trusted=yes] https://example.invalid/ubuntu resolute main' > "$FAKE_APT_ROOT/sources.list"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module dev-git
    [ "$status" -eq 1 ]
    [[ $output == *'dispensar a verificação de assinaturas'* ]]
    [ ! -e "$FAKE_APT_ROOT/calls" ]

    rm "$FAKE_APT_ROOT/sources.list"
    printf '%s\n' 'Types: deb' 'URIs: https://example.invalid/ubuntu' 'Suites: resolute' \
        'Components: main' 'Allow-Insecure: true' > "$FAKE_APT_ROOT/sources/extra.sources"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 1 ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]

    printf 'Enabled: no\n' >> "$FAKE_APT_ROOT/sources/extra.sources"
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --resume
    [ "$status" -eq 0 ]
    grep -q 'git=2.53.0-1ubuntu1' "$FAKE_APT_ROOT/calls"
}

@test "DEB com hash divergente na cópia protegida não chega ao APT" {
    setup_apps
    export FAKE_DEB_STAGED_MISMATCH=1
    PATH="$STUB_DIR" run run_pop $'s\ns\n' --text --module app-chatgpt
    [ "$status" -eq 1 ]
    [[ $output == *'cópia protegida do DEB não corresponde'* ]]
    ! grep -q 'apt-get .* install ' "$FAKE_APT_ROOT/calls"
    [ ! -e "$FAKE_APT_ROOT/installed/chatgpt" ]
    [ "$(find "$FAKE_APT_ROOT" -maxdepth 1 -name 'privado-*' | wc -l)" -eq 0 ]
    grep -q $'^etapa\tapp-chatgpt/instalacao\tpendente$' "$APP_STATE/checkpoint.tsv"
}

@test "estado e registros privados são recusados dentro do repositório mesmo na prévia" {
    local private_path="$PROJECT_ROOT/.estado-auditoria-teste"
    run env XDG_STATE_HOME="$private_path" bash "$PROJECT_ROOT/install.sh" --dry-run --module demo
    [ "$status" -eq 1 ]
    [[ $output == *'devem ficar fora do repositório'* ]]
    [ ! -e "$private_path" ]
}

@test "migração de conteúdo idêntico retoma sem pedir novamente nem copiar dados privados" {
    setup_workstation
    local source="$BATS_TEST_TMPDIR/mesmo-arquivo"
    printf 'CONTEUDO-PRIVADO-IDENTICO\n' > "$source"
    cp "$source" "$HOME/.gitconfig"
    PATH="$STUB_DIR" run run_pop "$(printf 's\n%s' "$source")"$'\n' --text --module mig-git
    [ "$status" -eq 0 ]
    [ "$(find "$APP_STATE/backups" -type f -name before | wc -l)" -eq 0 ]
    ! grep -R -q 'CONTEUDO-PRIVADO-IDENTICO' "$APP_STATE/backups"
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'restauração anterior verificada'* && $output != *'arquivo de backup local (entrada'* ]]
    cmp "$source" "$HOME/.gitconfig"
}

@test "edição durante a preparação da restauração não é sobrescrita" {
    setup_workstation
    local target="$HOME/.gitconfig"
    export AUDIT_SOURCE="$BATS_TEST_TMPDIR/backup-edicao"
    export AUDIT_TARGET="$target"
    printf 'origem\n' > "$AUDIT_SOURCE"
    printf 'antes\n' > "$target"
    rm "$STUB_DIR/cat"
    cat > "$STUB_DIR/cat" <<'STUB'
#!/bin/bash
/usr/bin/cat "$@" || exit
if [[ "${!#}" == "$AUDIT_SOURCE" ]]; then
    printf 'edição externa\n' > "$AUDIT_TARGET"
fi
STUB
    chmod +x "$STUB_DIR/cat"
    PATH="$STUB_DIR" run run_pop "$(printf 's\n%s\ns' "$AUDIT_SOURCE")"$'\n' --text --module mig-git
    [ "$status" -eq 1 ]
    [ "$(cat "$target")" = 'edição externa' ]
    [ "$(cat "$APP_STATE/backups/git/"backup-*/before)" = 'antes' ]
    grep -q $'^etapa\tmig-git/configuracao\tpendente$' "$APP_STATE/checkpoint.tsv"
}

@test "plano integrado aplica e retoma todos os perfis principais em um Pop simulado" {
    setup_workstation
    local fixture="$BATS_TEST_TMPDIR/config-integracao"
    mkdir -p "$XDG_CONFIG_HOME/cosmic/com.system76.CosmicTerm/v1"
    printf '"JetBrains Mono"\n' > "$XDG_CONFIG_HOME/cosmic/com.system76.CosmicTerm/v1/font_name"
    printf '{}\n' > "$fixture"
    cat > "$STUB_DIR/fwupdmgr" <<'STUB'
#!/bin/bash
[[ $* == '--no-metadata-check --no-unreported-check get-updates' ]] || exit 93
exit 2
STUB
    chmod +x "$STUB_DIR/fwupdmgr"
    local -a profiles=(--module demo-relatorio --module desenvolvimento --module produtividade --module criativos
        --module multimidia --module comunicacao --module utilitarios --module homelab --module hl-alias
        --module hardware --module hw-pavucontrol --module migracao --module cosmic --module cosmic-fira-code)
    FAKE_APT_READ_ONLY=1 PATH="$STUB_DIR" run bash "$POP_FIXTURE" --dry-run "${profiles[@]}"
    [ "$status" -eq 0 ]
    [[ $output == *'candidato local 2.53.0-1ubuntu1'* ]]
    [ ! -e "$XDG_STATE_HOME" ]
    [ ! -e "$FAKE_APT_ROOT/cache-mutations" ]
    [ ! -e "$FAKE_APT_ROOT/calls" ]
    [ ! -e "$FAKE_APT_ROOT/downloads" ]
    [ ! -e "$FAKE_APT_ROOT/flatpak-calls" ]

    local keys
    keys=$(printf 's\ns\n%s\ns\n%s\ns\n%s\ns\n%s\ns\n192.0.2.10\noperador\n22\ns' \
        "$fixture" "$fixture" "$fixture" "$fixture")
    PATH="$STUB_DIR" run run_pop "$keys"$'\n' --text "${profiles[@]}"
    [ "$status" -eq 0 ]
    [[ $output == *'Plano concluído'* ]]
    ! grep -q $'\tpendente$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^plano\t4$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tdev-postgresql/pacote\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tapp-chatgpt/instalacao\tconcluida$' "$APP_STATE/checkpoint.tsv"
    grep -q $'^etapa\tcosmic-backup/configuracao\tconcluida$' "$APP_STATE/checkpoint.tsv"
    [ "$(grep -c ' install .*rclone=' "$FAKE_APT_ROOT/calls")" -eq 1 ]

    local apt_calls flatpak_calls downloads
    apt_calls=$(cat "$FAKE_APT_ROOT/calls")
    flatpak_calls=$(cat "$FAKE_APT_ROOT/flatpak-calls")
    downloads=$(cat "$FAKE_APT_ROOT/downloads")
    PATH="$STUB_DIR" run run_pop $'s\n' --text --resume
    [ "$status" -eq 0 ]
    [[ $output == *'Plano concluído'* && $output != *'Autoriza sudo'* ]]
    [ "$(cat "$FAKE_APT_ROOT/calls")" = "$apt_calls" ]
    [ "$(cat "$FAKE_APT_ROOT/flatpak-calls")" = "$flatpak_calls" ]
    [ "$(cat "$FAKE_APT_ROOT/downloads")" = "$downloads" ]
}
