# Como funciona

## O que cada perfil faz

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

## Regra de ordem

1. Só sessões encerradas fazem o rodízio avançar.
2. A primeira sala de uma sessão vai para o fim na sessão seguinte.
3. Punições valem de `startsOn` até `endsOn`, incluindo as duas datas.
4. Salas punidas são movidas automaticamente para o fim.
5. A ordem entre várias salas punidas é pseudoaleatória e fica estável durante aquele dia.
6. Alterações manuais do gestor valem para a sessão editada e não mudam a ordem-base.

Uma punição criada ou cancelada antes do início também recalcula imediatamente uma sessão já publicada.

## LGPD e limites do MVP

- Somente o gestor acessa o painel numérico da cozinha e o detalhamento nominal completo.
- O representante recebe nomes apenas da própria sala; monitoria e líder não recebem dados pessoais de alunos.
- Senhas nunca são gravadas em texto puro.
- Logs de auditoria registram ações administrativas sem armazenar senha ou JWT.
- O app guarda o JWT no armazenamento seguro do Android.
- A importação guarda somente nome, matrícula, data de nascimento e vínculo com sala. A data de nascimento serve apenas para validar o primeiro acesso e não é devolvida nas APIs comuns.
- Atualizações ao vivo funcionam enquanto o app está aberto. Notificação com o app fechado exige FCM/APNs e credenciais externas, deixadas para a próxima fase.
