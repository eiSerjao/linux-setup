#!/usr/bin/env bash

# shellcheck source=lib/local-settings.sh
source "$PROJECT_DIR/lib/local-settings.sh"
# shellcheck source=modules/homelab.sh
source "$PROJECT_DIR/modules/homelab.sh"
# shellcheck source=modules/hardware.sh
source "$PROJECT_DIR/modules/hardware.sh"
# shellcheck source=modules/migration.sh
source "$PROJECT_DIR/modules/migration.sh"
# shellcheck source=modules/cosmic.sh
source "$PROJECT_DIR/modules/cosmic.sh"

workstation_categories=(homelab hardware migracao cosmic)
workstation_ids=(
    hl-ssh hl-rsync hl-rclone hl-samba hl-sshfs hl-remmina hl-wol hl-alias
    hw-sistema hw-audio hw-firmware hw-pavucontrol
    mig-brave-html mig-brave-sync mig-bitwarden mig-git mig-vscode mig-rclone mig-terminal
    cosmic-fontes cosmic-fira-code cosmic-terminal cosmic-tema cosmic-dock cosmic-workspaces cosmic-atalhos cosmic-backup cosmic-reversao
    undo-ssh undo-git undo-vscode undo-rclone undo-bashrc
)
declare -A module_label module_dependencies module_steps step_description step_check step_apply step_privileged step_information
declare -Ar workstation_groups=(
    [homelab]='hl-ssh hl-rsync hl-rclone hl-samba hl-sshfs hl-remmina hl-wol'
    [hardware]='hw-sistema hw-audio hw-firmware'
    [migracao]='mig-brave-html mig-brave-sync mig-bitwarden mig-git mig-vscode mig-rclone mig-terminal'
    [cosmic]='cosmic-fontes cosmic-backup cosmic-terminal cosmic-tema cosmic-dock cosmic-workspaces cosmic-atalhos'
)
declare -Ar workstation_labels=(
    [homelab]='HomeLab — clientes locais' [hardware]='Diagnóstico de hardware e áudio'
    [migracao]='Migração de configurações e guias' [cosmic]='COSMIC — fontes, cópia e guias'
    [hl-ssh]='OpenSSH Client' [hl-rsync]='rsync' [hl-rclone]='rclone (opção compartilhada)'
    [hl-samba]='Cliente Samba' [hl-sshfs]='SSHFS' [hl-remmina]='Remmina' [hl-wol]='Cliente Wake-on-LAN'
    [hl-alias]='Criar alias SSH local homelab'
    [hw-sistema]='Diagnóstico de CPU, memória, armazenamento e conectividade'
    [hw-audio]='Diagnóstico de áudio e PreSonus AudioBox USB 96'
    [hw-firmware]='Consulta de firmware disponível' [hw-pavucontrol]='pavucontrol'
    [mig-brave-html]='Importação de favoritos HTML no Brave' [mig-brave-sync]='Extensões e preferências via Brave Sync'
    [mig-bitwarden]='Acesso manual ao Bitwarden' [mig-git]='Restaurar arquivo ~/.gitconfig'
    [mig-vscode]='Restaurar configurações de usuário do VS Code' [mig-rclone]='Restaurar configuração do rclone'
    [mig-terminal]='Restaurar preferências Bash do terminal'
    [cosmic-fontes]='Fonte JetBrains Mono' [cosmic-fira-code]='Fonte Fira Code'
    [cosmic-terminal]='Ajustes no COSMIC Terminal'
    [cosmic-tema]='Tema claro ou escuro' [cosmic-dock]='Preferências do dock'
    [cosmic-workspaces]='Preferências de espaços de trabalho' [cosmic-atalhos]='Organização de atalhos'
    [cosmic-backup]='Cópia de segurança das preferências COSMIC'
    [cosmic-reversao]='Reversão guiada das preferências COSMIC'
    [undo-ssh]='Reverter configuração SSH local' [undo-git]='Reverter configuração do Git'
    [undo-vscode]='Reverter configuração do VS Code' [undo-rclone]='Reverter configuração do rclone'
    [undo-bashrc]='Reverter configuração do Bash'
)
declare -Ar workstation_package=(
    [hl-ssh]=openssh-client [hl-rsync]=rsync [hl-samba]=smbclient
    [hl-sshfs]=sshfs [hl-remmina]=remmina [hl-wol]=wakeonlan
    [hw-pavucontrol]=pavucontrol [cosmic-fontes]=fonts-jetbrains-mono [cosmic-fira-code]=fonts-firacode
)
declare -Ar workstation_command=(
    [hl-ssh]=ssh [hl-rsync]=rsync [hl-samba]=smbclient [hl-sshfs]=sshfs
    [hl-remmina]=remmina [hl-wol]=wakeonlan [hw-pavucontrol]=pavucontrol
)
declare -Ar workstation_config=(
    [mig-git]=git [mig-vscode]=vscode [mig-rclone]=rclone [mig-terminal]=bashrc
    [undo-ssh]=ssh [undo-git]=git [undo-vscode]=vscode [undo-rclone]=rclone [undo-bashrc]=bashrc
)
declare -Ar workstation_guide=(
    [mig-brave-html]='Faça uma cópia dos favoritos atuais pelo gerenciador do Brave. Traga manualmente a cópia HTML já guardada no HomeLab e importe como Arquivo HTML de favoritos. Veja docs/workstation.md.'
    [mig-brave-sync]='Em Brave > Sincronização, entre na cadeia existente para extensões e preferências. Insira o código guardado somente no Brave. Veja docs/workstation.md.'
    [mig-bitwarden]='Abra a extensão oficial do Bitwarden e autentique-se diretamente nela. Veja docs/workstation.md.'
    [cosmic-terminal]='No COSMIC Terminal, abra as configurações para escolher fonte, esquema de cores e perfis. Faça antes a cópia COSMIC.'
    [cosmic-tema]='Em Configurações COSMIC > Área de trabalho > Aparência, escolha claro ou escuro. Faça antes a cópia COSMIC.'
    [cosmic-dock]='Em Configurações COSMIC > Área de trabalho > Dock, ajuste posição, visibilidade e applets. Faça antes a cópia COSMIC.'
    [cosmic-workspaces]='Em Configurações COSMIC > Área de trabalho > Espaços de trabalho, ajuste orientação e comportamento. Faça antes a cópia COSMIC.'
    [cosmic-atalhos]='Em Configurações COSMIC > Dispositivos de entrada > Teclado, revise os atalhos. Fixe os aplicativos desejados pelo menu do dock. Faça antes a cópia COSMIC.'
    [cosmic-reversao]='Restaure as preferências com a sessão COSMIC encerrada, mantendo a configuração atual como outra cópia. Veja docs/workstation.md.'
)

