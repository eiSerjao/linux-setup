# Requisitos

O Linux Setup automatiza a configuração de um Pop!_OS 26.04 LTS com COSMIC já instalado. A formatação, o particionamento e a instalação do sistema operacional ficam fora do escopo do instalador. O alvo definitivo é o Lenovo IdeaPad Slim 3 15IRH10, Intel Core i5-13420H, `x86_64`, 16 GB DDR5, GPU Intel UHD integrada e SSD NVMe de 512 GB, em uma instalação nativa do sistema.

## Requisitos do instalador

| Requisito | Critério de aceite |
| --- | --- |
| Bash e modularidade | `install.sh` é o ponto de entrada. Cada módulo declara as suas dependências e pode ser executado por meio do orquestrador. A seleção resolve as dependências e apresenta a ordem antes da execução. |
| Menu interativo | É possível selecionar vários módulos, revisar o plano, confirmar, cancelar e retomar pelas duas interfaces. Gum é a interface principal. O menu textual abre automaticamente quando Gum está ausente e pode ser escolhido com `--text`. |
| Acessibilidade e idioma | Menus, instruções e diagnósticos em português do Brasil. Todas as ações funcionam pelo teclado. A interface textual usa opções numeradas, texto legível em terminais estreitos e mensagens cujo sentido independe de cor, ícones ou animação. |
| Idempotência | Executar o mesmo plano duas vezes produz o mesmo estado desejado. A segunda execução evita reinstalações e duplicação de configurações. Etapas que falharam podem ser repetidas após corrigir a causa. |
| Simulação | `--dry-run` mostra as ações previstas usando verificações locais. A simulação envia a saída ao terminal e preserva arquivos, pacotes, serviços, logs persistentes e checkpoints. Também dispensa rede e elevação de privilégios. |
| Logs e erros | Cada execução real registra data e hora, módulo, etapa e resultado. Falhas mostram a causa disponível, o código da operação quando houver e o caminho do log, se ele pôde ser aberto. O instalador encerra com código diferente de zero em caso de falha. |
| Checkpoints | O instalador grava cada etapa concluída após verificar o resultado. `--resume` revisita o plano salvo, revalida o progresso e reaplica as etapas que ainda precisam de alteração. |
| Origem e integridade | Dependências usam os repositórios oficiais da distribuição ou canais oficiais do fornecedor. Artefatos baixados diretamente são verificados com assinatura ou checksum oficial publicado antes do uso. Se a verificação falhar ou estiver indisponível, a etapa falha. |
| Reprodutibilidade | O mesmo perfil gera um plano com ordem estável. Registre as versões resolvidas e fixe versões de artefatos diretos. Para pacotes dependentes do estado de um repositório, registre as versões efetivamente instaladas. |
| Desenvolvimento | Permitir selecionar qualquer ferramenta separadamente ou montar o perfil completo. Exibir as versões registradas no gerenciador local, as instalações externas reconhecidas, as fontes oficiais e a ação prevista para cada ferramenta. |
| Privilégios e configuração | Confirmar o plano e pedir autorização explícita para operações APT. Conservar configurações pessoais e arquivos APT existentes. Instalar somente etapas pendentes e dependências requeridas pelo APT. Manter credenciais fora dos logs e dos checkpoints. |
| Aplicativos | Selecionar os 16 itens individualmente ou em cinco categorias. Listar método, candidato local quando conhecido, dependências e tamanho instalado do pacote ou tamanho do download, com o recorte da estimativa. |
| Deduplicação | Reutilizar aplicativos encontrados via dpkg, Flatpak do usuário ou do sistema, Snap reconhecido ou binário disponível. Mostrar a versão se o gerenciador local a fornecer. Para um executável externo sem metadados, registrar presença sem executá-lo para descobrir a versão. |
| Aplicações especiais | Usar somente o launcher oficial da ArtCraft e o arquivo oficial x86_64 do REAPER. Exibir instruções para DaVinci Resolve gratuito e a situação do ChatGPT Desktop quando o alvo estiver fora dos canais oficiais. |
| HomeLab | Instalar clientes localmente e reutilizar rclone. Coletar, confirmar e salvar o alias SSH apenas no cliente. Preservar a verificação de chaves e as configurações do servidor. |
| Hardware e áudio | Ler o inventário local e orientar testes da AudioBox USB 96 com ALSA e PipeWire. A consulta de firmware é somente informativa. O pavucontrol é opcional. |
| Migração e COSMIC | Solicitar backups pessoais apenas na execução de uma restauração escolhida. Fazer cópia privada antes de substituir arquivos e permitir reversão protegida contra edições posteriores. Ajustes de aparência, dock, espaços e atalhos seguem as interfaces oficiais. |

