# Auditoria da v0.6.0

A v0.6.0 é candidata à homologação para Pop!_OS 26.04 LTS com COSMIC. A validação automatizada usa o Ubuntu 26.04 no WSL e um ambiente de teste que simula o Pop!_OS nativo. A instalação real do perfil no Pop!_OS e os testes físicos no Lenovo são critérios separados.

## Achados e correções

| Achado | Correção e cobertura |
| --- | --- |
| APT abria arquivos temporários anônimos na simulação mesmo com a gravação do cache persistente desativada. | O `--dry-run` usa `apt-cache --no-generate policy` apenas para ler um cache existente. A leitura de metadados que pode descomprimir listas fica fora da simulação. Para aplicativos Flatpak instalados, a prévia verifica os arquivos locais sem chamar o cliente Flatpak. |
| Uma autorização administrativa do plano podia alcançar uma etapa que se tornasse pendente depois do resumo. | A aprovação cobre as etapas administrativas pendentes na prévia. Se uma nova alteração privilegiada for necessária, a etapa fica pendente para revisão e nova autorização. |
| Um DEB já verificado continuava em um diretório gravável pelo usuário ao ser passado para o APT privilegiado. | O DEB é copiado para um diretório temporário de propriedade de root, com SHA-256 conferido novamente antes de o APT receber a cópia. Fontes APT do instalador também são copiadas, verificadas e publicadas sem substituir o arquivo alvo. |
| Fontes APT locais podiam dispensar assinaturas e a leitura do Flathub aceitava campos de confiança contraditórios. | Operações APT recusam fontes ativas com opções explícitas que dispensam segurança e desabilitam permissões de instalação insegura na invocação. O remoto Flathub exige URL oficial, verificação GPG explícita para o repositório e o resumo, e uma única definição coerente dos campos de confiança. |
| Uma restauração idêntica podia solicitar novamente o backup ao retomar. Edições ocorridas durante a preparação de um arquivo podiam ser perdidas na publicação. | Restaurações sem diferença registram somente metadados privados quando necessário. Aplicação e reversão revalidam o destino após a preparação da cópia. O teste preserva a edição feita durante a preparação. |
| Um redirecionamento de `XDG_STATE_HOME` podia colocar estado e logs na árvore do repositório. | O caminho efetivo do estado é verificado antes da leitura ou gravação. O rastreamento do Bash é desativado na entrada, antes de lidar com dados da configuração. Backups mantêm a proteção por usuário e as entradas de migração são ocultadas. |

## Evidências

- **59 testes Bats passaram** e o ShellCheck concluiu sem alertas. O plano integrado aplica e retoma os perfis principais em um Pop!_OS simulado, com APT e Flatpak substituídos por comandos de teste. A suíte cobre clientes HomeLab, alias local, dependências, aplicações, falhas de rede e de publicação, recusa administrativa, idempotência e reversão. Os logs e checkpoints de teste foram conferidos com marcadores fictícios de dados privados.
- O rastreamento com `strace` no Ubuntu WSL cobriu o plano completo, `--dry-run --resume` e a prévia HomeLab com Gum real. Nesses fluxos, o instalador não abriu arquivos comuns para gravação, não executou ferramentas de elevação e não abriu sockets de rede. Terminal, pipes e `/dev/null` ficaram fora da contagem de escritas em arquivos comuns. As conexões ficaram bloqueadas durante a instrumentação. O checkpoint pré-existente permaneceu intacto.
- As assinaturas dos índices oficiais Microsoft, DBeaver, Brave e OpenAI foram rechecadas com as chaves públicas dos fornecedores previamente obtidas para os testes. Também foram rechecados os hashes das chaves pinadas, do descritor Flathub e dos arquivos de ChatGPT, Obsidian, ArtCraft Launcher e REAPER. O DEB completo do Obsidian correspondeu ao SHA-256 publicado e ao pacote `obsidian` 1.16.2 para amd64. Esses testes ocorreram fora do APT do hospedeiro, sem executar os pacotes.
- O Flatpak 1.16.6, extraído para um diretório temporário, aceitou o descritor oficial e gravou localmente a URL e as duas opções de verificação GPG esperadas. O teste usou um perfil descartável e não instalou aplicativos. A resolução do Flathub na rede e a instalação dos aplicativos ficam para a homologação nativa.
- A triagem por padrões de chaves privadas, tokens e credenciais comuns nos arquivos rastreados e no histórico Git local não identificou correspondências. É uma triagem de formatos conhecidos. As cópias reais do usuário, o cofre e as configurações do servidor não foram consultados.
- A auditoria encontrou apenas operações locais para HomeLab. A instalação dos clientes não chama SSH, rsync, rclone, Samba ou Wake-on-LAN contra um destino remoto. O alias validado não altera opções de verificação de chave do OpenSSH nem modifica o servidor.

