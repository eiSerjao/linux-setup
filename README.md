# Linux Setup

Instalador modular em Bash para configurar um **Pop!_OS 26.04 LTS com COSMIC** já instalado. A interface de terminal usa Gum quando disponível e oferece um menu textual. Os dois menus são em português do Brasil. [Pop!_OS na System76](https://system76.com/download-pop/)

## Estado do projeto

A **v0.6.0** é a candidata auditada, sem novidades no catálogo. Consulte o [relatório da auditoria](docs/auditoria-v060.md) para as correções, os testes pendentes e os critérios da v1.0.0. O [guia de migração](docs/migracao-pop-os.md) cobre backup, ISO, modo Demo, instalação e recuperação no Lenovo.

A **v0.5.0** adiciona clientes HomeLab, inventário de hardware e áudio, restauração local de configurações com cópia de segurança e guias do COSMIC. O [manual da estação](docs/workstation.md) detalha os IDs, a migração e o ajuste da AudioBox USB 96 no REAPER.

A **v0.4.1** automatiza a instalação do ChatGPT Desktop Linux Preview a partir do DEB x64 oficial da OpenAI. Dos 16 itens do catálogo, 15 têm instalação ou configuração automatizada. DaVinci Resolve gratuito permanece como orientação. O [catálogo de aplicativos](docs/applications.md) registra as fontes, as limitações no Pop!_OS com COSMIC e a instalação manual do ChatGPT.

O alvo é o **Lenovo IdeaPad Slim 3 15IRH10**, Intel Core i5-13420H, Intel UHD integrada, 16 GB DDR5 (8 GB + 8 GB) e SSD NVMe de 512 GB, com Pop!_OS 26.04 LTS e COSMIC nativos em `x86_64`. As 20 ferramentas da v0.3.0 continuam disponíveis no perfil `desenvolvimento`. Os módulos `demo` e `demo-relatorio` também continuam disponíveis.

| Ferramentas | IDs para seleção individual |
| --- | --- |
| Git, GitHub CLI, Build Essential, VS Code Stable | `dev-git`, `dev-gh`, `dev-build-essential`, `dev-vscode` |
| .NET SDK 10 LTS, Node.js LTS, npm | `dev-dotnet`, `dev-nodejs`, `dev-npm` |
| Python 3, pip, venv | `dev-python`, `dev-pip`, `dev-venv` |
| Docker Engine, Docker Compose v2 | `dev-docker`, `dev-compose` |
| ShellCheck, Bats, curl, wget, jq | `dev-shellcheck`, `dev-bats`, `dev-curl`, `dev-wget`, `dev-jq` |
| PostgreSQL, cliente psql, DBeaver Community | `dev-postgresql`, `dev-psql`, `dev-dbeaver` |

## Como testar

```bash
bash install.sh --help
bash install.sh --version
bash install.sh --dry-run
bash install.sh --dry-run --text
bash install.sh --dry-run --module desenvolvimento
bash install.sh --dry-run --module dev-git --module dev-psql
bash install.sh --dry-run --module produtividade --module multimidia
bash install.sh --dry-run --module app-chatgpt
bash install.sh --dry-run --module app-artcraft --module app-discord
bash install.sh --dry-run --module homelab --module hardware
bash install.sh --dry-run --module migracao --module cosmic
```

Em Ubuntu no WSL, use a simulação para conferir a seleção, as versões registradas localmente e as fontes previstas. O plano pode mostrar candidatos ainda pendentes de atualização dos índices. Em um Pop!_OS compatível, `bash install.sh` abre o menu para revisão, confirmação e autorização de APT via `sudo` quando houver pacotes pendentes.

Com ShellCheck e Bats disponíveis, execute os mesmos comandos configurados na CI.

```bash
shellcheck -x -a install.sh tests/fake-apt.bash tests/fake-apps.bash
bats tests
```

## Validação no Pop!_OS

1. Em uma VM x86_64 com Pop!_OS 26.04 e COSMIC, crie um snapshot limpo. Na sessão normal de usuário, rode `bash install.sh --dry-run --module desenvolvimento` e confira o plano.
2. Teste `bash install.sh --module dev-psql` em um snapshot sem PostgreSQL e confirme que o servidor continua ausente. Volte ao snapshot limpo e rode `bash install.sh --module desenvolvimento`. Revise o escopo antes de autorizar o APT. Docker e PostgreSQL podem iniciar serviços pelos scripts dos próprios pacotes.
3. Confira os pacotes e as versões no log. Use `dotnet --list-sdks`, `node --version`, `npm --version`, `python3 -m pip --version`, `docker compose version` e `psql --version`. Abra VS Code e DBeaver na sessão COSMIC. Rode `bash install.sh --resume` e confirme que o instalador reaproveita as ferramentas instaladas sem chamar `sudo`.
4. Volte a um snapshot com pacotes pendentes, interrompa a rede durante a execução e confira o log e o checkpoint. Com a rede restabelecida, rode `bash install.sh --dry-run --resume` e então `bash install.sh --resume`. Se o APT indicar um `dpkg` interrompido, siga a instrução de recuperação exibida antes de retomar.

A validação da instalação em VM e no Lenovo está pendente. Use o [roteiro dos aplicativos](docs/applications.md#validação-no-pop_os) e o [manual da estação](docs/workstation.md#validação-nativa) para conferir a sessão COSMIC, a AudioBox e a recuperação das configurações. Os testes do repositório simulam as mutações no WSL.

## Ambientes de validação

| Ambiente | Uso |
| --- | --- |
| Ubuntu no WSL | Desenvolvimento e testes dos scripts Bash com ShellCheck e Bats. |
| VM com Pop!_OS 26.04 LTS e COSMIC | Instalação completa, reexecução e retomada a partir de um snapshot limpo. |
| Lenovo IdeaPad | Instalação definitiva após a formatação e a aprovação da validação em VM. |

## Documentação

- [Requisitos e critérios de validação](docs/requirements.md)
- [Arquitetura do instalador e da TUI](docs/architecture.md)
- [Roadmap e estado da v0.5](docs/roadmap.md)
- [Catálogo, fontes e validação dos aplicativos](docs/applications.md)
- [HomeLab, hardware, migração e COSMIC](docs/workstation.md)
- [Checkpoints e retomada](docs/checkpoints.md)
- [Instruções para trabalhar no repositório](AGENTS.md)

## Licença

[MIT](LICENSE)
