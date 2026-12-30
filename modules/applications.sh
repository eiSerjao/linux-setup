#!/usr/bin/env bash

# shellcheck source=lib/flatpak.sh
source "$PROJECT_DIR/lib/flatpak.sh"
# shellcheck source=lib/application-artifacts.sh
source "$PROJECT_DIR/lib/application-artifacts.sh"

application_categories=(produtividade criativos multimidia comunicacao utilitarios)
application_ids=(
    app-chatgpt app-brave app-obsidian app-libreoffice app-artcraft app-resolve
    app-vlc app-obs app-reaper app-ffmpeg app-yt-dlp app-discord app-telegram
    app-flatpak app-flathub app-rclone
)
declare -A module_label module_dependencies module_steps step_description step_check step_apply step_privileged step_information

declare -Ar application_category_label=(
    [produtividade]='Produtividade completa' [criativos]='Ferramentas criativas completas'
    [multimidia]='Multimídia completa' [comunicacao]='Comunicação completa' [utilitarios]='Utilitários completos'
)
declare -Ar application_category_members=(
    [produtividade]='app-chatgpt app-brave app-obsidian app-libreoffice'
    [criativos]='app-artcraft app-resolve'
    [multimidia]='app-vlc app-obs app-reaper app-ffmpeg app-yt-dlp'
    [comunicacao]='app-discord app-telegram'
    [utilitarios]='app-flatpak app-flathub app-rclone'
)
declare -Ar application_label=(
    [app-chatgpt]='ChatGPT Desktop oficial' [app-brave]='Brave' [app-obsidian]='Obsidian'
    [app-libreoffice]='LibreOffice' [app-artcraft]='ArtCraft Launcher' [app-resolve]='DaVinci Resolve gratuito'
    [app-vlc]='VLC' [app-obs]='OBS Studio' [app-reaper]='REAPER' [app-ffmpeg]='FFmpeg' [app-yt-dlp]='yt-dlp'
    [app-discord]='Discord' [app-telegram]='Telegram Desktop'
    [app-flatpak]='Flatpak' [app-flathub]='Flathub' [app-rclone]='rclone'
)
declare -Ar application_package=(
    [app-chatgpt]=chatgpt [app-brave]=brave-browser [app-obsidian]=obsidian
    [app-libreoffice]=libreoffice [app-artcraft]=artcraft-launcher
    [app-vlc]=vlc [app-obs]=obs-studio [app-ffmpeg]=ffmpeg [app-yt-dlp]=yt-dlp [app-discord]=discord
    [app-telegram]=telegram-desktop [app-flatpak]=flatpak [app-rclone]=rclone
)
declare -Ar application_vendor=([app-brave]=brave)
declare -Ar application_flatpak=(
    [app-brave]=com.brave.Browser [app-obsidian]=md.obsidian.Obsidian
    [app-libreoffice]=org.libreoffice.LibreOffice [app-artcraft]=ai.storyteller.artcraft-launcher
    [app-vlc]=org.videolan.VLC [app-obs]=com.obsproject.Studio [app-discord]=com.discordapp.Discord
    [app-telegram]=org.telegram.desktop [app-reaper]=fm.reaper.Reaper
)
declare -Ar application_command=(
    [app-chatgpt]=chatgpt [app-brave]=brave-browser [app-obsidian]=obsidian [app-libreoffice]=libreoffice
    [app-artcraft]=artcraft-launcher [app-vlc]=vlc [app-obs]=obs [app-reaper]=reaper
    [app-ffmpeg]=ffmpeg [app-yt-dlp]=yt-dlp [app-discord]=discord [app-telegram]=telegram-desktop
    [app-flatpak]=flatpak [app-rclone]=rclone
)
declare -Ar application_snap=(
    [app-brave]=brave [app-obsidian]=obsidian [app-libreoffice]=libreoffice [app-vlc]=vlc
    [app-obs]=obs-studio [app-discord]=discord [app-telegram]=telegram-desktop
)
declare -Ar application_method=(
    [app-chatgpt]=deb [app-brave]=apt [app-obsidian]=deb [app-libreoffice]=apt
    [app-artcraft]=deb [app-resolve]=notes [app-vlc]=apt [app-obs]=flatpak [app-reaper]=archive
    [app-ffmpeg]=apt [app-yt-dlp]=apt [app-discord]=flatpak [app-telegram]=flatpak
    [app-flatpak]=apt [app-flathub]=remote [app-rclone]=apt
)
readonly CHATGPT_LINUX_GUIDE=https://learn.chatgpt.com/docs/linux/linux-app
declare -Ar application_notes=(
    [app-resolve]='Edição gratuita via cadastro no suporte Blackmagic. Os requisitos Linux de 21.2.2 incluem Rocky Linux 8.6, 32 GB RAM e GPU discreta com 4 GB VRAM. O Lenovo com Pop!_OS, 16 GB e Intel UHD integrada não atende a esses requisitos. https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion'
)

