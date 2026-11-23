# Rodar no Windows

Este é o caminho recomendado para a apresentação. PostgreSQL e API ficam em
contêineres do Docker Desktop; o celular acessa a API pela rede local ou, como
contingência, por um encaminhamento USB do ADB.

## 1. Preparar o Windows

Instale o Docker Desktop, caso ainda não esteja instalado:

```powershell
winget install -e --id Docker.DockerDesktop
```

Reinicie o Windows se o instalador pedir e abra o Docker Desktop. Espere até
ele indicar que o mecanismo está rodando. Não é necessário instalar Node.js ou
PostgreSQL no Windows.

## 2. Primeira execução

Extraia o ZIP, abra o PowerShell dentro da pasta `cade_meu_rango` e execute:

```powershell
.\rango.cmd install
```

O comando cria uma configuração local com senhas aleatórias, constrói a API,
inicia o PostgreSQL, aplica as migrations, cria os dados de demonstração e
mostra dois endereços:

```text
Notebook: http://localhost:3000/api/health
Celular:  http://192.168.x.x:3000/api
```

Para liberar o acesso do celular, abra outro PowerShell **como Administrador**,
entre na pasta do projeto e execute uma vez:

```powershell
.\rango.cmd firewall
```

A regra aceita somente aparelhos da rede local. Ela pode ser removida depois
com `.\rango.cmd firewall-remove`.

## 3. Uso diário

```powershell
.\rango.cmd start
.\rango.cmd status
.\rango.cmd logs
.\rango.cmd restart
.\rango.cmd stop
.\rango.cmd doctor
```

`stop` preserva o banco. Para voltar ao estado inicial da demonstração:

```powershell
.\rango.cmd reset-demo
```

Esse último comando pede a palavra `APAGAR` e remove somente o volume local do
banco do projeto antes de executar o seed novamente.

## 4. Conectar o celular pela rede

O notebook e o celular precisam estar na mesma rede. O comando `status` mostra
a `API_BASE_URL` usada pelo app. Se o endereço escolhido estiver errado:

```powershell
.\rango.cmd doctor
.\rango.cmd configure 192.168.1.20
.\rango.cmd restart
```

Substitua o endereço pelo IPv4 do adaptador Wi-Fi mostrado no diagnóstico. Para
voltar à escolha automática, use `.\rango.cmd configure auto`.

Algumas redes escolares ativam isolamento entre dispositivos. Nesse caso, use
o **Hotspot Móvel do Windows**, conecte o celular nele e rode `restart`, ou use
o modo USB abaixo.

## 5. Contingência por USB

Com a depuração USB ativa e o celular autorizado no ADB:

```powershell
.\rango.cmd usb
```

O encaminhamento faz `http://127.0.0.1:3000` dentro do Android chegar à API do
notebook. O APK precisa ter sido compilado para esse endereço.

Se Flutter e Android Studio estiverem instalados, o próprio controlador gera os
dois tipos de APK:

```powershell
.\rango.cmd build-apk lan
.\rango.cmd build-apk usb
```

Na primeira compilação, o controlador recria o wrapper Android usando o formato
Gradle atual e preserva o manifesto do app. Isso também remove automaticamente
arquivos `settings.gradle` antigos que não são mais aceitos pelo Flutter.

Os arquivos finais ficam na raiz como `cade-meu-rango-lan.apk` e
`cade-meu-rango-usb.apk`. O APK USB funciona enquanto o encaminhamento ADB
estiver ativo; o APK LAN funciona sem cabo, usando o IP exibido pelo script.

Para demonstrar o atualizador, instale primeiro o APK `1.0.0+1` gerado por
`build-apk`. Com a API ligada, compile e publique uma versão mais nova:

```powershell
.\rango.cmd publish-apk 1.1.0 2 lan
```

Use `usb` no lugar de `lan` se estiver usando o encaminhamento ADB. Ao reabrir
o app antigo, ele consulta a versão publicada e mostra o popup de atualização.

## 6. Acessos iniciais

O gestor entra com `gestor` / `Rango@2026`. Cada turma tem um login
compartilhado de representante e vice; por exemplo, o 2º A ADM usa
`rep.2a-adm` / `Rango@2AADM`. A lista completa está em
[`ACESSOS-DEMONSTRACAO.md`](ACESSOS-DEMONSTRACAO.md).

Os alunos fazem o primeiro acesso com matrícula + data de nascimento e então
cadastram seu e-mail e senha. O gestor escolhe no aplicativo um líder e três
monitores entre os alunos importados.

O Docker usado aqui é o mesmo caminho de implantação preparado para a VPS. Na
VPS mudam as variáveis, o domínio e o HTTPS; o código da aplicação não precisa
ser refeito.
