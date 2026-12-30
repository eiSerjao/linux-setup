# Linux Setup

Instalador modular em Bash para configurar um **Pop!_OS 26.04 LTS com COSMIC** já instalado. A interface de terminal usa Gum quando disponível e oferece um menu textual. Os dois menus são em português do Brasil. [Pop!_OS na System76](https://system76.com/download-pop/)

## Estado do projeto

A **v0.2.0** inclui o núcleo da TUI, simulação, confirmação, logs e retomada. Os módulos `demo` e `demo-relatorio` demonstram a seleção múltipla e a resolução de dependências. A execução confirmada requer Pop!_OS 26.04 com COSMIC e grava apenas os artefatos da demonstração no diretório de estado do usuário.

## Como testar

```bash
bash install.sh --help
bash install.sh --version
bash install.sh --dry-run
bash install.sh --dry-run --text
bash install.sh --dry-run --module demo --module demo-relatorio
```

Em Ubuntu no WSL, use a simulação para conferir os menus e rode os testes automatizados para exercitar a aplicação e a retomada com um ambiente Pop!_OS simulado. Em um Pop!_OS compatível, `bash install.sh` abre o menu para executar a demonstração. Após uma interrupção, use `bash install.sh --dry-run --resume` para revisar o plano salvo ou `bash install.sh --resume` para retomá-lo.

Com ShellCheck e Bats disponíveis, execute os mesmos comandos configurados na CI.

```bash
shellcheck -x -a install.sh
bats tests
```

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
