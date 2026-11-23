# Rodar no Termux sem Docker

Este modo executa a API e o PostgreSQL no próprio Android, sem root. PostgreSQL roda nativamente no Termux, enquanto Prisma, Node e a API rodam em um Ubuntu pelo `proot-distro`.

Essa separação evita o problema de propriedade de arquivos do PostgreSQL dentro do `proot`, que simula usuários mas não consegue fazer uma troca real entre `root` e `postgres`.

## Requisitos

- Android 64 bits;
- Termux atualizado;
- internet na primeira instalação;
- aproximadamente 2,5 GB livres;
- manter o Termux fora da otimização agressiva de bateria durante a apresentação.

O primeiro preparo é mais lento porque o `proot` traduz chamadas do Linux no Android e o `npm ci` manipula muitos arquivos.

## Instalação

Depois de extrair o ZIP, abra o Termux e dê acesso aos arquivos:

```bash
termux-setup-storage
cd ~/storage/downloads/cade_meu_rango
bash scripts/termux.sh install
```

Se o seu aplicativo de arquivos criou outro caminho, entre nele antes de executar o script. O instalador:

1. copia o projeto para `~/cade_meu_rango`, evitando as limitações do armazenamento compartilhado do Android;
2. instala um Ubuntu 24.04 exclusivo para o projeto;
3. instala PostgreSQL nativo no Termux e Node.js 24 no Ubuntu;
4. cria o banco, aplica as migrations e executa o seed;
5. compila e inicia a API;
6. cria o comando curto `rango`.

Não feche o Termux durante a primeira instalação. Dependendo do aparelho e da internet, ela pode levar vários minutos.

O instalador também executa uma atualização completa dos pacotes do Termux. Isso é necessário porque o Termux usa um modelo rolling release e não suporta manter ferramentas e bibliotecas em versões parcialmente atualizadas.

## Comandos do dia a dia

```bash
rango start
rango status
rango logs
rango restart
rango stop
rango doctor
```

`rango logs` fica acompanhando o servidor; use `Ctrl+C` apenas para sair dos logs. Isso não encerra a API.

O teste mais simples é abrir no navegador do próprio celular:

```text
http://127.0.0.1:3000/api/health
```

## Conectar o aplicativo

Se o APK e o servidor estiverem **no mesmo celular**, compile o app com:

```bash
flutter build apk --release \
  --dart-define=API_BASE_URL=http://127.0.0.1:3000/api
```

Nesse cenário, `127.0.0.1` aponta para o próprio aparelho e funciona porque o Ubuntu do `proot` compartilha a rede do Android.

Para usar o app em outro celular na mesma rede, execute `rango status`. Ele mostra o IP e a `API_BASE_URL` que deve ser usada na compilação do APK. Os dois aparelhos precisam estar no mesmo Wi-Fi.

## Se o Android matar o servidor

O instalador solicita um wake lock ao iniciar, mas alguns fabricantes ainda encerram o Termux para economizar bateria. Desative a otimização de bateria do Termux e, se o servidor cair, execute:

```bash
rango start
```

Para descobrir o motivo de uma falha:

```bash
rango logs
rango doctor
```

Se aparecer `bad interpreter` mencionando `python3.13` ou outra versão antiga, repare a atualização parcial e retome a instalação:

```bash
pkg upgrade -y
pkg reinstall -y python proot-distro
hash -r
proot-distro --version
bash scripts/termux.sh install
```

Se o `npm` mostrar `node ... | android | arm64`, falhar no pacote `bcrypt` ou
exibir `cannot find -llog`, o Ubuntu selecionou por engano o Node do Termux.
A versão atual do instalador corrige isso automaticamente. Para destravar uma
instalação iniciada com uma versão anterior do projeto, execute:

```bash
rango shell
export PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
hash -r
bash scripts/termux/guest-setup.sh
exit
rango start
rango status
```

Dentro do Ubuntu, `node -p 'process.platform'` deve responder `linux` e
`command -v node` deve apontar para `/usr/local/bin/node`.

## O que muda em relação ao Docker

Somente a forma de executar localmente. O código continua usando NestJS, TypeScript, Prisma e PostgreSQL. O `compose.yaml` permanece sendo o caminho recomendado no notebook e na futura VPS.

O `proot` não oferece isolamento real, systemd ou cgroups. Por isso a API é controlada pelos scripts do projeto e o PostgreSQL é executado diretamente pelo Termux, na porta local `55432`.
