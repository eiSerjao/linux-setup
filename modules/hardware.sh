#!/usr/bin/env bash

hardware_sys_root=/sys
hardware_proc_root=/proc

hardware_value() {
    local value
    if [[ -r $1 ]] && IFS= read -r value < "$1"; then
        printf '%s' "$value"
    else
        printf '%s' 'indisponível'
    fi
}

hardware_core_report() {
    local bus=$hardware_sys_root/bus/pci/devices dev class driver cpu ram
    local gpu_found=0 wifi=0 bluetooth=0
    if (( wsl )); then
        printf '  Inventário do convidado WSL. Confira os dispositivos físicos no Pop!_OS nativo.\n'
    fi
    cpu=$(awk -F '[[:space:]]*:[[:space:]]*' '/^model name/{print $2; exit}' "$hardware_proc_root/cpuinfo" 2>/dev/null) || cpu=
    ram=$(awk '/^MemTotal:/{printf "%.1f GiB", $2/1048576}' "$hardware_proc_root/meminfo" 2>/dev/null) || ram=
    printf '  CPU: %s\n  Memória total: %s\n' "${cpu:-indisponível}" "${ram:-indisponível}"
    if command -v lsblk >/dev/null; then
        printf '  Discos (tipo, transporte, tamanho):\n'
        lsblk --nodeps --noheadings --output TYPE,TRAN,SIZE | awk '$1=="disk"{print "    " $0}'
    fi
    for dev in "$bus"/*; do
        class=$(hardware_value "$dev/class")
        [[ $class == 0x03* ]] || continue
        gpu_found=1
        driver=$(readlink -- "$dev/driver" 2>/dev/null) || driver=indisponível
        printf '  GPU PCI %s:%s, driver %s\n' \
            "$(hardware_value "$dev/vendor")" "$(hardware_value "$dev/device")" "${driver##*/}"
    done
    if (( ! gpu_found )); then
        printf '  GPU PCI não identificada neste ambiente.\n'
    fi
    for dev in "$hardware_sys_root"/class/net/*; do
        if [[ -d $dev/wireless || -e $dev/phy80211 ]]; then
            wifi=1
            driver=$(readlink -- "$dev/device/driver" 2>/dev/null) || driver=indisponível
            printf '  Driver Wi-Fi: %s\n' "${driver##*/}"
        fi
    done
    for dev in "$hardware_sys_root"/class/bluetooth/hci*; do
        if [[ -e $dev ]]; then
            bluetooth=1
            driver=$(readlink -- "$dev/device/driver" 2>/dev/null) || driver=indisponível
            printf '  Driver Bluetooth: %s\n' "${driver##*/}"
        fi
    done
    printf '  Wi-Fi: %s; Bluetooth: %s\n' \
        "$([[ $wifi == 1 ]] && printf detectado || printf 'não detectado')" \
        "$([[ $bluetooth == 1 ]] && printf detectado || printf 'não detectado')"
}

hardware_audio_report() {
    local device product interface driver vendor model class usb_audio audiobox=0
    for device in "$hardware_sys_root"/bus/usb/devices/*; do
        [[ -r $device/idVendor ]] || continue
        vendor=$(hardware_value "$device/idVendor")
        model=$(hardware_value "$device/idProduct")
        product=$(hardware_value "$device/product")
        usb_audio=0
        for interface in "$device":*; do
            class=$(hardware_value "$interface/bInterfaceClass")
            [[ $class == 01 ]] || continue
            usb_audio=1
            driver=$(readlink -- "$interface/driver" 2>/dev/null) || driver=indisponível
            printf '  USB áudio: %s (%s:%s), driver %s\n' \
                "$product" "$vendor" "$model" "${driver##*/}"
        done
        if [[ $vendor == 194f && ( $model == 0303 || ${product,,} == *audiobox*96* ) ]]; then
            audiobox=1
            if (( ! usb_audio )); then
                printf '  PreSonus AudioBox USB 96 enumerada sem interface de áudio visível.\n'
            fi
        fi
    done
    if (( ! audiobox )); then
        printf '  PreSonus AudioBox USB 96 não identificada pelo nome e fabricante USB.\n'
    fi
    if [[ -r $hardware_proc_root/asound/cards ]]; then
        printf '  Placas ALSA:\n'
        sed 's/^/    /' "$hardware_proc_root/asound/cards"
    else
        printf '  Lista local de placas ALSA indisponível.\n'
    fi
    if [[ -d $hardware_sys_root/module/snd_usb_audio ]]; then
        printf '  Driver nativo snd-usb-audio carregado.\n'
    else
        printf '  Módulo snd-usb-audio não identificado no sysfs.\n'
    fi
    if [[ -n ${XDG_RUNTIME_DIR:-} && -S $XDG_RUNTIME_DIR/pipewire-0 ]]; then
        printf '  Socket PipeWire detectado na sessão. Confira os nós com wpctl status.\n'
    else
        printf '  Socket padrão do PipeWire não identificado nesta sessão.\n'
    fi
}

hardware_check() {
    case "$1" in
        hw-sistema/*) hardware_core_report ;;
        hw-audio/*) hardware_audio_report ;;
        hw-firmware/*)
            printf '  Versão do firmware BIOS/UEFI: %s\n' "$(hardware_value "$hardware_sys_root/class/dmi/id/bios_version")"
            if (( ${hardware_firmware_reviewed:-0} )); then
                step_detail='consulta de versões disponíveis concluída'
                return 0
            fi
            if (( wsl )) || ! command -v fwupdmgr >/dev/null; then
                step_detail='consulta pendente; depende do fwupd no Pop!_OS nativo'
                return 1
            fi
            step_detail='consultar atualizações disponíveis nos metadados locais do fwupd após confirmação'
            return 1
            ;;
    esac
    step_detail='inventário local exibido no terminal'
}

hardware_apply() {
    local rc=0
    if ! command -v fwupdmgr >/dev/null; then
        error 'fwupd indisponível. Confira a disponibilidade pelo Gerenciador de Firmware.'
        return 1
    fi
    timeout 25s fwupdmgr --no-metadata-check --no-unreported-check get-updates < /dev/null || rc=$?
    case "$rc" in
        0|2)
            hardware_firmware_reviewed=1
            return 0
            ;;
        *) error 'A consulta do fwupd não foi concluída. Confira a disponibilidade pelo Gerenciador de Firmware.'; return "$rc" ;;
    esac
}
