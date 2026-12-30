# Migração para Pop!_OS 26.04 LTS no Lenovo

Este roteiro é para o Lenovo IdeaPad Slim 3 15IRH10 x86_64 com Intel Core i5-13420H, 16 GB de RAM, Intel UHD, SSD NVMe de 512 GB e a PreSonus AudioBox USB 96. A aprovação no modo Demo é preliminar. A homologação do Linux Setup em Pop!_OS nativo, dos aplicativos gráficos e do áudio continua pendente enquanto não houver os ensaios descritos no [relatório](auditoria-v060.md).

## Antes de formatar

- [ ] Faça cópia dos documentos, projetos, gravações, repositórios e trabalho do Windows ou do WSL que ainda exista. Inclua arquivos não rastreados e trabalho que ainda não esteja no remoto.
- [ ] Confira o HTML de favoritos já exportado para o HomeLab. Abra uma cópia local ou compare seu checksum com o original. Exporte também os favoritos do Brave atual, caso existam mudanças posteriores.
- [ ] Verifique o acesso ao Bitwarden, ao segundo fator e aos códigos de recuperação. Guarde separadamente o código do Brave Sync, as credenciais do disco, chaves SSH e a configuração do rclone em um meio privado e, quando adequado, criptografado. Não coloque esses dados no repositório, nos logs ou na linha de comando.
- [ ] Guarde as configurações do Git, VS Code, terminal e as preferências COSMIC existentes. Anote a URL do repositório, o identificador da revisão candidata e os aplicativos de que precisa. Enquanto a revisão não estiver publicada, guarde também uma cópia privada do projeto aprovado, sem dados pessoais.
- [ ] Guarde uma cópia externa independente e teste a restauração de arquivos representativos. Preserve o meio de recuperação do sistema anterior e a chave de recuperação da criptografia, se houver.
- [ ] Antes de confirmar a formatação, desconecte discos de backup. Identifique o NVMe de 512 GB pelo modelo e tamanho na interface do instalador.

## Baixar e verificar a ISO

