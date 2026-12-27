# Dependências

O Dependabot abre um PR por mês com as atualizações da API, do aplicativo e do
GitHub Actions.

Em dezembro de 2026, `npm audit --omit=dev` ainda mostra 4 avisos. Todos vêm de
pacotes que o Prisma traz junto (`effect` e `mysql2`). O projeto não usa MySQL.
A correção que o npm sugere é passar para o Prisma 8, uma versão com mudanças grandes. Faça
isso em um PR próprio, com `npm test` e `npm run test:e2e` passando. Não use
`npm audit fix --force`.
