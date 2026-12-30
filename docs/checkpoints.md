# Checkpoints e retomada

O checkpoint guarda o progresso de um plano por usuário. A unidade de retomada é uma etapa identificada pelo par módulo e etapa. Uma etapa concluída significa que sua condição final foi verificada. A retomada reaproveita o plano salvo e revalida essas condições.

## Estado persistido

O estado fica em `${XDG_STATE_HOME:-$HOME/.local/state}/linux-setup/checkpoint.tsv`. O arquivo usa registros tabulados com um esquema versionado. O leitor trata o conteúdo como dados e valida os campos antes de usá-los.

| Campo | Uso |
| --- | --- |
| Versão do esquema | Identificar o formato e detectar incompatibilidades. |
| Versão do plano | Detectar mudanças nos contratos dos módulos ou de suas etapas. |
| Ambiente | Identificar a máquina, a versão do sistema e a arquitetura para evitar retomar um plano em outro ambiente. |
| Seleção e ordem de execução | Preservar os IDs dos módulos selecionados e a sequência das etapas resolvidas, incluindo dependências. |
| Configuração do plano | Conferir se o perfil e os parâmetros que afetam as etapas correspondem ao plano salvo, sem armazenar segredos. |
| Etapas verificadas | Registrar cada etapa como `pendente` ou `concluida`. As etapas concluídas formam uma sequência contínua desde o início do plano. |

O esquema continua na versão 1. Os planos de demonstração da v0.2 continuam com revisão 1 e podem ser retomados. Planos que incluem desenvolvimento usam revisão 2 e registram a seleção e a ordem resolvida das ferramentas, inclusive PostgreSQL, psql e DBeaver quando selecionados. Cada ferramenta ocupa uma etapa `dev-*/pacote`.

Planos com aplicativos usam revisão 3. A sequência armazena IDs `app-*/instalacao`, com uma etapa adicional `app-reaper/atalho`. Flatpak e Flathub têm checkpoints próprios quando entram como dependências. Passos informativos em planos mistos significam que a orientação foi exibida. Uma revisão 1 ou 2 continua válida para suas seleções originais.

A v0.4.1 mantém a revisão 3 e o ID `app-chatgpt/instalacao`. Se um checkpoint da v0.4.0 registrou o ChatGPT como orientação exibida, a retomada verifica a instalação pelo estado local e apresenta a instalação como pendente quando o aplicativo está ausente. Uma falha na validação do DEB mantém a etapa pendente e exibe a alternativa manual da OpenAI.

Na v0.5.0, planos com opções de estação usam revisão 4. Planos anteriores preservam suas revisões e IDs. O alias SSH e as restaurações pedem novamente os dados quando uma etapa ainda está pendente. Uma etapa de restauração concluída é verificada pela cópia privada correspondente. O checkpoint guarda somente as etapas, sem endereços SSH, caminhos dos arquivos de origem ou conteúdo de configuração.

Em uma execução real confirmada, o instalador mantém um bloqueio exclusivo por usuário enquanto lê, executa e atualiza o estado. Grava o plano antes da primeira alteração. Cada atualização é escrita em um arquivo temporário no mesmo diretório e publicada com uma substituição atômica. Se a gravação falhar, a execução para com o último checkpoint válido. O diretório, o checkpoint e os logs têm permissões restritas ao usuário.

## Retomada

1. Após corrigir a causa da interrupção indicada pelo log, escolher **Retomar execução** no menu ou usar `bash install.sh --resume`. Combinar com `--dry-run` para conferir o plano preservando o checkpoint.
2. Validar o arquivo, o ambiente, o plano e sua configuração. Se o checkpoint estiver ausente, ilegível ou incompatível, informar o motivo. Um novo plano pede confirmação explícita antes de substituir um checkpoint existente.
3. Revalidar as etapas na ordem salva. Quando o estado desejado já estiver presente, seguir para a próxima etapa. Quando houver alteração pendente, aplicar a operação de forma idempotente e só registrar conclusão após a verificação.

