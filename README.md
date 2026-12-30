# Linux Setup

Instalador modular planejado para configurar um **Pop!_OS 26.04 LTS com COSMIC** já instalado. A interface de terminal será escrita em Bash e Gum, em português do Brasil, com um menu textual equivalente para terminais sem Gum. [Pop!_OS na System76](https://system76.com/download-pop/)

## Estado do projeto

A **v0.1** define os requisitos, a arquitetura e a retomada de instalações interrompidas. A **v0.2** implementará o instalador principal, os menus, o modo `--dry-run` e as verificações automatizadas.

## Ambientes de validação

| Ambiente | Uso |
| --- | --- |
| Ubuntu no WSL | Desenvolvimento e testes dos scripts Bash com ShellCheck e Bats. |
| VM com Pop!_OS 26.04 LTS e COSMIC | Instalação completa, reexecução e retomada a partir de um snapshot limpo. |
| Lenovo IdeaPad | Instalação definitiva após a formatação e a aprovação da validação em VM. |

## Documentação

- [Requisitos e critérios de validação](docs/requirements.md)
- [Arquitetura do instalador e da TUI](docs/architecture.md)
- [Roadmap e plano da v0.2](docs/roadmap.md)
- [Checkpoints e retomada](docs/checkpoints.md)
- [Instruções para trabalhar no repositório](AGENTS.md)

## Licença

[MIT](LICENSE)
