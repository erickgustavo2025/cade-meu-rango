# Aplicativo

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
