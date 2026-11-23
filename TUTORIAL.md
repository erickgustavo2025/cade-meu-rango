# Roteiro da apresentação

## Preparação (antes de sair de casa)

1. No Ubuntu/WSL, execute `./rango.sh rebuild-api` na primeira vez e `./rango.sh start` nas próximas.
2. Abra `http://localhost:3001/api/health` no notebook e confira `./rango.sh status`.
3. O `start`/`rebuild-api` detecta e configura a rede do WSL automaticamente, tanto em modo espelhado quanto NAT. Confirme a janela de administrador se ela aparecer e confira se notebook e celular estão na mesma rede.
4. Na rede, use a `API_BASE_URL` mostrada por `status`. No modo USB/ADB, use `http://127.0.0.1:3000/api` e o APK USB.
5. Entre uma vez com cada perfil e deixe as credenciais anotadas.
6. Leve os APKs LAN e USB e uma captura do cardápio também offline. Se a rede da escola isolar os aparelhos, use `./rango.sh usb` com o APK USB.

## Demonstração sugerida (9 minutos)

### 1. Problema e solução — 40 segundos

“Hoje os alunos correm para a fila porque ninguém sabe quando sua sala foi liberada. A gestão também precisa estimar refeições e presença manualmente. O app organiza esses dois lados sem exigir QR Code ou check-in individual.”

### 2. Aluno — 1 minuto

Escolha um aluno da base e faça o primeiro acesso com matrícula + nascimento. Cadastre um e-mail e uma senha.

- mostre o horário exato da sala e a ordem completa;
- marque “Vou comer”;
- abra a imagem do cardápio.

### 3. Representante — 1 minuto

Entre com `rep.2a-adm` / `Rango@2AADM`.

- marque um aluno como presente e vai comer, outro como presente e não vai comer e outro como ausente;
- destaque que o representante só vê alunos da própria sala;
- salve e mostre os totais de presentes, ausentes, refeições e pendentes.

### 4. Gestor — 2 minutos

Entre com `gestor`.

- arraste uma sala para alterar a ordem;
- escolha 1 líder e 3 monitores usando a busca de alunos;
- mostre que a contagem começa às 10:20 e as liberações às 12:00 por padrão, mas ambos os horários são configuráveis;
- ajuste um intervalo e salve;
- cadastre uma punição de hoje até uma data futura;
- mostre a sala indo automaticamente para o fim;
- abra os dados nominais por sala e gere a ata em PDF ou XLSX;
- explique que o rodízio avança somente ao encerrar um almoço real.

A ordem e os horários só podem ser editados antes do início. Se a sessão do seed já foi iniciada durante os testes, restaure os dados antes da apresentação ou use o dia seguinte.

### 5. Cozinha dentro da gestão — 1 minuto

- ainda no login `gestor`, abra a aba Cozinha;
- mostre quantos vão comer, quantos não vão, os presentes e os números por sala;
- inicie a sessão;
- escolha modo manual para demonstrar o cooldown.

### 6. Monitoria e liderança — 1 minuto

Entre com o e-mail e a senha de um aluno escolhido como monitor.

- mostre que esse perfil continua vendo sua própria sala e pode informar se vai almoçar como qualquer aluno;
- mostre a sala atual, a próxima e a contagem regressiva de cada sala;
- destaque que “Liberar esta sala” fica bloqueado até o cooldown zerar;
- depois, entre com o aluno escolhido como líder para mostrar a ordem e as punições extras.

Em outro celular com perfil de aluno, a sala recebe a liberação em tempo real.

### 7. Atualização e arquitetura — 1 minuto

- explique que a API registra a versão, URL e SHA-256;
- na abertura, uma versão antiga recebe popup, baixa o APK e abre o instalador Android;
- mostre PostgreSQL relacional, Prisma, TypeScript/NestJS e Docker;
- diga que a demonstração pode rodar no Termux sem root, mas a mesma imagem Docker vai para a VPS trocando apenas variáveis e HTTPS.

## Frases úteis para perguntas

- “Não há check-in porque ele acrescentaria atrito e produziria dados pouco confiáveis.”
- “A resposta do aluno é uma previsão; a chamada do representante é a confirmação de presença.”
- “Somente o gestor vê o quadro geral nominal; o representante vê só sua turma e a monitoria não vê nomes.”
- “O Android não permite instalação silenciosa: a confirmação final é uma proteção do aparelho.”
- “Para alertas com o app fechado, a próxima etapa é integrar FCM; ao vivo com o app aberto já está funcionando.”
