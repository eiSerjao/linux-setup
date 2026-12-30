# Aplicativos da v0.4.1

Use um ID de categoria para selecionar o conjunto ou repita `--module` para montar uma seleção. O conjunto de desenvolvimento da v0.3 continua independente.

| Categoria | Aplicativo e ID | Método e fonte |
| --- | --- | --- |
| `produtividade` | ChatGPT Desktop oficial — `app-chatgpt` | Linux Preview, DEB x64 oficial `chatgpt` 26.1218.102019 com SHA-256 fixado a partir do índice APT assinado. Cerca de 541 MB de download e 1,54 GiB instalados, sem dependências. [OpenAI](https://learn.chatgpt.com/docs/linux/linux-app) |
| `produtividade` | Brave — `app-brave` | Pacote `brave-browser` pelo repositório APT estável do Brave, com chave oficial restrita à fonte. [Brave](https://brave.com/linux/) |
| `produtividade` | Obsidian — `app-obsidian` | DEB oficial amd64 1.16.2 com SHA-256 do artefato do release. Cerca de 299 MiB instalados, sem dependências. [Release oficial](https://github.com/obsidianmd/obsidian-releases/releases/tag/v1.16.2) |
| `produtividade` | LibreOffice — `app-libreoffice` | Pacote APT `libreoffice` da distribuição. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/libreoffice) |
| `criativos` | ArtCraft Launcher — `app-artcraft` | DEB oficial amd64 0.21.3-1 com SHA-256 publicado. Cerca de 53 MiB instalados, sem dependências. O instalador aplica somente o pacote do launcher. [ArtCraft](https://getartcraft.com/apps) · [Release oficial](https://github.com/storytold/craft-launcher/releases/tag/v0.21.3) |
| `criativos` | DaVinci Resolve grátis — `app-resolve` | Orientação sobre a edição gratuita Linux e seus requisitos. [Blackmagic Design](https://www.blackmagicdesign.com/support/family/davinci-resolve-and-fusion) |
| `multimidia` | VLC — `app-vlc` | Pacote APT `vlc` da distribuição. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/vlc) |
| `multimidia` | OBS Studio — `app-obs` | Flatpak oficial `com.obsproject.Studio`, estável no Flathub, instalado por usuário. [OBS Project](https://obsproject.com/download//) |
| `multimidia` | REAPER — `app-reaper` | Arquivo Linux x86_64 oficial 7.86, cerca de 130 MiB descompactado, com SHA-256 publicado. Instalação portátil por usuário e atalho `~/.local/bin/reaper`. [Download e checksums](https://www.reaper.fm/download.php?hashes=1) |
| `multimidia` | FFmpeg — `app-ffmpeg` | Pacote APT `ffmpeg` da distribuição. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/ffmpeg) |
| `multimidia` | yt-dlp — `app-yt-dlp` | Pacote APT `yt-dlp` da distribuição. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/yt-dlp) |
| `comunicacao` | Discord — `app-discord` | Empacotamento comunitário estável `com.discordapp.Discord` no Flathub assinado, que distribui o aplicativo do fornecedor. [Discord](https://discord.com/download) · [Flathub](https://flathub.org/en/apps/com.discordapp.Discord) |
| `comunicacao` | Telegram Desktop — `app-telegram` | Empacotamento comunitário estável `org.telegram.desktop` no Flathub assinado. [Telegram Desktop](https://desktop.telegram.org/) · [Flathub](https://flathub.org/en/apps/org.telegram.desktop) |
| `utilitarios` | Flatpak — `app-flatpak` | Pacote APT `flatpak` da distribuição. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/flatpak) |
| `utilitarios` | Flathub — `app-flathub` | Remoto oficial com verificação GPG. O instalador valida o SHA-256 do descritor antes de adicionar uma nova configuração de usuário. [Flathub no Pop!_OS](https://flathub.org/en/setup/Pop!_OS) |
| `utilitarios` | rclone — `app-rclone` | Pacote APT `rclone` da distribuição. Configuração de remotos fica a cargo do usuário. [Arquivo Ubuntu Resolute](https://packages.ubuntu.com/resolute/rclone) |

Os pacotes da distribuição vêm dos índices assinados de Pop!_OS/Ubuntu 26.04. A revisão interativa pode exibir o tamanho informado por `Installed-Size` do pacote APT. Em metapacotes como LibreOffice, esse valor representa o metapacote. O espaço das dependências e dos runtimes Flatpak varia com o que já está instalado. Em `--dry-run`, o APT só fornece o candidato se o cache preexistente estiver disponível sem regeneração. As estimativas fixas de artefatos diretos continuam visíveis.

O instalador reconhece pacotes DEB, Flatpaks do usuário e do sistema, Snap conhecido e executáveis disponíveis. Um aplicativo detectado é preservado no canal já utilizado. Binários portáteis arbitrários fora de locais conhecidos ou do PATH podem exigir conferência manual. Quando o aplicativo é novo, a instalação Flatpak por usuário pode configurar um remoto próprio para esse escopo. Uma configuração conflitante chamada `flathub` é preservada e indicada para revisão.

## Aplicativos especiais

- **ChatGPT Desktop.** A OpenAI oferece Linux Preview para Ubuntu 24.04 e 26.04 LTS com pacote DEB x64. O Pop!_OS está fora da lista de distribuições formalmente suportadas. Computer Use ainda está indisponível no Preview Linux. Em sessões Wayland, o aplicativo usa XWayland quando disponível. O Wayland nativo é experimental e janelas flutuantes, posicionamento, foco e atalhos podem ter funcionamento parcial. Para experimentá-lo, feche o aplicativo por completo e execute `chatgpt --ozone-platform=wayland`. [OpenAI](https://learn.chatgpt.com/docs/linux/linux-app#compatibility-and-limitations)
- **DaVinci Resolve.** As notas da edição gratuita 21.2.2 listam Rocky Linux 8.6, 32 GB de RAM, uma GPU discreta com ao menos 4 GB de VRAM e suporte a OpenCL 1.2 ou CUDA 12.8 com driver adequado. O alvo usa Pop!_OS com COSMIC, 16 GB de RAM e Intel UHD integrada. Em um ambiente que atenda aos requisitos, escolha **DaVinci Resolve 21.2.2 Update**, sem Studio no nome, no suporte da Blackmagic, selecione Linux, conclua o cadastro solicitado e siga o ReadMe oficial da versão. [Blackmagic Design](https://www.blackmagicdesign.com/support/readme/11690d9607014e7584a3818a6d69d955)
- **REAPER.** O atalho é separado da instalação portátil e preserva um executável preexistente. Abra-o com `~/.local/bin/reaper`. A avaliação oficial dura 60 dias. Para uso contínuo, obtenha uma licença aplicável diretamente da Cockos. [Cockos](https://www.reaper.fm/purchase.php)

### Instalação manual do ChatGPT Desktop

Se a validação automática falhar, o instalador informa o guia oficial e mantém a etapa pendente. Para a instalação manual, faça um novo download do DEB x64 pelo guia da OpenAI e siga as instruções para Ubuntu/Debian. Use o arquivo baixado diretamente da fonte oficial e descarte qualquer arquivo que tenha falhado na verificação. O próprio pacote configura o repositório assinado para atualizações. Depois de instalar, o Linux Setup detecta a versão registrada no dpkg ao retomar. [Guia e download da OpenAI](https://learn.chatgpt.com/docs/linux/linux-app#install-on-ubuntu-or-debian)

Na pasta em que o navegador salvou o DEB oficial, execute `sudo apt install ./chatgpt_amd64.deb`. Para retomar o restante do plano, use `bash install.sh --resume` no diretório do Linux Setup.

Para a instalação automática, a v0.4.1 fixa o caminho versionado do pacote no repositório da OpenAI. A validação da origem conferiu a assinatura de `InRelease`, o SHA-256 do índice `Packages` e o SHA-256 do DEB completo. Na execução, o instalador confere o SHA-256 fixado e os campos de nome, versão e arquitetura antes de iniciar o APT. [Índice amd64 da OpenAI](https://persistent.oaistatic.com/codex-app-prod/linux/deb/dists/stable/main/binary-amd64/Packages)

## Validação no Pop!_OS

1. Em Pop!_OS 26.04 x86_64 com sessão COSMIC, parta de um snapshot de VM e rode a prévia. Confira os itens informativos, as dependências de Flatpak e a estimativa do pacote quando disponível.
2. Teste uma seleção pequena, depois as demais categorias. Confira os pacotes nativos com `dpkg-query`, as instalações Flatpak com `flatpak list --user` e o REAPER com `~/.local/bin/reaper`. Abra os aplicativos gráficos na sessão COSMIC e confirme que o ArtCraft Launcher não instalou outros aplicativos. Para o ChatGPT, confira a abertura padrão no COSMIC e registre diferenças se experimentar o modo Wayland nativo.
3. Execute `bash install.sh --resume` com o plano concluído. Confirme no log que as etapas foram reaproveitadas. Repita com um aplicativo previamente instalado por outro gerenciador para conferir a deduplicação.
4. Num snapshot com aplicativos pendentes, interrompa a rede durante um download. Verifique no checkpoint que a etapa falha ficou pendente. Restaure a rede, rode `bash install.sh --dry-run --resume` e aplique `bash install.sh --resume`.
5. No Lenovo, valide reprodução e captura com a Intel UHD, áudio com REAPER e OBS e abertura dos aplicativos no COSMIC.

```bash
bash install.sh --dry-run --module produtividade --module criativos --module multimidia --module comunicacao --module utilitarios
bash install.sh --module app-artcraft --module app-obs
bash install.sh --dry-run --resume
```

A instalação e a abertura no Pop!_OS nativo e no Lenovo estão pendentes. Os testes do WSL não aplicam esses pacotes ao hospedeiro.
