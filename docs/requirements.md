# Requisitos

O Linux Setup automatiza a configuração de um Pop!_OS 26.04 LTS com COSMIC já instalado. A formatação, o particionamento e a instalação do sistema operacional ficam fora do escopo do instalador. O núcleo da v0.2.0 aplica apenas os módulos de demonstração.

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
