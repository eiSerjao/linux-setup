# HomeLab, hardware e COSMIC

O alvo é o Lenovo IdeaPad Slim 3 15IRH10 com Pop!_OS 26.04 LTS e COSMIC nativos, Intel Core i5-13420H, Intel UHD integrada, 16 GB DDR5, SSD NVMe de 512 GB e a interface USB PreSonus AudioBox USB 96. O HomeLab é um Ubuntu Server separado. A instalação, os diagnósticos em hardware físico e os testes gráficos ainda precisam ser conferidos no Pop!_OS nativo.

## HomeLab

| ID | Recurso local |
| --- | --- |
| `hl-ssh` | OpenSSH Client, pacote `openssh-client` |
| `hl-rsync` | Cliente `rsync` |
| `hl-rclone` | Reutiliza `app-rclone`, inclusive a instalação já detectada |
| `hl-samba` | Cliente SMB `smbclient` |
| `hl-sshfs` | Cliente de montagem `sshfs` |
| `hl-remmina` | `remmina`, com reaproveitamento do Flatpak existente. Plugins recomendados de RDP e VNC ficam fora da instalação básica. |
| `hl-wol` | Cliente `wakeonlan`, sem enviar magic packets durante o setup |
| `hl-alias` | Entrada opcional `Host homelab` em `~/.ssh/config` |
| `undo-ssh` | Reverte a última alteração ao arquivo SSH criada pelo instalador |

O perfil `homelab` reúne os sete clientes dos repositórios oficiais APT de Pop!_OS/Ubuntu 26.04. O alias fica fora do perfil para que a instalação dos clientes possa ser concluída sem coletar dados do servidor. O instalador não envia pacotes Wake-on-LAN, conecta por SSH, monta compartilhamentos ou modifica serviços, permissões ou firewall no HomeLab.

```bash
bash install.sh --dry-run --module homelab --module hl-alias
bash install.sh --module hl-alias
bash install.sh --module undo-ssh
```