module_ids+=("${application_categories[@]}" "${application_ids[@]}")
for app_category in "${application_categories[@]}"; do
    module_label[$app_category]=${application_category_label[$app_category]}
    module_dependencies[$app_category]=${application_category_members[$app_category]}
    module_steps[$app_category]=''
done
for app_id in "${application_ids[@]}"; do
    app_step=$app_id/instalacao
    module_label[$app_id]=${application_label[$app_id]}
    module_steps[$app_id]=$app_step
    module_dependencies[$app_id]=''
    step_description[$app_step]=${application_label[$app_id]}
    step_check[$app_step]=application_check
    step_apply[$app_step]=application_apply
    case "${application_method[$app_id]}" in
        notes) step_information[$app_step]='orientação oficial' ;;
        apt|deb) step_privileged[$app_step]=1 ;;
        flatpak) module_dependencies[$app_id]='app-flathub' ;;
        remote) module_dependencies[$app_id]='app-flatpak' ;;
        archive)
            module_steps[$app_id]+=' app-reaper/atalho'
            step_description[app-reaper/atalho]='Atalho de terminal do REAPER'
            step_check[app-reaper/atalho]=application_check
            step_apply[app-reaper/atalho]=application_apply
            ;;
    esac
done
unset app_category app_id app_step

