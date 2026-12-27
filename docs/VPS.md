# Levar para uma VPS

O código não precisa mudar. Na VPS:

1. configure `DATABASE_URL`, uma `JWT_SECRET` aleatória e `PUBLIC_BASE_URL` com domínio HTTPS;
2. troque `CORS_ORIGINS=*` pelo domínio permitido;
3. use PostgreSQL com backup e volume persistente;
4. coloque Nginx ou Caddy na frente da porta 3000 e habilite TLS;
5. remova `prisma db seed` do comando de produção para não manter contas de demonstração;
6. assine o APK com uma chave de release estável e guarde-a fora do repositório;
7. desative tráfego HTTP claro no manifesto Android quando o HTTPS estiver pronto.