Ao executar `hl-alias`, informe o hostname ou endereço IP, o usuário SSH e a porta. A entrada é ocultada no terminal e gravada apenas na configuração privada do OpenSSH após sua confirmação. Entradas `Host homelab` encontradas são preservadas. Para arquivos com `Include` ou `Match`, revise as configurações incluídas e os blocos condicionais e, se necessário, acrescente manualmente uma entrada antes dos padrões genéricos. Faça uma cópia antes de editar. Mantenha as verificações de chaves do servidor ativas e confirme a impressão digital por um canal confiável antes da primeira conexão. [Manual ssh_config](https://man.openbsd.org/ssh_config)

## Hardware e áudio

`hw-sistema` lista CPU, RAM, tipo, transporte e tamanho dos discos, identificadores da GPU PCI e seu driver, além da presença de Wi-Fi e Bluetooth e seus drivers quando visíveis. `hw-audio` lista interfaces USB de áudio, o driver associado, as placas ALSA e a presença do socket padrão do PipeWire. A detecção da AudioBox usa a identificação USB `194f:0303` ou o fabricante PreSonus com o nome AudioBox 96. O driver esperado é `snd-usb-audio`, fornecido pelo kernel. [Identificação USB da AudioBox 96](https://manuals.plus/devices/usb/194f/device/0303)

`hw-firmware` mostra a versão da BIOS/UEFI e, após confirmação no ambiente nativo, consulta as versões disponíveis pelos metadados locais do fwupd, quando instalado. Para uma consulta atualizada fora do instalador, abra a interface de firmware do sistema. Um resultado vazio com metadados locais desatualizados não confirma ausência de atualizações. A consulta não instala firmware, troca o kernel, carrega módulos de terceiros ou altera parâmetros de áudio. `hw-pavucontrol` é uma opção separada para instalar o controle gráfico de áudio. [fwupdmgr em Ubuntu 26.04](https://manpages.ubuntu.com/manpages/resolute/man1/fwupdmgr.1.html)

```bash
bash install.sh --dry-run --module hardware
bash install.sh --module hardware
bash install.sh --module hw-pavucontrol
```

### PreSonus AudioBox USB 96 no REAPER

1. Conecte a interface diretamente por USB e confirme que ela aparece em `hw-audio`. No Pop!_OS nativo, use `aplay -l` para conferir saídas, `arecord -l` para entradas e `wpctl status` para os nós da sessão PipeWire. Se o perfil oferecer o modo Pro Audio, avalie-o no pavucontrol para expor os canais necessários ao fluxo.
2. Abra **Options → Preferences → Audio → Device**. Para acesso direto, selecione **ALSA**, escolha a AudioBox como dispositivo de entrada e de saída e habilite o intervalo dos canais 1 e 2. Se o dispositivo estiver ocupado, feche o outro programa de áudio ou, se o sistema oferecer a ponte JACK do PipeWire, escolha **JACK** no REAPER e conecte suas portas à AudioBox no grafo. Evite usar os dois caminhos ao mesmo tempo.
3. Comece em **48 kHz** e buffer de **256 amostras**, quando essa opção estiver disponível no modo escolhido. Confirme a mesma taxa no projeto ou no grafo de áudio ativo. A interface oferece 44,1, 48, 88,2 e 96 kHz. Escolha outra taxa somente se o projeto exigir e a configuração permanecer estável.
4. Crie duas pistas mono. Arme uma para **Input 1** e outra para **Input 2**, teste cada entrada separadamente e encaminhe a saída principal para os canais 1 e 2. Use volume de monitoração baixo no início. O controle **Mixer** da AudioBox combina entrada direta e reprodução do computador.
5. Em um projeto de teste, grave um clique reproduzido em fones e captado com um microfone. Desligue o monitoramento da pista gravada para evitar realimentação. Compare os transientes na linha do tempo e calcule `diferença em amostras × 1000 ÷ taxa em Hz`. Registre taxa, buffer, modo de áudio e compensação aplicada pelo REAPER. Esse teste acústico aproxima a latência de ida e volta e inclui o caminho acústico. Aumente o buffer se houver estalos ou falhas de áudio.

[Manual da PreSonus](https://pae-web.presonusmusic.com/downloads/products/pdf/AudioBoxUSB96_OwnersManual_EN_29122021.pdf) · [Documentação do REAPER](https://www.reaper.fm/userguide.php) · [WirePlumber e dispositivos PipeWire](https://pipewire.pages.freedesktop.org/wireplumber/man/wpctl.html)

## Migração

- **Favoritos do Brave.** Exporte primeiro os favoritos atuais. Traga você mesmo uma cópia local do HTML já guardado no HomeLab. No Brave, abra **Favoritos → Importar favoritos e configurações**, selecione **Arquivo HTML de favoritos** e escolha a cópia local. Para desfazer, remova a pasta importada identificada no gerenciador ou recupere a exportação anterior. [Brave](https://support.brave.app/hc/en-us/articles/360019782291-How-do-I-import-or-export-browsing-data)
- **Brave Sync.** Abra **Configurações → Sincronização**, escolha a opção de entrar em uma cadeia existente e selecione os tipos que deseja sincronizar, como extensões e preferências. Insira o código guardado somente no Brave. Confira o procedimento vigente do Brave para códigos de palavras e faça uma cópia prévia dos dados atuais. [Brave Sync](https://support.brave.app/hc/en-us/articles/360021218111-How-do-I-set-up-Sync)
- **Bitwarden.** Abra a extensão oficial, selecione o servidor da sua conta e autentique-se na extensão. O instalador não coleta senhas, códigos ou sessões do cofre. [Bitwarden](https://bitwarden.com/help/getting-started-browserext/)

| ID | Arquivo padrão restaurado | Reversão |
| --- | --- | --- |
| `mig-git` | `~/.gitconfig` | `undo-git` |
| `mig-vscode` | `${XDG_CONFIG_HOME:-$HOME/.config}/Code/User/settings.json` | `undo-vscode` |
| `mig-rclone` | `${XDG_CONFIG_HOME:-$HOME/.config}/rclone/rclone.conf` | `undo-rclone` |
| `mig-terminal` | `~/.bashrc` | `undo-bashrc` |

Use somente arquivos próprios e confiáveis. Escolha o caminho absoluto de um arquivo regular já disponível localmente quando a TUI pedir. A entrada é ocultada e o conteúdo não é mostrado nem executado durante o setup. Feche o aplicativo correspondente antes de substituir sua configuração. Se os arquivos já forem iguais, a etapa não regrava o destino. Se houver alteração, confirme a cópia privada do conteúdo anterior e a publicação do novo arquivo. Reabra o aplicativo ou inicie outro shell depois de aplicar.

Para Git com `GIT_CONFIG_GLOBAL` personalizado, verifique seu caminho e copie você mesmo após fazer backup. Para VS Code de outro canal, Flatpak ou perfil, localize o arquivo pelo comando **Preferences: Open User Settings (JSON)**. Para rclone com `RCLONE_CONFIG` personalizado, instalação portátil ou configuração legada, use `rclone config file` fora do instalador para localizar a configuração em uso. O arquivo do rclone pode conter credenciais. Mantenha a origem e as cópias privadas, fora do repositório. A migração não testa remotos. [VS Code](https://code.visualstudio.com/docs/configure/settings) · [rclone](https://rclone.org/commands/rclone_config/)

A reversão compara o conteúdo atual ao estado aplicado e pede confirmação. Se houver edições posteriores, recupere a cópia manualmente para preservar essas alterações. Cópias ficam sob `${XDG_STATE_HOME:-$HOME/.local/state}/linux-setup/backups/` e os arquivos substituídos são publicados com acesso restrito ao usuário.

## COSMIC

| ID | Ação |
| --- | --- |
| `cosmic-fontes` | Instala `fonts-jetbrains-mono` pelo APT oficial. Escolha a fonte nos aplicativos pela interface de preferências. |
| `cosmic-fira-code` | Instala `fonts-firacode` pelo APT oficial, como opção individual. |
| `cosmic-terminal` | Guia para abrir as configurações do COSMIC Terminal e ajustar fonte, cores e perfis. |
| `cosmic-tema` | Guia para escolher modo claro ou escuro em **Configurações COSMIC → Área de trabalho → Aparência**. |
| `cosmic-dock` | Guia de posição, visibilidade e applets em **Área de trabalho → Dock**. |
| `cosmic-workspaces` | Guia de orientação e comportamento em **Área de trabalho → Espaços de trabalho**. |
| `cosmic-atalhos` | Guia para revisar atalhos em **Dispositivos de entrada → Teclado** e organizar ícones fixados pelo dock. |
| `cosmic-backup` | Cópia privada das preferências existentes; reaproveita o snapshot se elas continuarem iguais. |
| `cosmic-reversao` | Orientação para recuperar preferências a partir do snapshot. |

Antes de editar pela interface oficial, feche o painel de configurações e rode `bash install.sh --module cosmic-backup`. O instalador copia `${XDG_CONFIG_HOME:-$HOME/.config}/cosmic`. O arquivo privado `backups/cosmic/current`, no estado do Linux Setup, identifica a pasta do snapshot mais recente. O instalador não escreve chaves internas do COSMIC.

Para reverter poucos ajustes, use as mesmas telas e recoloque os valores anteriores. Para restaurar um snapshot completo da mesma versão do COSMIC, encerre a sessão gráfica e use um TTY. Verifique a pasta `preferences` no snapshot escolhido. Renomeie o diretório `cosmic` atual para um nome de cópia livre e só então copie `preferences` para o caminho anterior, com o mesmo usuário. Não mescle a árvore antiga com a nova. Se a cópia falhar, conserve os dois conjuntos e recoloque a configuração anterior. Entre novamente no COSMIC e confira tema, dock, atalhos e terminal. [Configurações do Pop!_OS](https://www.system76.com/support/pop-basics) · [COSMIC Terminal](https://system76.com/cosmic/apps)

## Validação nativa

Em uma VM Pop!_OS com COSMIC, crie um snapshot, revise `--dry-run`, instale alguns clientes e use um arquivo de exemplo para testar restauração, recusa, retomada e reversão. Confira os caminhos dos menus do COSMIC e a reversão após sair da sessão. No Lenovo, conecte a AudioBox e valide o inventário, a captura em cada canal, a reprodução e a latência. Compare o inventário de GPU, Wi-Fi e Bluetooth com o hardware físico. A consulta de firmware no Lenovo permanece uma verificação separada de qualquer atualização.