application_installed() {
    local app=$1 package=${application_package[$1]:-} ref=${application_flatpak[$1]:-}
    local command=${application_command[$1]:-} snap=${application_snap[$1]:-} version metadata
    metadata=/snap/$snap/current/meta/snap.yaml
    if [[ -n $package ]] && version=$(apt_installed_version "$package"); then
        printf '%s %s (dpkg)\n' "$package" "$version"
    elif [[ -n $ref ]] && version=$(flatpak_installed "$ref"); then
        printf '%s\n' "$version"
    elif [[ -n $snap && -r $metadata ]]; then
        version=$(awk '/^version:/ { print $2; exit }' "$metadata")
        version=${version//\'/}
        version=${version//\"/}
        if [[ $version =~ ^[0-9][A-Za-z0-9.+:~_-]*$ ]]; then
            printf 'Snap %s\n' "$version"
        else
            printf 'Snap existente, versão indisponível\n'
        fi
    elif [[ $app == app-reaper && -x $(reaper_directory)/reaper ]]; then
        printf 'REAPER %s (portátil gerenciado)\n' "${app_release[$app]}"
    elif [[ -n $command ]] && environment_command_path "$command" >/dev/null; then
        printf 'instalação externa detectada pelo comando %s, versão indisponível\n' "$command"
    elif [[ $app == app-reaper && ( -x /opt/REAPER/reaper || -x $HOME/opt/REAPER/reaper || -x $HOME/.local/bin/reaper ) ]]; then
        printf 'REAPER portátil externo, versão indisponível\n'
    else
        return 1
    fi
}

application_has_pending_flatpak() {
    local step app
    for step in "${plan_steps[@]}"; do
        app=${step%/*}
        if [[ ${application_method[$app]:-} == flatpak ]] && ! application_installed "$app" >/dev/null; then
            return 0
        fi
    done
    return 1
}

application_needs_flatpak() {
    local requested
    for requested in "${plan_modules[@]}"; do
        case "$requested" in
            utilitarios|app-flatpak|app-flathub) return 0 ;;
        esac
    done
    application_has_pending_flatpak
}

application_remote_check() {
    local rc=0 requested explicitly_selected=0 pending=0
    for requested in "${plan_modules[@]}"; do
        if [[ $requested == app-flathub || $requested == utilitarios ]]; then
            explicitly_selected=1
            break
        fi
    done
    if application_has_pending_flatpak; then
        pending=1
    elif (( ! explicitly_selected )); then
        step_detail='dispensado: os aplicativos selecionados já estão instalados'
        return 0
    fi

    flatpak_remote_state user || rc=$?
    if (( rc == 0 )); then
        step_detail='Flathub do usuário com origem oficial e GPG habilitado'
        return 0
    elif (( rc != 1 )); then
        step_detail='Flathub do usuário tem configuração conflitante; revise URL e verificação GPG.'
        return 2
    fi
    if (( ! pending )) && flatpak_remote_state system; then
        step_detail='Flathub oficial já habilitado no sistema'
        return 0
    fi
    step_detail='adicionar Flathub no escopo do usuário pelo descritor oficial'
    return 1
}

application_reaper_link_check() {
    local target link=$HOME/.local/bin/reaper
    target=$(reaper_directory)
    if [[ -L $link && $(readlink -- "$link") == "$target/reaper" ]]; then
        if [[ -x $target/reaper ]]; then
            step_detail='atalho gerenciado já disponível'
            return 0
        fi
        step_detail='atalho existente será reativado pela instalação do arquivo oficial'
        return 1
    fi
    if application_installed app-reaper >/dev/null && [[ ! -x $target/reaper ]]; then
        step_detail='instalação externa preservada'
        return 0
    fi
    if [[ -e $link || -L $link ]]; then
        step_detail='caminho ~/.local/bin/reaper já ocupado; revise o atalho existente'
        return 2
    fi
    step_detail='criar ~/.local/bin/reaper apontando para a distribuição portátil'
    return 1
}

application_check() {
    local step=$1 app=${1%/*} method package vendor source candidate kib
    method=${application_method[$app]}
    package=${application_package[$app]:-}
    if [[ $method == notes ]]; then
        step_detail=${application_notes[$app]}
        return 0
    fi
    if [[ $method == remote ]]; then
        application_remote_check
        return
    fi
    if [[ $step == app-reaper/atalho ]]; then
        application_reaper_link_check
        return
    fi
    if step_detail=$(application_installed "$app"); then
        if [[ $app == app-chatgpt ]]; then
            step_detail+='; Linux Preview, sem suporte formal ao Pop!_OS; Computer Use indisponível e Wayland nativo experimental'
        fi
        return 0
    fi
    if [[ $app == app-flatpak ]] && ! application_needs_flatpak; then
        step_detail='dispensado: os aplicativos selecionados já estão instalados'
        return 0
    fi

    case "$method" in
        flatpak)
            step_detail='Flathub estável, por usuário; tamanho depende dos runtimes já presentes'
            ;;
        deb|archive)
            step_detail="versão oficial ${app_release[$app]}, download de aproximadamente ${app_artifact_download[$app]}, SHA-256 fixado"
            if [[ $method == deb ]]; then
                step_detail+="; pacote ≈ ${app_deb_size[$app]} instalado, sem dependências"
                if [[ $app == app-chatgpt ]]; then
                    step_detail+="; Linux Preview, DEB x64 da OpenAI. Pop!_OS fora do suporte formal; Computer Use indisponível e Wayland nativo experimental. Guia: $CHATGPT_LINUX_GUIDE"
                fi
            else
                step_detail+='; arquivo descompactado ≈ 130 MiB; avaliação de 60 dias, licença para uso contínuo em https://www.reaper.fm/purchase.php'
            fi
            ;;
        apt)
            vendor=${application_vendor[$app]:-}
            source=${apt_vendor_uri[${vendor:-distribution}]:-APT oficial Pop!_OS/Ubuntu 26.04}
            step_detail="$source; versão a confirmar após atualizar os índices"
            if candidate=$(apt_official_candidate "$package" "$vendor"); then
                step_detail="$source, candidato local $candidate"
                kib=$(apt_cache_local show "$package=$candidate" | awk '/^Installed-Size: / && !seen { print $2; seen=1 }')
                if [[ $kib =~ ^[0-9]{1,9}$ ]]; then
                    step_detail+="; pacote ≈ $(( (10#$kib + 1023) / 1024 )) MiB instalado, sem dependências"
                fi
            fi
            ;;
    esac
    return 1
}

application_apply() {
    local step=$1 app=${1%/*} method package vendor candidate rc
    method=${application_method[$app]}
    package=${application_package[$app]:-}
    if [[ $method == apt || $method == deb ]] && [[ ${packages_authorized:-0} != 1 ]]; then
        error 'O estado mudou após a revisão. Confirme novamente antes de alterar pacotes.'
        return 1
    fi
    case "$method" in
        apt)
            vendor=${application_vendor[$app]:-}
            if [[ -n $vendor ]]; then
                apt_prepare_vendor "$vendor" || return
            fi
            apt_refresh || return
            candidate=$(apt_official_candidate "$package" "$vendor") || {
                error "Sem candidato de fonte oficial compatível para $package."
                return 1
            }
            apt_install_package "$package=$candidate"
            ;;
        deb)
            applications_install_deb "$app" "$package" || {
                rc=$?
                if [[ $app == app-chatgpt ]]; then
                    printf 'Para instalação manual do ChatGPT Desktop, consulte o DEB x64 e as instruções da OpenAI em %s\n' "$CHATGPT_LINUX_GUIDE" >&2
                fi
                return "$rc"
            }
            ;;
        archive)
            if [[ $step == app-reaper/atalho ]]; then
                reaper_link
            else
                reaper_install
            fi
            ;;
        flatpak)
            flatpak_remote_state user || { error 'Flathub oficial do usuário não está disponível.'; return 1; }
            flatpak install --user --noninteractive --assumeyes --no-related \
                flathub "app/${application_flatpak[$app]}/x86_64/stable"
            ;;
        remote) flatpak_add_flathub ;;
    esac
}
