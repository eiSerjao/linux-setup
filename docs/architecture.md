# Arquitetura

O instalador é uma TUI em Bash com Gum. A interface coleta as escolhas e apresenta o plano. O orquestrador decide a ordem e o executor comum aplica as mudanças. Os dois menus usam o mesmo catálogo, as mesmas confirmações e o mesmo processo de retomada.

## Organização

| Caminho | Responsabilidade |
| --- | --- |
| `install.sh` | Interpretar argumentos, verificar o ambiente, montar o plano e coordenar a execução. |
| `lib/` | Implementar os menus Gum e textual, o catálogo, o executor, os logs e a persistência dos checkpoints. |
| `modules/demo.sh` | Verificar e aplicar as etapas dos módulos `demo` e `demo-relatorio`. |
| `modules/development.sh` | Declarar 20 ferramentas selecionáveis, suas dependências, inspeção local e instalação. O perfil `desenvolvimento` agrega as ferramentas. |
| `modules/applications.sh` | Declarar aplicativos, categorias, dependências, detecção de instalações existentes e orientações oficiais. |
| `lib/apt.sh` | Ler o estado de dpkg e o cache APT, validar candidatos oficiais e preparar as fontes assinadas necessárias. |
| `lib/flatpak.sh` | Inspecionar instalações locais, verificar a configuração do remoto e preparar Flathub por usuário. |
| `lib/application-artifacts.sh` | Conferir artefatos DEB oficiais e preparar o REAPER portátil e seu atalho. |
| `modules/workstation.sh` | Integrar as opções HomeLab, hardware, migração e COSMIC ao catálogo, ao APT e ao executor. |
| `lib/local-settings.sh` | Verificar, copiar, publicar e reverter arquivos de configuração individuais em escopo de usuário. |
| `tests/` | Manter testes Bats com terminais, ambiente de teste e falhas controladas. |
| `.github/workflows/ci.yml` | Executar ShellCheck e Bats em Ubuntu. |

## Interação

