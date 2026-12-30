# Arquitetura

O instalador será uma TUI em Bash com Gum. A interface coleta as escolhas e apresenta o plano. O orquestrador decide a ordem e o executor comum aplica as mudanças. Os dois menus usam o mesmo catálogo, as mesmas mensagens de confirmação e o mesmo processo de retomada.

## Organização

| Caminho | Responsabilidade prevista |
| --- | --- |
| `install.sh` | Interpretar argumentos, verificar o ambiente, montar o plano e coordenar a execução. |
| `lib/` | Implementar os menus Gum e textual, o catálogo, o executor, os logs e a persistência dos checkpoints. |
| `modules/` | Declarar etapas de configuração com identificadores, dependências, verificação e aplicação. |
| `config/` | Manter perfis, fontes oficiais e versões dos artefatos usados pelos módulos. |
| `dotfiles/` | Manter arquivos de configuração aplicados pelos módulos pertinentes. |
| `tests/` | Manter testes Bats e dados de teste para simular pacotes, downloads e falhas. |
| `.github/workflows/ci.yml` | Executar ShellCheck e Bats em Ubuntu. |

## Interação

Em um terminal interativo, `install.sh` usa Gum se ele estiver disponível. Na ausência de Gum ou com `--text`, usa um menu numerado em Bash, com `printf` e `read -r`. O fluxo inclui seleção de módulos, revisão do plano e confirmação antes de aplicar. Se houver progresso salvo, o menu oferece a retomada. Cancelar na revisão ou encerrar a entrada interrompe a execução antes de aplicar o plano. [Gum](https://github.com/charmbracelet/gum)

O contrato abaixo está planejado para a v0.2.

| Argumento | Comportamento |
| --- | --- |
| `--help` | Mostrar a ajuda e sair. |
| `--text` | Forçar o menu textual em um terminal interativo. |
| `--dry-run` | Exibir o plano e os resultados das verificações locais, sem executar as alterações previstas. |
| `--module ID` | Selecionar um módulo pelo identificador. Pode ser repetido para compor o plano. |
| `--resume` | Carregar a seleção e a ordem do plano salvo. Pode ser combinado com `--dry-run` para pré-visualizar a retomada. É incompatível com `--module`. |

Sem terminal interativo, a v0.2 aceita `--help` ou uma simulação com seleção explícita via `--module` ou `--resume`. A aplicação real exige confirmação em um terminal. A ajuda e as mensagens de erro orientam a execução quando faltam argumentos.

## Planejamento e execução

1. Interpretar os argumentos e identificar o sistema. Antes de permitir aplicação real, validar o Pop!_OS 26.04, o ambiente COSMIC e a arquitetura exigida pelo plano. WSL e CI exercitam a lógica com testes e simulação.
2. Carregar a seleção do usuário ou o plano salvo. Resolver dependências em ordem estável definida pelo catálogo e rejeitar dependências ausentes ou circulares.
3. Mostrar o plano. Cada etapa descreve o estado desejado e faz uma verificação local que distingue estado atingido, alteração necessária e falha de verificação. Quando a simulação depende de uma etapa anterior ainda pendente, o plano explicita a condição.
4. Após a confirmação de uma execução real, adquirir o bloqueio do estado com `flock` e conferir novamente o estado relevante. Abrir o log e persistir o plano antes de executar a primeira alteração. Solicitar privilégios apenas nas operações que os exigem.
5. Verificar cada etapa imediatamente antes de aplicá-la. Se a condição já está satisfeita, registrar a conclusão. Caso contrário, aplicar a mudança por meio do executor comum, verificar o resultado e só então atualizar o checkpoint. A primeira falha encerra o plano e informa como retomá-lo.

Em `--dry-run`, o fluxo termina após o planejamento e as verificações locais. Ele pode ler o checkpoint existente, exibe as ações previstas e envia os diagnósticos ao terminal. A execução real grava um log por invocação em `${XDG_STATE_HOME:-$HOME/.local/state}/linux-setup/logs/`, com data e hora, módulo, etapa, resultado e código da operação quando aplicável. Registre informações suficientes para identificar a falha e omita credenciais, tokens e outros dados sensíveis. Consulte [Checkpoints](checkpoints.md) para o contrato de persistência.