1. Na página da System76, escolha **Pop!_OS 26.04 LTS para x86_64 Intel/AMD**, a opção genérica apropriada à Intel UHD integrada. Copie o SHA-256 publicado para a imagem exata que você baixou. [Download oficial](https://system76.com/download-pop/)
2. Na pasta do download, execute o bloco abaixo em Bash. Digite o nome exato do arquivo e o hash oficial quando solicitado. Se a verificação falhar, descarte a cópia e faça um novo download antes de gravar o pendrive.

   ```bash
   (
       set -e
       read -r -p 'Arquivo ISO baixado: ' iso
       read -r -p 'SHA-256 publicado pela System76: ' esperado
       [[ $esperado =~ ^[[:xdigit:]]{64}$ && -f $iso ]]
       calculado=$(sha256sum < "$iso")
       [[ ${calculado%% *} == "${esperado,,}" ]]
       printf 'SHA-256 conferido.\n'
   )
   ```

3. Grave a ISO com uma ferramenta indicada pela System76. Verifique qual pendrive está selecionado antes de gravar, pois o conteúdo dele será apagado. Inicialize pelo menu UEFI. Se precisar alterar a política de Secure Boot para inicializar a ISO, consulte as instruções da System76 e preserve antes a chave de recuperação do sistema anterior caso ele use criptografia vinculada ao firmware. [Criação do pendrive](https://www.system76.com/support/pop-live-disk/) · [Instalação oficial](https://support.system76.com/support/install-pop/)

## Ensaiar no modo Demo

1. Inicialize pelo pendrive, selecione **Try Demo Mode** e verifique a sessão COSMIC sem selecionar a instalação. Registre o modelo, a versão da ISO e o que funcionou ou falhou. [System76](https://support.system76.com/support/install-pop/)
2. Confira teclado, touchpad, brilho, tela externa se usada, Wi-Fi, Bluetooth, áudio interno e portas USB. Examine o NVMe pelo identificador e tamanho, sem particionar ou gravar nele. Confira a GPU e o driver, e teste suspensão/retomada se a sessão live oferecer essa opção.
3. Conecte a AudioBox USB 96 diretamente a uma porta USB. Em volume baixo, confirme que ela aparece como entrada e saída e que o driver nativo `snd-usb-audio` está associado ao dispositivo. Quando disponíveis na sessão, use `arecord -l`, `aplay -l` e `wpctl status`. Teste a detecção ao reconectar a interface, as duas entradas separadamente e a reprodução pelos fones. Registre o que depender de software ausente como pendente.
4. Após a instalação, repita o teste da interface no REAPER. Escolha entradas 1 e 2 e saídas 1 e 2, use 48 kHz e um buffer inicial de 256 amostras, quando configurável. Grave uma amostra autorizada em duas pistas mono, reproduza e meça a latência pela diferença entre transientes. Teste estabilidade com ALSA e, se o ambiente oferecer a ponte, com JACK sobre PipeWire. [Procedimento da AudioBox no REAPER](workstation.md#audiobox-usb-96-no-reaper) · [Manual da PreSonus](https://pae-web.presonusmusic.com/downloads/products/pdf/AudioBoxUSB96_OwnersManual_EN_29122021.pdf)

Interrompa a migração antes de formatar se um dispositivo obrigatório falhar, se o NVMe não estiver identificado com segurança ou se o backup não puder ser restaurado. Um periférico que funciona no live ainda precisa ser conferido no sistema instalado.

## Instalar o sistema e revisar o Linux Setup

1. Somente depois de validar o backup e os testes do modo Demo, selecione a instalação limpa no NVMe correto. Revise o alvo antes da etapa que apaga o disco. Instale o sistema conforme as instruções oficiais e inicialize pela unidade interna. [System76](https://support.system76.com/support/install-pop/)
2. Abra uma sessão COSMIC como seu usuário comum. Confirme `cat /etc/os-release`, `uname -m` e `printf '%s\n' "$XDG_CURRENT_DESKTOP"`. Se o Git estiver ausente, instale-o pelos repositórios do sistema. Clone o repositório oficial e confira a versão antes de aplicar qualquer plano.

   ```bash
   git clone https://github.com/eiSerjao/linux-setup.git
   cd linux-setup
   git status --short --branch
   bash install.sh --version
   bash install.sh --help
   bash install.sh --dry-run --module desenvolvimento --module produtividade --module homelab
   ```

   A clonagem entrega o conteúdo publicado no remoto. Para testar uma candidata ainda local, use a cópia privada da revisão auditada e confirme que ela informa a versão esperada.

3. Inicie com um plano pequeno. Revise pacotes, fontes e mudanças locais antes de confirmar. Quando houver passos APT, autorize `sudo` somente pelo prompt do instalador. Execute as categorias em rodadas que possa verificar. A TUI também aceita seleção individual.

   ```bash
   bash install.sh --module dev-git --module app-brave
   bash install.sh --dry-run --module criativos --module multimidia --module comunicacao --module utilitarios
   bash install.sh
   ```

   Leia as limitações de ChatGPT Desktop Linux Preview e DaVinci Resolve. No ArtCraft, o setup instala o launcher. A escolha dos aplicativos internos fica na interface oficial. [Catálogo e fontes](applications.md)

## Restaurar a configuração pessoal

- No Brave, importe o HTML a partir de uma cópia local e entre na cadeia de Sync somente no navegador. Autentique-se diretamente na extensão oficial do Bitwarden. Não cole códigos, senhas ou chaves em comandos, relatórios ou no repositório.
- Restaure um arquivo por vez usando `mig-git`, `mig-vscode`, `mig-rclone` ou `mig-terminal`. Feche o aplicativo correspondente, indique a cópia local e confirme depois de revisar o destino. O instalador salva a versão anterior em estado privado. Use os módulos `undo-*` para reverter a última alteração feita pelo instalador quando o arquivo atual ainda corresponde ao estado aplicado.
- Selecione `hl-alias` somente se quiser a configuração local. Compare a impressão digital do servidor por um canal confiável antes da primeira conexão e mantenha a verificação da chave SSH ativa. Não copie chaves privadas para o projeto. Antes de editar tema, dock, atalhos ou espaços de trabalho, use `cosmic-backup`. [Manual da estação](workstation.md)

## Validar e recuperar

1. Revise o log indicado pelo instalador e confira as versões registradas em dpkg ou Flatpak. Abra os aplicativos gráficos e confirme saída de áudio, captura, acesso local às configurações restauradas e a sessão COSMIC. Faça a validação do HomeLab com uma operação somente de leitura autorizada pelo proprietário.
2. Revise a retomada com `bash install.sh --dry-run --resume`. Rode `bash install.sh --resume` e confirme que o plano já atendido não reinstala ferramentas. Um diagnóstico de firmware pode consultar novamente os metadados locais. Confira o ponto em que o log e o checkpoint foram gravados.
3. Se o instalador parar, leia a primeira falha no terminal e no log. Em falhas de rede, restabeleça a conexão e revise o checkpoint antes de retomar. Em erro de assinatura ou checksum, não desative a proteção do APT e não execute o arquivo recusado. Use apenas a fonte oficial e uma revisão aprovada do Linux Setup.
4. Em caso de falha em pacote, siga o diagnóstico fornecido pelo APT e as instruções da System76 para recuperar o gerenciador. Se uma configuração pessoal ficar incorreta, use a reversão correspondente ou compare manualmente a cópia privada com o arquivo atual antes de restaurar. Não substitua edições posteriores em bloco. [Checkpoints](checkpoints.md) · [Recuperação do APT](https://support.system76.com/support/pop-incomplete-upgrade/)
5. Se o sistema não inicializar, use a partição de recuperação ou o pendrive no modo Demo para consultar os arquivos e salvar dados antes de tentar um reparo ou reinstalação. Não escolha uma opção que apague a unidade para acessar os backups. [Pop!_OS Recovery](https://www.system76.com/support/pop-recovery/)

Registre a versão do Pop!_OS, a revisão do Linux Setup, a seleção executada e os resultados. O registro compartilhável deve omitir credenciais, caminhos pessoais, endereços privados do HomeLab e identificadores físicos desnecessários.