Em um terminal interativo, `install.sh` usa Gum se ele estiver disponível. Na ausência de Gum, em um terminal básico ou com `--text`, usa um menu numerado em Bash. No Gum, use Espaço para marcar módulos e Enter para revisar. No menu textual, digite os números separados por espaços. O fluxo exibe o resumo antes de pedir confirmação. Com um checkpoint salvo, o menu oferece a retomada. [Gum](https://github.com/charmbracelet/gum)

| Argumento | Comportamento |
| --- | --- |
| `--help` | Mostrar a ajuda e sair. |
| `--version` | Mostrar a versão do Linux Setup e sair. |
| `--text` | Forçar o menu textual em um terminal interativo. |
| `--dry-run` | Exibir o plano e os resultados das verificações locais, sem executar as alterações previstas. |
| `--module ID` | Selecionar um módulo pelo identificador. Pode ser repetido para compor o plano. |
| `--resume` | Carregar a seleção e a ordem do plano salvo. Pode ser combinado com `--dry-run` para pré-visualizar a retomada. É incompatível com `--module`. |

Sem terminal interativo, use `--help`, `--version` ou uma simulação com seleção explícita via `--module` ou `--resume`. A aplicação exige confirmação em um terminal. Os módulos da demonstração gravam apenas em `${XDG_STATE_HOME:-$HOME/.local/state}/linux-setup/`.

## Planejamento e execução

1. Interpretar os argumentos e identificar o sistema. A aplicação exige Pop!_OS 26.04 em uma sessão COSMIC fora do WSL, com arquitetura `x86_64` ou `aarch64`. WSL e CI exercitam a lógica com testes e simulação.
2. Carregar a seleção do usuário ou o plano salvo. Resolver dependências em ordem estável definida pelo catálogo e rejeitar dependências ausentes ou circulares.
3. Mostrar o plano. Cada etapa descreve o estado desejado e faz uma verificação local que distingue estado atingido, alteração necessária e falha de verificação. Quando a simulação depende de uma etapa anterior ainda pendente, o plano explicita a condição.
4. Após a confirmação de uma execução real, adquirir o bloqueio do estado com `flock` e conferir novamente o estado relevante. Abrir o log e persistir o plano antes de executar a primeira alteração. Solicitar privilégios apenas nas operações que os exigem.
5. Verificar cada etapa imediatamente antes de aplicá-la. Se a condição já está satisfeita, registrar a conclusão. Caso contrário, aplicar a mudança por meio do executor comum, verificar o resultado e só então atualizar o checkpoint. A primeira falha encerra o plano e informa como retomá-lo.

Em `--dry-run`, o fluxo termina após o planejamento e as verificações locais. Ele pode ler o checkpoint existente, exibe as ações previstas e envia os diagnósticos ao terminal. A execução real grava um log por invocação em `${XDG_STATE_HOME:-$HOME/.local/state}/linux-setup/logs/`, com data e hora, módulo, etapa, resultado e código da operação quando aplicável. Registre informações suficientes para identificar a falha e omita credenciais, tokens e outros dados sensíveis. Consulte [Checkpoints](checkpoints.md) para o contrato de persistência.

A prévia usa `apt-cache --no-generate` somente para a política local. O tamanho de um pacote APT depende de leitura de listas e é mostrado na revisão interativa quando disponível. A simulação preserva as estimativas fixas dos artefatos diretos. Flatpaks existentes são reconhecidos pelo arquivo local e a versão pode ser consultada fora da simulação.

## Desenvolvimento

O perfil aceita aplicação em Pop!_OS 26.04 nativo com COSMIC e arquitetura `x86_64`. A prévia consulta o banco local do dpkg e o cache do APT com a gravação de cache desativada. Binários externos conhecidos são reconhecidos pelo caminho ou por metadados locais quando disponíveis. Binários do Windows acessíveis pelo PATH do WSL ficam fora da prévia para o Linux nativo. Quando a versão externa não pode ser identificada localmente, a TUI informa essa condição. Para Node.js, .NET e Docker, instalações externas que exigem verificação manual geram um diagnóstico antes de qualquer aplicação.

Depois da revisão, uma segunda confirmação autoriza as operações APT. A primeira instalação pendente atualiza os índices. Uma fonte de fornecedor é preparada apenas quando uma ferramenta selecionada precisa dela e o índice da fonte ainda não está configurado. O instalador publica o arquivo Deb822 com a chave embutida sem substituir arquivos existentes. Em seguida, atualiza os índices, seleciona um candidato oficial e instala a versão resolvida sem recomendações ou remoções automáticas. A verificação pós-instalação lê a versão registrada no dpkg antes de salvar o checkpoint.

A aprovação administrativa vale para as etapas pendentes exibidas. Se uma etapa passar a exigir privilégios depois da prévia, o executor interrompe o plano para nova revisão. O APT recusa fontes ativas com opções explícitas de dispensa de verificação. Os DEBs diretos chegam ao APT por uma cópia protegida temporária cujo hash é conferido após a cópia.

O escopo de aplicação cobre pacotes e fontes APT necessários. A configuração de contas, grupos, credenciais, extensões e bancos de aplicação fica a cargo do usuário. Saídas brutas de APT ficam no terminal. O log do projeto registra o resultado, os códigos de falha e as versões detectadas.

## Aplicativos

As categorias expandem para IDs individuais pelo catálogo comum. Um aplicativo Flatpak novo usa o remoto do usuário. O plano inclui Flatpak e Flathub como dependências, dispensando a configuração implícita quando o aplicativo escolhido já existe por outro método. A inspeção usa o banco do dpkg, os metadados locais de Flatpak e Snap e a presença de binários. A TUI consulta a versão de um Flatpak somente quando encontra uma instalação local.

Brave usa seu repositório APT estável com chave conferida e restrita ao repositório. Os pacotes DEB do ChatGPT Desktop, Obsidian e ArtCraft Launcher usam builds oficiais fixados. Antes do APT, o instalador confere SHA-256, nome, versão e arquitetura do pacote. O próprio DEB do ChatGPT configura a fonte assinada da OpenAI para atualizações conforme as regras do pacote. O REAPER é publicado em um diretório versionado no estado do usuário, com um atalho de terminal separado. Flatpak, o remoto Flathub e o REAPER rodam no escopo do usuário, exceto a instalação do próprio pacote APT `flatpak` quando necessário.

DaVinci Resolve é um passo informativo. Uma seleção composta só por ele termina após a orientação, sem abrir log ou checkpoint. Se aparecer em um plano com instalações, o registro indica que a orientação foi exibida. O aplicativo exige um usuário normal para aplicar mudanças e controla `sudo` apenas na etapa administrativa confirmada.

## Estação de trabalho

Os clientes HomeLab, pavucontrol e JetBrains Mono usam o executor APT já existente. O catálogo aponta a escolha HomeLab de rclone à etapa original do aplicativo. O inventário lê `/proc`, `/sys` e o estado local da sessão. A consulta `fwupdmgr get-updates` usa somente metadados locais e roda após a confirmação no ambiente nativo.

O alias SSH e as restaurações de arquivo pedem os dados durante a execução, sem registrá-los no checkpoint ou no log. O instalador confirma novamente cada alteração de arquivo, grava uma cópia privada e publica a versão nova por substituição atômica. A reversão verifica se o conteúdo atual ainda é o que foi aplicado, preservando edições feitas posteriormente.

O COSMIC é personalizado pelas interfaces oficiais. O instalador pode instalar a fonte JetBrains Mono e copiar a configuração de usuário antes dos ajustes. O retorno de um snapshot COSMIC completo é guiado fora da sessão gráfica. [Manual da estação](workstation.md)
