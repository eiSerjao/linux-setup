# Instruções do repositório

O Linux Setup configura um Pop!_OS 26.04 LTS com COSMIC já instalado. Use o [roadmap](docs/roadmap.md) para confirmar o escopo da versão em que está trabalhando.

## Desenvolvimento

- Escreva os scripts em Bash. Mantenha `install.sh` como ponto de entrada e coloque as etapas de configuração em `modules/`, conforme a [arquitetura](docs/architecture.md).
- Use Gum para a TUI e mantenha as mesmas opções e confirmações no menu textual. Escreva a interface, os diagnósticos e a documentação em português do Brasil. Mantenha identificadores internos estáveis e independentes dos textos exibidos.
- Faça cada etapa detectar e verificar o estado desejado. Passe alterações pelo executor comum, respeite `--dry-run` e grave checkpoints apenas após verificar o resultado. Consulte o [contrato de retomada](docs/checkpoints.md).
- Use repositórios da distribuição ou fontes oficiais do fornecedor. Documente origem, versão e método de verificação para cada dependência. Oculte segredos dos logs e dos checkpoints.
- Use ShellCheck para análise estática, Bats para testes automatizados e GitHub Actions para executar essas verificações em alterações da branch principal e em pull requests.

## Validação

- Desenvolva no Ubuntu sob WSL e use comandos simulados e diretórios temporários nos testes automatizados.
- Valide a instalação completa numa VM Pop!_OS com COSMIC, incluindo reexecução e retomada. Reserve o Lenovo IdeaPad para a instalação definitiva após a formatação e a aprovação da validação em VM.
- Em mudanças exclusivamente documentais, revise os links, o escopo e a coerência dos contratos. Para mudanças nos scripts, rode `shellcheck -x -a install.sh tests/fake-apt.bash tests/fake-apps.bash` e `bats tests`.
