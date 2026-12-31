# Cadê Meu Rango

[Português](README.md) · **English**

School lunch planning MVP. Students submit meal forecasts, class representatives record attendance and monitors release classes in real time. The app also supports weekly menu images, rotation and penalties with start and end dates.

## Roles and features

- Students confirm their student ID and date of birth at first access, register an email and password, and report their meal choice from the configured opening time (10:20 by default). They see the menu, queue position and release status.
- Each class shares a representative and deputy login. They mark each student as present and eating, present and skipping lunch, or absent. The shared login is excluded from totals.
- Monitors keep student features, track the cooldown and release the next class when the timer reaches zero.
- The manager selects one lead and three monitors. The lead can reorder classes and apply or cancel penalties.
- Managers control sessions, count opening, first release (12:00 by default), intervals (30 seconds by default), manual or automatic operation and PDF or XLSX reports.
- Only managers access the kitchen totals, named attendance details and JPG, PNG or WEBP menu uploads. The kitchen dashboard shows totals by class without names.
- Android updates check the version, prompt the user, download the APK and verify SHA-256 before opening the installer.
- JWT sessions, limited first-access tokens, bcrypt, DTO validation, role and class restrictions, rate limiting, Helmet and audit logs protect the API.

The representative records official attendance. A meal forecast never turns an absence into attendance.

## Stack

Flutter and Dart, Material 3 and Socket.IO. Node.js 24, TypeScript 5.9 and NestJS 11. PostgreSQL 17 and Prisma ORM 7. Run with Docker Compose, rootless Termux or a VPS.

## Windows quick start

Start Docker Desktop. In the project folder:

```powershell
.\rango.cmd install
```

The controller configures the environment, starts PostgreSQL and the API, checks health and displays the phone address. Use `.\rango.cmd start`, `status`, `logs`, `stop` and `doctor`. For network access, run once in an administrator PowerShell:

```powershell
.\rango.cmd firewall
```

USB/ADB and LAN or USB APK builds are also available. See [Windows setup](docs/WINDOWS.md).

## Linux and macOS

Use Docker Desktop or Docker Engine with Compose.

```bash
cp .env.example .env
docker compose up --build
```

The first run applies migrations and an idempotent seed. Check `http://localhost:3000/api/health`. The supplied seed includes 517 students in 12 classes, shared class logins and an empty daily session. It imports only name, registration number, birth date and class. Keep actual data private. See [demo access](docs/ACESSOS-DEMONSTRACAO.md).

## Update from Windows Downloads in WSL

With the update ZIP in Downloads, use the Ubuntu shell. Adapt the path to your account.

```bash
ZIP="$(find /mnt/c/Users/Erick/Downloads -maxdepth 1 -type f -name 'cade_meu_rango_fixed*.zip' -printf '%T@ %p\n' | sort -nr | head -n 1 | cut -d' ' -f2-)"; unzip -p "$ZIP" cade_meu_rango/scripts/update-from-windows-downloads.sh | bash -s -- "$ZIP" "$HOME/projetos/cade_meu_rango"
```

The updater preserves environment settings, uploads, Docker data, APKs and the local Android wrapper. It backs up replaced files in `.update-backups` and updates Flutter without restarting containers.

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

The `rango` shortcut lives in `~/.local/bin`. WSL detects mirrored or NAT networking, configures the corresponding rule and updates the API address to match Windows IPv4. First setup may require administrator approval.

## Termux without root

The installer runs PostgreSQL natively in Termux and uses Ubuntu through `proot-distro` for Node.js, Prisma and the API.

```bash
termux-setup-storage
cd ~/storage/downloads/cade_meu_rango
bash scripts/termux.sh install
```

After setup:

```bash
rango start
rango status
rango logs
rango stop
```

Check `http://127.0.0.1:3000/api/health` on the device. The project runs in private Termux storage to avoid dependency issues on `/sdcard`. See [Termux instructions](docs/TERMUX.md).

## Run the app

Install Flutter and Android Studio. Bootstrap the Android wrapper once:

```bash
./scripts/bootstrap-mobile.sh
```

On Windows PowerShell:

```powershell
.\scripts\bootstrap-mobile.ps1
```

Use `./scripts/bootstrap-mobile.sh` on WSL. It rebuilds the wrapper as needed and limits Gradle to 1.5 GB and two workers. Plugin versions target Android SDK 36.

Android emulator:

```bash
cd mobile
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:3000/api
```

Physical phone on the same Wi-Fi:

```bash
cd mobile
flutter run --dart-define=API_BASE_URL=http://IP_DO_COMPUTADOR:3000/api
```

For Termux on the same device use `http://127.0.0.1:3000/api`. For a laptop backend, use its IP and allow port 3000 on the local network.

## Queue rules

The rotation advances when at least one classroom was released for that lunch; pressing “Close” is not required. Days without lunch, holidays, and sessions with no released classroom do not advance the order. The first classroom moves to the end next time. Penalties apply from `startsOn` to `endsOn` inclusive and move classes to the end in a stable daily pseudorandom order. Manual edits apply only to the current session. Creating or cancelling a penalty before the start recalculates the published queue. Future published sessions are recalculated when the first classroom of an earlier lunch is released, so creating the whole week in advance does not freeze the same order for every day.

## APK updates

With the API running, generate and register an APK:

```bash
./scripts/build-and-publish-apk.sh 1.1.0 2 \
  http://192.168.0.10:3000/api \
  http://192.168.0.10:3000
```

Windows:

```powershell
.\rango.cmd publish-apk 1.1.0 2 lan
```

Replace `lan` with `usb` when forwarding through ADB. Optional settings include `RANGO_MANAGER_USER`, `RANGO_MANAGER_PASSWORD`, `RANGO_MIN_VERSION` and `RANGO_RELEASE_NOTES`.

Android requires confirmation. This updater is for internal distribution. For Google Play, remove `REQUEST_INSTALL_PACKAGES` and use store updates.

## Backend development without Docker

Use local PostgreSQL and create `backend/.env` from `backend/.env.example`.

```bash
cd backend
npm install
npx prisma migrate deploy
npm run db:seed
npm run start:dev
```

Checks:

```bash
npm run build
npm test
npx prisma validate
```

## VPS deployment

Configure `DATABASE_URL`, a random `JWT_SECRET`, an HTTPS `PUBLIC_BASE_URL` and restricted `CORS_ORIGINS`. Use persistent PostgreSQL with backups and a TLS reverse proxy. Remove demo seeding from production, sign APKs with a stable private release key and disable cleartext Android traffic.

## Privacy and MVP limits

Representatives see only their own class. Monitors receive no personal student data. Passwords are hashed and audit logs exclude passwords and JWTs. Android stores the JWT securely. Birth dates are used only for first access and excluded from regular API responses. Live updates require the open app. Background notifications need FCM or APNs.

See the [API reference](docs/API.md) and [demo walkthrough](TUTORIAL.md).

[Public Trello board](https://trello.com/b/Tn9uapOZ)