Se uma interrupção ocorrer após aplicar uma mudança e antes de salvar o checkpoint, a próxima execução detecta a mudança pela verificação local. A retomada continua a partir do estado atual e pode reaplicar operações necessárias. A simulação apenas consulta o estado e envia a prévia ao terminal.

Para um pacote pendente, a retomada verifica novamente a instalação local e resolve um candidato oficial a partir do APT. Se a fonte assinada do fornecedor já havia sido publicada antes da interrupção, ela é reaproveitada. Uma etapa de desenvolvimento conclui quando a verificação confirma a instalação compatível. A versão detectada aparece no log da execução, enquanto o checkpoint guarda o progresso e os identificadores da seleção.

Em aplicativos, o download e a verificação do artefato precedem a aplicação. A retomada consulta a instalação local antes de baixar de novo. Se a distribuição portátil do REAPER já foi publicada, a retomada pode prosseguir diretamente para o atalho. Se a atualização APT falhou após a criação da fonte Brave, a fonte oficial é reaproveitada.

## Ponto de retomada do desenvolvimento da v0.4.0

- Catálogo com cinco categorias, 16 itens individuais, fontes e tratamento especial implementados.
- ShellCheck e os 39 testes Bats concluídos no Ubuntu WSL. A suíte cobre simulação, seleção, falha de download, deduplicação e retomada. Os checkpoints das versões anteriores continuam no formato original.
- Categoria Criativos conferida com Gum real. O índice APT do Brave, o descritor do Flathub e os hashes dos arquivos oficiais de ArtCraft Launcher e REAPER foram conferidos em ambientes temporários. O Obsidian foi conferido pelos metadados oficiais e exercitado com download simulado.
- A homologação dos aplicativos no Pop!_OS nativo com COSMIC e no hardware Lenovo está pendente. Siga o [roteiro de validação](applications.md).

## Ponto de retomada do desenvolvimento da v0.5.0

- Catálogo HomeLab, inventário de hardware, migração local e guias COSMIC integrados à TUI. A configuração do cliente SSH e as restaurações têm cópia privada em `linux-setup/backups/`.
- A referência `current` de uma restauração aponta à cópia anterior e ao estado esperado do destino. Uma interrupção antes da publicação deixa o arquivo anterior intacto. Ao retomar, a etapa pode pedir o backup local de novo. A reversão preserva edições posteriores e exige confirmação.
- ShellCheck e 52 testes Bats passaram no Ubuntu WSL. A prévia HomeLab também foi conferida com Gum real, preservando o estado.
- Diagnóstico físico, captura e latência da AudioBox, consulta ao fwupd e ajustes COSMIC permanecem pendentes no Lenovo ou em VM conforme o [manual da estação](workstation.md).

## Cenários de validação

- Interromper entre duas etapas e verificar que a próxima execução preserva a etapa concluída.
- Interromper após uma alteração e antes da gravação do checkpoint. Confirmar que a retomada detecta o estado já atingido.
- Alterar o estado de uma etapa concluída e verificar que a retomada aplica a correção.
- Simular checkpoint inválido, execução simultânea e falha de gravação. Conferir o diagnóstico e a preservação do último estado válido.
- Executar `--dry-run --resume` e confirmar que o checkpoint e os logs persistentes permanecem intactos.

## Ponto de retomada do desenvolvimento da v0.6.0

- A revisão dos checkpoints continua na versão 4 para planos de estação. As revisões 1, 2 e 3 continuam válidas para as seleções anteriores.
- ShellCheck e 59 testes Bats passaram no Ubuntu WSL. O rastreamento da simulação cobriu o plano completo, a retomada e a prévia com Gum. Os achados e os critérios de liberação estão no [relatório](auditoria-v060.md).
- A próxima validação começa em uma VM Pop!_OS com snapshot limpo e continua no Lenovo seguindo o [guia de migração](migracao-pop-os.md). Registre a revisão ensaiada e mantenha as cópias verificadas antes de qualquer formatação.