module_ids+=("${workstation_categories[@]}" "${workstation_ids[@]}")
for workstation_id in "${workstation_categories[@]}" "${workstation_ids[@]}"; do
    module_label[$workstation_id]=${workstation_labels[$workstation_id]}
    module_dependencies[$workstation_id]=${workstation_groups[$workstation_id]:-}
    module_steps[$workstation_id]=''
done
module_dependencies[hl-rclone]='app-rclone'
module_dependencies[hl-alias]='hl-ssh'
for workstation_id in "${workstation_ids[@]}"; do
    [[ $workstation_id != hl-rclone ]] || continue
    workstation_step=$workstation_id/configuracao
    if [[ ${workstation_package[$workstation_id]+existe} ]]; then
        workstation_step=$workstation_id/pacote
        step_privileged[$workstation_step]=1
    fi
    if [[ ${workstation_guide[$workstation_id]+existe} ]]; then
        step_information[$workstation_step]='orientação'
    elif [[ $workstation_id == hw-sistema || $workstation_id == hw-audio ]]; then
        step_information[$workstation_step]='diagnóstico'
    fi
    module_steps[$workstation_id]=$workstation_step
    step_description[$workstation_step]=${workstation_labels[$workstation_id]}
    step_check[$workstation_step]=workstation_check
    step_apply[$workstation_step]=workstation_apply
done
unset workstation_id workstation_step

workstation_package_check() {
    local id=$1 package command version
    package=${workstation_package[$id]}
    command=${workstation_command[$id]:-}
    if version=$(apt_installed_version "$package"); then
        step_detail="$package $version (dpkg)"
    elif [[ $id == hl-remmina ]] && version=$(flatpak_installed org.remmina.Remmina); then
        step_detail=$version
    elif [[ -n $command ]] && environment_command_path "$command" >/dev/null; then
        step_detail='executável existente preservado'
    else
        step_detail="$package pelo APT oficial de Pop!_OS/Ubuntu 26.04"
        if version=$(apt_official_candidate "$package" ''); then
            step_detail+="; candidato local $version"
        fi
        return 1
    fi
}

workstation_check() {
    local id=${1%/*} key target
    key=${workstation_config[$id]:-}
    if [[ ${workstation_package[$id]+existe} ]]; then
        workstation_package_check "$id"
    elif [[ ${workstation_guide[$id]+existe} ]]; then
        step_detail=${workstation_guide[$id]}
    else
        case "$id" in
            hl-alias) homelab_alias_check ;;
            hw-*) hardware_check "$1" ;;
            mig-*) migration_file_check "$key" ;;
            cosmic-backup) cosmic_snapshot_check ;;
            undo-*)
                target=$(migration_target "$key") || { step_detail='caminho personalizado ativo; revise a cópia manualmente'; return 2; }
                settings_revert_check "$key" "$target"
                ;;
        esac
    fi
}

workstation_apply() {
    local id=${1%/*} package candidate key target
    key=${workstation_config[$id]:-}
    if [[ ${workstation_package[$id]+existe} ]]; then
        if [[ ${packages_authorized:-0} != 1 ]]; then
            error 'A instalação de pacotes precisa de autorização administrativa.'
            return 1
        fi
        package=${workstation_package[$id]}
        apt_refresh || return
        candidate=$(apt_official_candidate "$package" '') || {
            error "Sem candidato de fonte oficial para $package."
            return 1
        }
        apt_install_package "$package=$candidate"
    else
        case "$id" in
            hl-alias) homelab_alias_apply ;;
            hw-firmware) hardware_apply ;;
            mig-*) migration_file_apply "$key" ;;
            cosmic-backup) cosmic_snapshot_apply ;;
            undo-*)
                target=$(migration_target "$key") || return
                settings_revert "$key" "$target"
                ;;
        esac
    fi
}
