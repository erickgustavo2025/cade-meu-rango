# Cadê Meu Rango

**Português** · [English](README.en.md)

MVP para organizar a merenda escolar sem QR Code ou check-in individual. O sistema reúne previsão de refeições, chamada feita pelo representante, cardápio semanal por imagem, rodízio de salas, punições com período e liberação ao vivo.

## O que já está implementado

- Aluno: no primeiro acesso confirma matrícula e nascimento, cadastra e-mail/senha e, a partir do horário configurado (10:20 por padrão), informa se vai comer, vê o cardápio, a posição e a liberação da própria sala.
- Representante e vice: cada turma recebe um login compartilhado. A partir do mesmo horário, marca cada aluno como presente e vai comer, presente e não vai comer ou ausente; só enxerga a própria turma e a conta compartilhada não entra nos totais.
- Monitoria geral: é aluno vinculado à própria sala, mantém todas as funções de aluno e também acompanha o cooldown e libera a próxima sala quando o cronômetro chega a zero.
- Líder da monitoria: também é aluno; o gestor escolhe no app exatamente um líder e três monitores. O líder ganha monitoria, reorganização de salas e aplicação ou cancelamento de punições.
- Gestor: não pertence a sala; cria e controla a sessão, define abertura da contagem (10:20 por padrão), primeira liberação (12:00 por padrão), intervalos (30 s por padrão), modo manual/automático, vê dados nominais e gera atas em PDF ou XLSX.
- Cozinha: painel numérico exclusivo do gestor, com totais gerais e por sala, sem expor nomes.
- Cardápio: upload de imagem JPG, PNG ou WEBP exclusivo do gestor.
- Atualização Android: consulta de versão, popup, download do APK, validação SHA-256 e abertura do instalador oficial.
- Segurança básica: JWT, token curto e limitado para primeiro acesso, bcrypt, validação de DTOs, papéis, escopo do representante, rate limit, Helmet e auditoria.

A presença não é um check-in do aluno: ela é uma chamada oficial feita pelo representante da turma. A declaração do aluno continua sendo apenas uma previsão e não transforma falta em presença.

## Stack

| Camada | Tecnologia |
|---|---|
| App | Flutter/Dart, Material 3, Socket.IO |
| API | Node.js 24, TypeScript 5.9, NestJS 11 |
| Dados | PostgreSQL 17, Prisma ORM 7 |
| Execução | Docker Compose, Termux sem root ou imagem pronta para VPS |

## Início rápido no Windows

Instale e abra o Docker Desktop. Depois, dentro da pasta do projeto:

```powershell
.\rango.cmd install
```

O controlador configura o ambiente, sobe PostgreSQL e API, verifica a saúde e
mostra o endereço que o celular deve usar. Os comandos seguintes são
`.\rango.cmd start`, `status`, `logs`, `stop` e `doctor`.

Para o celular acessar pela rede, rode uma vez em um PowerShell como
Administrador:

```powershell
.\rango.cmd firewall
```

Também há modo de contingência por USB/ADB e geração de APK para rede ou USB.
Veja o passo a passo em [docs/WINDOWS.md](docs/WINDOWS.md).

## Início rápido com Docker no Linux/macOS

Pré-requisito: Docker Desktop ou Docker Engine com Compose.

```bash
cp .env.example .env
docker compose up --build
```

A primeira subida executa a migração e um seed idempotente. Teste a API em `http://localhost:3000/api/health`.

O seed inclui os **517 alunos fornecidos**, distribuídos em 12 turmas, os 12 logins compartilhados de representante/vice e uma sessão vazia para o dia. Ele importa apenas nome, matrícula, nascimento e turma; não leva para o projeto senhas, saldos, inventário ou cargos do sistema de origem. Veja todos os acessos iniciais em [docs/ACESSOS-DEMONSTRACAO.md](docs/ACESSOS-DEMONSTRACAO.md).

## Atualizar o projeto no WSL pelo Downloads do Windows

Com o novo `cade_meu_rango_fixed.zip` em `C:\Users\Erick\Downloads`, execute no Ubuntu:

