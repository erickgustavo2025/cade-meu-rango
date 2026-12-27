# Atualização 2.0

## O que mudou

- Importação de alunos em 12 turmas, usando somente matrícula, nome,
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

Veja [`WSL.md`](WSL.md).

## Acessos iniciais

- Gestão e representantes: veja [`ACESSOS.md`](ACESSOS.md).
- Alunos: matrícula + nascimento na tela **Primeiro acesso**.

As contas de aluno já cadastradas e a equipe de monitoria escolhida são
preservadas quando o seed roda novamente.