## Fontes de desenvolvimento

| Ferramentas | Pacotes e origem |
| --- | --- |
| Git, GitHub CLI, Build Essential | `git`, `gh`, `build-essential` nos índices oficiais de Pop!_OS/Ubuntu 26.04 (Resolute). |
| .NET, Node.js e npm | `dotnet-sdk-10.0`, `nodejs` e `npm` nos mesmos índices. A linha do Node.js empacotada em Resolute é a 22 LTS. Instalações compatíveis das linhas 22, 24 e 26 detectadas localmente são aceitas pela v0.3.0. [Microsoft Learn](https://learn.microsoft.com/dotnet/core/install/linux-ubuntu-install) · [Calendário Node.js](https://github.com/nodejs/Release) |
| Python, pip e venv | `python3`, `python3-pip`, `python3-venv` em Resolute. |
| Docker Engine e Compose | `docker.io` e `docker-compose-v2` em Resolute. Instalações existentes de Docker CE com o plugin Compose são reaproveitadas. [Arquivo Ubuntu](https://packages.ubuntu.com/resolute/docker.io) · [Compose v2](https://packages.ubuntu.com/resolute/docker-compose-v2) |
| ShellCheck, Bats, curl, wget e jq | `shellcheck`, `bats`, `curl`, `wget`, `jq` em Resolute. |
| PostgreSQL e psql | `postgresql` e `postgresql-client` em Resolute. A instalação do servidor pode trazer o cliente como dependência. Selecionar psql sozinho requer apenas o cliente e suas dependências. [Pacotes de banco de dados de Resolute](https://packages.ubuntu.com/en/resolute/database/) |
| VS Code Stable | `code` no repositório APT estável da Microsoft. [VS Code para Linux](https://code.visualstudio.com/docs/setup/linux) |
| DBeaver Community | `dbeaver-ce` no repositório APT de DBeaver Community. [Instalação oficial do DBeaver](https://dbeaver.io/download/?arch=x86_64&os=linux&start=) |

O instalador confere a origem e a série dos candidatos selecionados. APT resolve as dependências usando as fontes e a política já configuradas no sistema. Para novas fontes de VS Code e DBeaver, o instalador confere o SHA-256 fixado da chave pública baixada e limita o uso dessa chave ao respectivo repositório com `Signed-By`. APT verifica os índices assinados e a integridade dos pacotes associados.

Os métodos, as fontes e as limitações de cada item da v0.4.1 estão no [catálogo de aplicativos](applications.md).

A origem dos clientes HomeLab e das ferramentas de áudio e personalização, os arquivos suportados e os critérios de teste nativo da v0.5 estão no [manual da estação](workstation.md).

A v0.6 preserva os perfis existentes e consolida os critérios para homologação no [relatório de auditoria](auditoria-v060.md).

## Validação por ambiente

| Ambiente | Verificações e evidências |
| --- | --- |
| Ubuntu no WSL | ShellCheck nos scripts e Bats com diretórios temporários e comandos simulados. Cobrir seleção com e sem Gum, argumentos, cancelamento, idempotência, ausência de efeitos em `--dry-run`, falhas e retomada. |
| GitHub Actions em Ubuntu | Executar ShellCheck e Bats em pull requests e em pushes na branch `main`. Falhas de lint ou de teste fazem a verificação falhar. |
| VM Pop!_OS com COSMIC | Partir de um snapshot limpo. Executar a simulação, aplicar o perfil completo, conferir aplicações e configurações no COSMIC, repetir o perfil e testar a retomada após uma interrupção controlada. Registrar a revisão do instalador, a versão do sistema e os resultados. |
| Lenovo IdeaPad | Executar a instalação definitiva após a formatação. Usar a revisão aprovada em VM, revisar o plano em `--dry-run` e verificar o perfil instalado na sessão COSMIC. |

- [ShellCheck](https://github.com/koalaman/shellcheck)
- [Bats](https://bats-core.readthedocs.io/en/stable/)
- [GitHub Actions](https://docs.github.com/en/actions/get-started/understand-github-actions)
