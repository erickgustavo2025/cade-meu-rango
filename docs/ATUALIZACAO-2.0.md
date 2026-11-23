# Atualização 2.0

## O que mudou

- 517 alunos reais importados em 12 turmas, usando somente matrícula, nome,
  nascimento e turma.
- Primeiro acesso por matrícula e data de nascimento; depois o aluno cadastra
  o próprio e-mail e uma senha.
- Seleção, pela gestão, de exatamente um líder e três integrantes da monitoria
  geral. Todos continuam sendo alunos e mantêm as funções da própria turma.
- Um acesso compartilhado de representante e vice para cada sala.
- Chamada por aluno com três estados claros: come, não come ou ausente.
- Painéis separados para aluno, representante, monitoria, liderança, cozinha e
  gestão, com permissões verificadas também na API.
- Relatório nominal da gestão e exportação em PDF ou XLSX.
- Nova identidade visual escura, laranja e creme, com as 12 artes das turmas.
- Upload de cardápio corrigido para JPG, PNG e WEBP de até 5 MB.
- Dependências Flutter compatíveis com SDK 36 e regeneração automática de
  wrapper Android antigo ou configurado à força para API 37.
- Rede Windows → WSL verificada automaticamente no `start`, com firewall
  Hyper-V no modo espelhado e `portproxy` no modo NAT.
- Calendário do primeiro acesso localizado em português do Brasil.

## Aplicar pelo WSL

Deixe `cade_meu_rango_fixed.zip` em `C:\Users\Erick\Downloads` e execute:

```bash
ZIP="$(find /mnt/c/Users/Erick/Downloads -maxdepth 1 -type f -name 'cade_meu_rango_fixed*.zip' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)"; unzip -p "$ZIP" cade_meu_rango/scripts/update-from-windows-downloads.sh | bash -s -- "$ZIP" "$HOME/projetos/cade_meu_rango"
```

O atualizador preserva o banco, `.env`, uploads e APKs, e não inicia o Docker.
Depois rode:

```bash
cd ~/projetos/cade_meu_rango
./rango.sh rebuild-api
./rango.sh build-apk lan
```

O primeiro comando aplica a migração, executa o seed idempotente e verifica o
encaminhamento do WSL. O segundo valida o Flutter e gera
`cade-meu-rango-lan.apk` na raiz do projeto.

## Acessos iniciais

- Gestão: `gestor` / `Rango@2026`.
- Representantes: veja `docs/ACESSOS-DEMONSTRACAO.md`.
- Alunos: matrícula + nascimento na tela **Primeiro acesso**.

As contas de aluno já cadastradas e a equipe de monitoria escolhida são
preservadas quando o seed roda novamente.
