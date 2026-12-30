# Roadmap

| Versão | Objetivo | Entrega ou critério de conclusão |
| --- | --- | --- |
| v0.1 | Documentação e arquitetura | Seis documentos revisados, arquitetura definida e v0.2 planejada. |
| v0.2 | Instalador principal e menu interativo | Ponto de entrada Bash, TUI Gum, menu textual, simulação, logs, retomada e CI verificados com um módulo de demonstração. |
| v0.3 | Ferramentas de desenvolvimento | Perfil com 20 opções, incluindo PostgreSQL, psql e DBeaver Community. Código testado no WSL com APT simulado. Instalação em VM pendente. |
| v0.4 | Produtividade, multimídia e ArtCraft Launcher | 16 itens em cinco categorias. Integração e execução simulada no WSL. Instalação, abertura e reexecução em Pop!_OS nativo pendentes. |
| v0.5 | HomeLab, hardware, migração e personalização do COSMIC | TUI e configurações locais testadas em ambiente simulado. Homologação nativa, incluindo AudioBox e COSMIC, pendente. |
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

## Escopo da v0.3.0

1. Integrar as 20 ferramentas como escolhas individuais e como perfil completo, com versões locais e fontes oficiais exibidas no plano.
2. Aplicar somente etapas pendentes após autorização explícita, com fontes assinadas, logs de versão e retomada por ferramenta.
3. Validar em Pop!_OS 26.04 com COSMIC a partir de um snapshot limpo. Confirmar a instalação independente de psql, a abertura dos aplicativos gráficos, a reexecução e a retomada após falha de rede.

## Escopo da v0.4.0

- Automatizar instalações por APT oficial, DEB verificado, Flathub ou arquivo portátil verificado. Informar a situação oficial de ChatGPT Desktop e DaVinci Resolve gratuito no catálogo.
- Preservar a seleção, a verificação local e os checkpoints da v0.3.0. Validar duplicatas, dependências e recuperação no WSL.
- Homologar os aplicativos em Pop!_OS 26.04 com COSMIC e validar áudio, vídeo e aceleração na Intel UHD do Lenovo.

## Correção da v0.4.1

- Instalação do DEB x64 oficial do ChatGPT Desktop Linux Preview com versão e SHA-256 fixados a partir do índice assinado da OpenAI.
- Orientação manual em caso de falha na validação do DEB. Instalação no Pop!_OS nativo, abertura no COSMIC e testes de Wayland continuam pendentes.

## Escopo da v0.5.0

1. Instalar somente clientes HomeLab e oferecer o alias SSH local opcional com cópia de segurança e reversão.
2. Inspecionar hardware, firmware e áudio, oferecer pavucontrol e documentar a configuração e os testes da AudioBox no REAPER.
3. Migrar arquivos locais escolhidos, orientar Brave Sync e Bitwarden e oferecer JetBrains Mono e cópia privada para ajustes pelas interfaces COSMIC.

## Roteiro para a v0.6.0

1. Homologar em VM Pop!_OS 26.04 a aplicação, reexecução e retomada dos perfis de desenvolvimento, aplicativos e HomeLab. Conferir isolamento do servidor remoto e reaproveitamento de instalações existentes.
2. Validar com arquivos de exemplo os fluxos de migração, recusa, reversão e cópia COSMIC. Revisar os resultados da suíte automatizada e registrar falhas reproduzíveis com o plano e o estado inicial.
3. Validar no Lenovo o inventário real, a consulta de firmware sem atualização e a AudioBox em ALSA e PipeWire, com captura nos dois canais e medição de latência. Conferir tema, dock, atalhos e espaços de trabalho na sessão COSMIC.