```bash
ZIP="$(find /mnt/c/Users/Erick/Downloads -maxdepth 1 -type f -name 'cade_meu_rango_fixed*.zip' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)"; unzip -p "$ZIP" cade_meu_rango/scripts/update-from-windows-downloads.sh | bash -s -- "$ZIP" "$HOME/projetos/cade_meu_rango"
```

O atualizador preserva `.env`, uploads, banco Docker, APKs gerados e o wrapper Android local. Se esse wrapper ainda usar Gradle 8, o bootstrap o regenera com o template do Flutter instalado para aceitar as SDKs atuais. Ele guarda os arquivos substituídos em `.update-backups` e atualiza o Flutter, mas **não inicia nem recria os contêineres automaticamente**.

Depois da atualização, use o controlador do projeto:

```bash
cd ~/projetos/cade_meu_rango
./rango.sh rebuild-api       # recompila e inicia a API atualizada
./rango.sh start             # inicia sem recompilar
./rango.sh stop              # para sem apagar banco ou uploads
./rango.sh restart           # reinicia os contêineres atuais
./rango.sh status            # mostra saúde, portas e endereços
./rango.sh logs              # acompanha os logs
./rango.sh doctor            # verifica Docker, Flutter e rede
./rango.sh forward           # repara automaticamente a rede Windows/WSL
./rango.sh build-apk lan     # gera o APK para o Wi-Fi
./rango.sh build-apk usb     # gera o APK para ADB reverse
```

O atualizador também cria o atalho `rango` em `~/.local/bin`. Se esse diretório estiver no `PATH`, `rango start` e os demais comandos funcionam de qualquer pasta. O APK pronto fica na raiz do projeto como `cade-meu-rango-lan.apk` ou `cade-meu-rango-usb.apk`.

No WSL, `start`, `restart` e `rebuild-api` detectam automaticamente o tipo de
rede. No modo espelhado, o script mantém uma regra específica no firewall
Hyper-V; no modo NAT, recria o `portproxy` quando o IP interno muda. O Windows
pode pedir confirmação de administrador na primeira configuração, mas não é
preciso lembrar comandos de `netsh`. O endereço público da API no `.env` também
acompanha automaticamente o IPv4 atual do Windows.

O seletor de data do primeiro acesso usa o idioma e o formato brasileiros.

## Início rápido no Termux (sem root)

O backend também pode rodar inteiramente no Android. O instalador executa PostgreSQL nativamente no Termux e usa Ubuntu pelo `proot-distro` para Node.js, Prisma e a API:

```bash
termux-setup-storage
cd ~/storage/downloads/cade_meu_rango
bash scripts/termux.sh install
```

Depois da primeira instalação:

```bash
rango start
rango status
rango logs
rango stop
```

No próprio celular, teste `http://127.0.0.1:3000/api/health`. O projeto é copiado para o armazenamento privado do Termux porque `node_modules` não funciona de forma confiável diretamente em `/sdcard`.

Veja o passo a passo e as soluções de erro em [docs/TERMUX.md](docs/TERMUX.md).

## Rodar o app

Instale Flutter e o Android Studio. Como o ZIP original não continha todo o wrapper Android, execute uma vez:

```bash
./scripts/bootstrap-mobile.sh
```

No Windows PowerShell:

```powershell
.\scripts\bootstrap-mobile.ps1
```

No WSL/Ubuntu, use `./scripts/bootstrap-mobile.sh`. O bootstrap recria o wrapper Android moderno quando necessário e limita o Gradle a 1,5 GB com dois workers, evitando o encerramento por falta de memória (`exit code 143`) em máquinas com 8 GB de RAM. As versões dos plugins foram fixadas para funcionar com o Android SDK 36 já instalado, sem forçar a API 37.

Emulador Android:

```bash
cd mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
```

Celular físico na mesma rede Wi-Fi:

```bash
cd mobile
flutter run --dart-define=API_BASE_URL=http://IP_DO_COMPUTADOR:3000/api
```

Se API e APK estiverem no mesmo Android pelo modo Termux, use `http://127.0.0.1:3000/api`. Se a API estiver no notebook, use o IP do notebook e libere a porta 3000 no firewall da máquina da apresentação.

