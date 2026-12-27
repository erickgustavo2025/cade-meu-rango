# Atualizar pelo WSL

## Atualizar o projeto no WSL pelo Downloads do Windows

Com o novo `cade_meu_rango_fixed.zip` em `C:\Users\SEU-USUARIO\Downloads`, execute no Ubuntu:

```bash
ZIP="$(find /mnt/c/Users/SEU-USUARIO/Downloads -maxdepth 1 -type f -name 'cade_meu_rango_fixed*.zip' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)"; unzip -p "$ZIP" cade_meu_rango/scripts/update-from-windows-downloads.sh | bash -s -- "$ZIP" "$HOME/projetos/cade_meu_rango"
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
