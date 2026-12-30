#!/usr/bin/env bash

declare -Ar app_release=([app-chatgpt]=26.1218.102019 [app-obsidian]=1.16.2 [app-artcraft]=0.21.3 [app-reaper]=7.86)
declare -Ar app_deb_version=([app-chatgpt]=26.1218.102019 [app-obsidian]=1.16.2 [app-artcraft]=0.21.3-1)
declare -Ar app_artifact_url=(
    [app-chatgpt]='https://persistent.oaistatic.com/codex-app-prod/linux/deb/pool/main/c/chatgpt/chatgpt_26.1218.102019_amd64.deb'
    [app-obsidian]='https://github.com/obsidianmd/obsidian-releases/releases/download/v1.16.2/obsidian_1.16.2_amd64.deb'
    [app-artcraft]='https://github.com/storytold/craft-launcher/releases/download/v0.21.3/artcraft-launcher-0.21.3-linux-x86_64.deb'
    [app-reaper]='https://www.reaper.fm/files/7.x/reaper786_linux_x86_64.tar.xz'
)
declare -Ar app_artifact_hash=(
    [app-chatgpt]=1b51bd484ca2c148fd7bee1f10254dce95750dc8c8853d6e8aa9c10072b6e90b
    [app-obsidian]=e9423adc37eda5fd60abb335a4c3b5e008c204ec90dfb59b7ab68dc557bcaeaf
    [app-artcraft]=0e8d4488a9df8242c9528103a9496c18aadc9665c26b86cf7d66a4edc66694a5
    [app-reaper]=c2f9d8616bd1dc6175993b82451e1c6e352c6761e7ae6d72400a3f3dfb03bedb
)
declare -Ar app_artifact_download=([app-chatgpt]='541 MB' [app-obsidian]='108 MB' [app-artcraft]='27 MB' [app-reaper]='14 MB')
declare -Ar app_deb_size=([app-chatgpt]='1,54 GiB' [app-obsidian]='299 MiB' [app-artcraft]='53 MiB')

applications_install_deb() (
    local app_id=$1 package=$2 work deb name arch version
    work=$(mktemp -d) || exit
    trap 'rm -rf -- "$work"' EXIT
    deb=$work/$package.deb
    download_verified "${app_artifact_url[$app_id]}" "$deb" "SHA256:${app_artifact_hash[$app_id]}" || exit
    name=$(dpkg-deb -f "$deb" Package) || exit
    arch=$(dpkg-deb -f "$deb" Architecture) || exit
    version=$(dpkg-deb -f "$deb" Version) || exit
    if [[ $name != "$package" || $arch != amd64 || $version != "${app_deb_version[$app_id]}" ]]; then
        error "O artefato de $package não corresponde ao pacote, à versão ou à arquitetura esperada."
        exit 1
    fi
    apt_refresh || exit
    apt_install_local_deb "$deb" "${app_artifact_hash[$app_id]}"
)

reaper_directory() {
    printf '%s/apps/reaper-%s\n' "$state_dir" "${app_release[app-reaper]}"
}

reaper_install() (
    local target parent work
    target=$(reaper_directory)
    parent=${target%/*}
    state_prepare_directory "$parent" || exit
    work=$(mktemp -d "$parent/.reaper.XXXXXXXX") || exit
    trap 'rm -rf -- "$work"' EXIT
    download_verified "${app_artifact_url[app-reaper]}" "$work/reaper.tar.xz" "SHA256:${app_artifact_hash[app-reaper]}" || exit
    tar -xJf "$work/reaper.tar.xz" -C "$work" --no-same-owner --no-same-permissions \
        reaper_linux_x86_64/REAPER || exit
    [[ -x $work/reaper_linux_x86_64/REAPER/reaper ]] || exit 1
    mv -nT -- "$work/reaper_linux_x86_64/REAPER" "$target" || exit
    if [[ -e $work/reaper_linux_x86_64/REAPER ]]; then
        error 'O destino do REAPER já está ocupado. A instalação existente foi preservada.'
        exit 1
    fi
)

reaper_link() {
    local target
    target=$(reaper_directory)
    mkdir -p -- "$HOME/.local/bin" || return
    ln -sT -- "$target/reaper" "$HOME/.local/bin/reaper"
}