## Riscos residuais e limites

- O APT continua dependendo das chaves de confiança configuradas pelo administrador e da política do sistema ao resolver dependências. A validação do candidato selecionado verifica a origem oficial. O instalador não substitui o conjunto de chaves de uma fonte que o administrador já configurou. Da mesma forma, um remoto Flathub pré-existente usa o chaveiro local configurado para ele. Pacotes assinados podem executar os scripts publicados pelos fornecedores.
- Os artefatos diretos e as chaves fixadas podem mudar ou deixar de ser servidos. A validação deve falhar nesse caso. Uma atualização dos dados fixados exige conferir novamente a fonte oficial e registrar a evidência.
- A revalidação de arquivo cobre mudanças durante a preparação da cópia. O fluxo ainda pressupõe uma sessão de usuário confiável e não substitui o fechamento de editores e aplicativos durante a restauração.
- Pop!_OS está fora da lista formal do ChatGPT Desktop Linux Preview. DaVinci Resolve gratuito permanece informativo, pois o hardware e o sistema do Lenovo não atendem aos requisitos Linux publicados para a versão documentada. [Catálogo e limitações](applications.md)
- Os testes usam um checkout confiável e ferramentas do sistema. A suíte e o rastreamento no WSL não homologam drivers, serviços, dependências do Pop!_OS nativo ou comportamento gráfico.

## Pendências nativas

| Ambiente | Evidência pendente |
| --- | --- |
| VM Pop!_OS 26.04 LTS com COSMIC, a partir de snapshot limpo | Instalar os perfis, abrir os aplicativos, conferir fontes APT e Flatpak, repetir a instalação, interromper um download e retomar a partir do checkpoint. Validar recusa, reversão e reabertura de configurações. |
| Lenovo em modo Demo e depois no sistema instalado | Confirmar armazenamento, GPU e driver, Wi-Fi, Bluetooth, suspensão, periféricos e os menus do COSMIC. Validar a consulta de firmware sem atualizar dispositivos. |
| PreSonus AudioBox USB 96 no Lenovo | Confirmar driver nativo, duas entradas, saídas, reprodução, PipeWire/ALSA e teste de latência com REAPER. Registrar taxa, buffer, condições e resultados. |

Não havia uma VM Pop!_OS disponível no ambiente de execução da auditoria. Nenhuma instalação real foi executada no WSL. O procedimento para preparar o ambiente e coletar essas evidências está no [guia de migração](migracao-pop-os.md).

A validação da candidata foi executada localmente. A execução do GitHub Actions para a revisão publicada continua pendente.

## Critérios para liberar a v1.0.0

- Registrar a revisão a publicar, a versão exata da ISO e os resultados da suíte e da CI nessa revisão.
- Aprovar os testes nativos em VM e executar a validação física dos recursos necessários ao proprietário. Registrar explicitamente as limitações e decisões para itens não homologados.
- Completar instalação, reexecução, falha de download e retomada, além do plano de recuperação de configurações, sem perder dados nem desativar verificações de segurança.
- Revalidar chaves, índices e downloads fixados na revisão de liberação. Resolver falhas impeditivas ou formalizar riscos aceitos.
- Conferir pelo menos uma restauração de backup antes de formatar e obter a autorização do proprietário para publicar e usar a v1.0.0.