## Regra de ordem

1. O rodízio avança quando ao menos uma sala foi liberada naquele almoço; tocar em “Encerrar” não é necessário. Dias sem almoço, feriados e sessões sem nenhuma liberação não avançam a ordem.
2. A primeira sala de uma sessão vai para o fim na sessão seguinte.
3. Punições valem de `startsOn` até `endsOn`, incluindo as duas datas.
4. Salas punidas são movidas automaticamente para o fim.
5. A ordem entre várias salas punidas é pseudoaleatória e fica estável durante aquele dia.
6. Alterações manuais do gestor valem para a sessão editada e não mudam a ordem-base.

Uma punição criada ou cancelada antes do início também recalcula imediatamente uma sessão já publicada.
Sessões publicadas para datas futuras são recalculadas quando a primeira sala de um almoço anterior é liberada, então criar a semana inteira antes do serviço não congela a mesma ordem em todos os dias.

## Gerar e publicar uma atualização

Com a API no ar, o script gera o APK, copia-o para os uploads e registra a nova versão:

```bash
./scripts/build-and-publish-apk.sh 1.1.0 2 \
  http://192.168.0.10:3000/api \
  http://192.168.0.10:3000
```

No Windows, o controlador já usa o IP configurado e publica com:

```powershell
.\rango.cmd publish-apk 1.1.0 2 lan
```

Troque `lan` por `usb` quando estiver usando o encaminhamento ADB.

Variáveis opcionais:

- `RANGO_MANAGER_USER` e `RANGO_MANAGER_PASSWORD` para autenticar a publicação;
- `RANGO_MIN_VERSION` para tornar a atualização obrigatória abaixo de uma versão;
- `RANGO_RELEASE_NOTES` para o texto do popup.

O Android sempre exige confirmação humana para instalar um APK e pode pedir “Permitir desta fonte”. Um app comum não pode instalar silenciosamente, por segurança do sistema operacional.

Esse atualizador é destinado à distribuição interna/sideload da escola. Se o app for publicado na Google Play, remova `REQUEST_INSTALL_PACKAGES` e use o mecanismo de atualização da própria loja, pois a política da Play restringe autoatualização por APK.

## Desenvolvimento do backend sem Docker

Use PostgreSQL local e crie `backend/.env` a partir de `backend/.env.example`.

```bash
cd backend
npm install
npx prisma migrate deploy
npm run db:seed
npm run start:dev
```

Verificações disponíveis:

```bash
npm run build
npm test
npx prisma validate
```

## Levar para uma VPS

O código não precisa mudar. Na VPS:

1. configure `DATABASE_URL`, uma `JWT_SECRET` aleatória e `PUBLIC_BASE_URL` com domínio HTTPS;
2. troque `CORS_ORIGINS=*` pelo domínio permitido;
3. use PostgreSQL com backup e volume persistente;
4. coloque Nginx ou Caddy na frente da porta 3000 e habilite TLS;
5. remova `prisma db seed` do comando de produção para não manter contas de demonstração;
6. assine o APK com uma chave de release estável e guarde-a fora do repositório;
7. desative tráfego HTTP claro no manifesto Android quando o HTTPS estiver pronto.

## LGPD e limites do MVP

- Somente o gestor acessa o painel numérico da cozinha e o detalhamento nominal completo.
- O representante recebe nomes apenas da própria sala; monitoria e líder não recebem dados pessoais de alunos.
- Senhas nunca são gravadas em texto puro.
- Logs de auditoria registram ações administrativas sem armazenar senha ou JWT.
- O app guarda o JWT no armazenamento seguro do Android.
- A importação guarda somente nome, matrícula, data de nascimento e vínculo com sala. A data de nascimento serve apenas para validar o primeiro acesso e não é devolvida nas APIs comuns.
- Atualizações ao vivo funcionam enquanto o app está aberto. Notificação com o app fechado exige FCM/APNs e credenciais externas, deixadas para a próxima fase.

Consulte [docs/API.md](docs/API.md) para as rotas e [TUTORIAL.md](TUTORIAL.md) para o roteiro da apresentação.

[Trello público](https://trello.com/b/Tn9uapOZ)
