import { copyFileSync, createReadStream, mkdirSync } from 'node:fs';
import { basename, dirname, resolve } from 'node:path';
import { createHash } from 'node:crypto';
import { fileURLToPath } from 'node:url';

const [apkArgument, versionName, versionCodeArgument, apiBaseArgument, publicBaseArgument] =
  process.argv.slice(2);

if (!apkArgument || !versionName || !versionCodeArgument || !apiBaseArgument) {
  console.error(
    'Uso: node scripts/register-apk.mjs APK VERSAO CODIGO API_BASE [PUBLIC_BASE]',
  );
  process.exit(1);
}

const projectDirectory = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const source = resolve(apkArgument);
const safeVersion = versionName.replace(/[^A-Za-z0-9._-]/g, '-');
const filename = `cade-meu-rango-${safeVersion}.apk`;
const destinationDirectory = resolve(projectDirectory, 'backend', 'uploads', 'apks');
const destination = resolve(destinationDirectory, filename);
mkdirSync(destinationDirectory, { recursive: true });
copyFileSync(source, destination);

const hash = createHash('sha256');
for await (const chunk of createReadStream(destination)) hash.update(chunk);
const sha256 = hash.digest('hex');

const apiBase = apiBaseArgument.replace(/\/$/, '');
const publicBase = (publicBaseArgument ?? apiBase.replace(/\/api$/, '')).replace(/\/$/, '');
const enrollment = process.env.RANGO_MANAGER_USER ?? 'gestor';
const password = process.env.RANGO_MANAGER_PASSWORD;
if (!password) throw new Error('Defina RANGO_MANAGER_PASSWORD com a senha da gestão');

const loginResponse = await fetch(`${apiBase}/auth/login`, {
  method: 'POST',
  headers: { 'content-type': 'application/json' },
  body: JSON.stringify({ enrollment, password }),
});
if (!loginResponse.ok) {
  throw new Error(`Login do gestor falhou (${loginResponse.status})`);
}
const { accessToken } = await loginResponse.json();

const releaseResponse = await fetch(`${apiBase}/app-releases`, {
  method: 'POST',
  headers: {
    authorization: `Bearer ${accessToken}`,
    'content-type': 'application/json',
  },
  body: JSON.stringify({
    platform: 'ANDROID',
    versionCode: Number(versionCodeArgument),
    versionName,
    minimumSupportedVersion: Number(process.env.RANGO_MIN_VERSION ?? 1),
    downloadUrl: `${publicBase}/uploads/apks/${basename(destination)}`,
    sha256,
    releaseNotes: process.env.RANGO_RELEASE_NOTES ?? `Atualização ${versionName}`,
  }),
});
if (!releaseResponse.ok) {
  throw new Error(
    `Registro da versão falhou (${releaseResponse.status}): ${await releaseResponse.text()}`,
  );
}

console.log(`APK publicado: ${publicBase}/uploads/apks/${basename(destination)}`);
console.log(`SHA-256: ${sha256}`);
