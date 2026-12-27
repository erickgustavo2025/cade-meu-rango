# Cadê Meu Rango

Aplicativo que organiza o almoço da escola: mostra a ordem das salas, conta
quem vai comer e avisa na hora em que cada turma é liberada.

Site: <https://cade-meu-rango.vercel.app>. O servidor é gratuito e dorme sem
uso, então a primeira abertura do dia pode levar cerca de um minuto.

| Início | Contagem da turma | Cozinha | Gestão |
|---|---|---|---|
| ![Ordem das salas no dia](docs/telas/inicio.webp) | ![Chamada feita por representante](docs/telas/contagem.webp) | ![Totais para a cozinha](docs/telas/cozinha.webp) | ![Horários e ordem das salas](docs/telas/gestao.webp) |

As telas usam alunos inventados.

## Rodar

Precisa só do Docker.

```bash
cp .env.example .env
docker compose up --build
```

Quando <http://localhost:3000/api/health> responder `ok`, a API está pronta, com
12 turmas e 36 alunos de teste. Os acessos estão em
[docs/ACESSOS.md](docs/ACESSOS.md).

O aplicativo precisa do Flutter:

```bash
cd mobile
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:3000/api
```

No Windows, `.\rango.cmd install` faz a parte da API. Veja
[docs/WINDOWS.md](docs/WINDOWS.md).

## Como é usado

- **Aluno:** diz se vai comer e vê a vez da própria sala.
- **Representante:** faz a chamada da turma.
- **Monitoria:** libera a próxima sala quando o tempo termina.
- **Gestão:** define horários, ordem, cardápio e punições, e vê os totais da cozinha.

As regras de ordem e de privacidade estão em
[docs/FUNCIONAMENTO.md](docs/FUNCIONAMENTO.md).

## Feito com

Flutter no aplicativo, NestJS e Prisma na API, PostgreSQL no banco e Socket.IO
nos avisos ao vivo.

## Testar

```bash
cd backend
npm ci
npx prisma generate
npm test

cd ../mobile
flutter test
```

`npm run test:e2e` roda um dia de almoço inteiro. Ele **apaga dados**, então use
um banco só de teste no `DATABASE_URL`. O GitHub roda tudo isso a cada envio.

## Mais guias

- [Rotas e avisos da API](docs/API.md)
- [Aplicativo e publicação do APK](docs/APP.md)
- [Atualizar pelo WSL](docs/WSL.md)
- [Rodar no Termux](docs/TERMUX.md)
- [Levar para uma VPS](docs/VPS.md)
- [Dependências](docs/DEPENDENCIAS.md)
- [Roteiro de apresentação](TUTORIAL.md)
