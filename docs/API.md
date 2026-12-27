# API do MVP

Base local: `http://localhost:3000/api`. Exceto saúde, cardápio atual e consulta de versão, envie `Authorization: Bearer JWT`.

## Autenticação e cadastros

| Método | Rota | Acesso | Uso |
|---|---|---|---|
| POST | `/auth/login` | público | Entrar com matrícula, e-mail ou usuário e senha |
| POST | `/auth/first-access` | público | Validar matrícula + nascimento e emitir token de cadastro por 10 min |
| POST | `/auth/complete-registration` | público | Cadastrar e-mail/senha e entrar usando o token de primeiro acesso |
| GET | `/auth/me` | autenticado | Restaurar a sessão do app |
| GET | `/classrooms` | autenticado | Listar salas ativas |
| GET | `/users/students?classroomId=` | gestor/representante | Alunos permitidos para contagem |
| POST/PATCH | `/users` | gestor | Criar ou editar usuário |
| GET | `/users/monitoring-team` | gestor | Listar equipe atual e alunos candidatos |
| PATCH | `/users/monitoring-team` | gestor | Definir exatamente 1 líder e 3 monitores |

## Cardápio, previsão e presença

| Método | Rota | Acesso | Uso |
|---|---|---|---|
| GET | `/menus/current` | público | Cardápio da semana corrente |
| POST | `/menus` | gestor | Multipart com `image`, `weekStart`, `note`, `status` |
| POST | `/sessions/:id/intents/me` | aluno/monitor/líder | `VAI_COMER` ou `NAO_VAI_COMER` |
| GET | `/sessions/:id/attendance/classroom` | gestor/representante | Chamada nominal; representante recebe apenas sua sala |
| POST | `/sessions/:id/attendance/bulk` | gestor/representante | `PRESENTE_VAI_COMER`, `PRESENTE_NAO_VAI_COMER` ou `AUSENTE` |
| GET | `/sessions/:id/attendance/details` | gestor | Dados nominais de todas as salas |
| GET | `/sessions/:id/forecast` | gestor | Totais da cozinha, gerais e por sala |
| GET | `/sessions/:id/reports/attendance?format=pdf` | gestor | Gerar ata em `pdf` ou `xlsx` |

Alunos e integrantes da monitoria registram a própria previsão; o login compartilhado do representante registra a chamada da turma e não é contabilizado como aluno. Os registros só abrem no `countingOpensAt` definido pela gestão (10:20 por padrão), no fuso `SCHOOL_TIMEZONE`.

## Sessão e liberações

| Método | Rota | Acesso | Uso |
|---|---|---|---|
| GET | `/sessions/today` | autenticado | Sessão, ordem, horário e estado pessoal |
| POST | `/sessions` | gestor | Criar o almoço do dia e calcular rodízio |
| PATCH | `/sessions/:id/settings` | gestor | Abertura da contagem, primeira liberação, intervalo padrão e automático |
| PUT | `/sessions/:id/order` | gestor/líder | Ordem manual completa |
| PUT | `/sessions/:id/intervals` | gestor | Intervalo após cada sala |
| GET | `/sessions/:id/monitor` | gestor/monitor/líder | Fila, sala atual, próxima e cooldowns |
| POST | `/sessions/:id/start` | gestor | Iniciar ou retomar, nunca antes do horário configurado (12:00 por padrão) |
| POST | `/sessions/:id/pause` | gestor | Pausar automático |
| POST | `/sessions/:id/release-next` | gestor/monitor/líder | Gestor pode antecipar dentro da operação; monitor/líder aguardam cooldown zero |
| POST | `/sessions/:id/end` | gestor | Encerrar e avançar o próximo rodízio |

O namespace Socket.IO `/live` aceita o JWT em `auth.token`. O acesso temporário
do primeiro cadastro é recusado, e uma conta desativada é desconectada na hora.

| Evento | Quem recebe | O que traz |
|---|---|---|
| `session.updated` com `scope: "session"` | todos | a sessão completa, em `session` |
| `session.updated` com `scope: "answers"` | gestão e representante das turmas que mudaram | só o aviso; juntado a cada 3 segundos |
| `classroom.released` | todos | a sala liberada |

## Punições e atualização

| Método | Rota | Acesso | Uso |
|---|---|---|---|
| POST | `/punishments` | gestor/líder | Criar punição com período inclusivo |
| PATCH | `/punishments/:id/cancel` | gestor/líder | Cancelar sem apagar o histórico |
| GET | `/app-releases/check` | público | Comparar `platform` e `versionCode` |
| POST | `/app-releases` | gestor | Publicar URL, versão, SHA-256 e notas |

## Limite de acessos

- 10 senhas erradas na mesma conta em 15 minutos bloqueiam só aquela conta.
- Quem já entrou tem 180 pedidos por minuto, contados pela conta.
- Quem não entrou tem 1.500 pedidos por minuto por endereço, porque a escola
  inteira sai pela mesma rede.

`TRUST_PROXY_HOPS` diz quantos servidores ficam entre o aparelho e a API: 0 na
própria máquina, 1 com um Nginx ou Caddy na frente. Em hospedagem pronta,
confira na documentação dela. Um número maior que o real deixa o aparelho
inventar o próprio endereço. A contagem fica na memória, então vale para uma
API só e zera quando ela reinicia.

Erros usam os códigos HTTP adequados e retornam `message`. Todos os corpos JSON passam por whitelist e campos desconhecidos são rejeitados.
