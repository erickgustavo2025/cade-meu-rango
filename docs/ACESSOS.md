# Acessos

## No banco de teste

Na própria máquina, a carga inicial cria a gestão (`gestor`) e uma conta por
turma (`rep.` + código da turma, como `rep.1a-ds`). A senha de teste aparece no
fim da carga. Para escolher outra, preencha `DEMO_PASSWORD` no `.env` antes de
criar o banco.

Os alunos de teste são inventados e estão em
`backend/prisma/data/students.example.json`. No primeiro acesso, use a
matrícula e o nascimento de um deles.

## No banco da escola

Fora da própria máquina, a carga não aceita senha padrão. Defina no ambiente,
sem salvar em arquivo do projeto:

- `MANAGER_PASSWORD`: senha da gestão;
- `REPRESENTATIVE_PASSWORDS`: um JSON com a senha de cada turma, no formato
  `{"1A-DS":"...","1B-DS":"..."}`.

Cada senha precisa ter 10 caracteres ou mais, com letra e número, e ser
diferente das outras. A lista de alunos da escola vai em
`backend/prisma/data/students.json`, que o Git ignora.

Rodar a carga de novo não troca senha nem religa conta desligada.

Para trocar a senha de contas que já existem, use as mesmas variáveis com:

```bash
cd backend
npm run db:trocar-acessos
```

O comando mostra só o nome das contas alteradas. Quem já estava com o app
aberto continua conectado até a sessão vencer (8 horas por padrão).

## Alunos e monitoria

No primeiro acesso, o aluno informa matrícula e data de nascimento e cadastra
o próprio e-mail e uma senha. A gestão escolhe pelo aplicativo um líder e três
integrantes da monitoria.
