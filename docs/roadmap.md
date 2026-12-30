# Roadmap

| Versão | Objetivo | Entrega ou critério de conclusão |
| --- | --- | --- |
| v0.1 | Documentação e arquitetura | Seis documentos revisados, arquitetura definida e v0.2 planejada. |
| v0.2 | Instalador principal e menu interativo | Ponto de entrada Bash, TUI Gum, menu textual, simulação, logs, retomada e CI verificados com um módulo de demonstração. |
| v0.3 | Ferramentas de desenvolvimento | Módulos de desenvolvimento configurados a partir de fontes oficiais e verificados em VM. |
| v0.4 | Produtividade, multimídia e ArtCraft Launcher | Módulos adicionados ao catálogo e verificados quanto a instalação, abertura e reexecução. |
| v0.5 | HomeLab e personalização do COSMIC | Módulos aplicados e verificados numa sessão COSMIC em VM. |
| v0.6 | Testes e validação | Perfil completo homologado em VM a partir de snapshot limpo, com evidências de simulação, instalação, reexecução e retomada. |
| v1.0 | Primeira versão oficial | Publicar a revisão homologada e usá-la na instalação definitiva no Lenovo IdeaPad após a formatação. |

## Tarefa 01 da v0.1

- [x] Documentar o escopo, os requisitos e o papel de cada ambiente de validação.
- [x] Definir os contratos de interação, execução, simulação e checkpoints.
- [x] Planejar a implementação da v0.2 e seus critérios de aceite.

## Escopo da v0.2.0

1. Implementar o ponto de entrada, a verificação de ambiente e o orquestrador com um módulo de demonstração que opere em um diretório de teste.
2. Implementar a TUI em Gum e o menu textual, com seleção pelo teclado, revisão do plano, confirmação e cancelamento em português do Brasil.
3. Implementar `--dry-run`, o executor idempotente, os logs e a retomada. Exercitar uma falha controlada antes de concluir o plano de demonstração.
4. Adicionar ShellCheck, testes Bats e um workflow no GitHub Actions. Exercitar a interface no Ubuntu sob WSL e reservar a homologação da instalação completa para a VM Pop!_OS com COSMIC.

A v0.2 está pronta quando os dois menus selecionam o mesmo plano, a simulação deixa intactos o estado de teste e o checkpoint, duas aplicações seguidas preservam o mesmo resultado e uma falha controlada pode ser retomada. ShellCheck e Bats devem passar na CI. Os módulos de uso real entram a partir da v0.3.

## Proposta para a v0.3

1. Definir um perfil inicial de desenvolvimento com Git e ferramentas básicas de compilação. Registrar origem oficial e versão resolvida dos pacotes.
2. Implementar a verificação local de cada dependência e isolar as operações de APT que exigem privilégios. Preservar simulação e retomada nas novas etapas.
3. Cobrir falhas de pacotes e reexecução com Bats. Validar o perfil novo em uma VM Pop!_OS com COSMIC a partir de um snapshot limpo.
