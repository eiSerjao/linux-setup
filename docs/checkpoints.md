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

Em uma execução real confirmada, o instalador mantém um bloqueio exclusivo por usuário enquanto lê, executa e atualiza o estado. Grava o plano antes da primeira alteração. Cada atualização é escrita em um arquivo temporário no mesmo diretório e publicada com uma substituição atômica. Se a gravação falhar, a execução para com o último checkpoint válido. O diretório, o checkpoint e os logs têm permissões restritas ao usuário.

## Retomada

1. Após corrigir a causa da interrupção indicada pelo log, escolher **Retomar execução** no menu ou usar `bash install.sh --resume`. Combinar com `--dry-run` para conferir o plano preservando o checkpoint.
2. Validar o arquivo, o ambiente, o plano e sua configuração. Se o checkpoint estiver ausente, ilegível ou incompatível, informar o motivo. Um novo plano pede confirmação explícita antes de substituir um checkpoint existente.
3. Revalidar as etapas na ordem salva. Quando o estado desejado já estiver presente, seguir para a próxima etapa. Quando houver alteração pendente, aplicar a operação de forma idempotente e só registrar conclusão após a verificação.

Se uma interrupção ocorrer após aplicar uma mudança e antes de salvar o checkpoint, a próxima execução detecta a mudança pela verificação local. A retomada continua a partir do estado atual e pode reaplicar operações necessárias. A simulação apenas consulta o estado e envia a prévia ao terminal.

## Cenários de validação

- Interromper entre duas etapas e verificar que a próxima execução preserva a etapa concluída.
- Interromper após uma alteração e antes da gravação do checkpoint. Confirmar que a retomada detecta o estado já atingido.
- Alterar o estado de uma etapa concluída e verificar que a retomada aplica a correção.
- Simular checkpoint inválido, execução simultânea e falha de gravação. Conferir o diagnóstico e a preservação do último estado válido.
- Executar `--dry-run --resume` e confirmar que o checkpoint e os logs persistentes permanecem intactos.
