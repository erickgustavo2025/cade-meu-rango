type Environment = Record<string, unknown>;

export function validateEnvironment(config: Environment): Environment {
  const required = ["DATABASE_URL", "JWT_SECRET"];
  const missing = required.filter((key) => !config[key]);
  if (missing.length > 0) {
    throw new Error(`Variáveis obrigatórias ausentes: ${missing.join(", ")}`);
  }

  const secret = String(config.JWT_SECRET);
  if (secret.length < 32) {
    throw new Error("JWT_SECRET precisa ter pelo menos 32 caracteres");
  }

  const port = Number(config.PORT ?? 3000);
  if (!Number.isInteger(port) || port < 1 || port > 65_535) {
    throw new Error("PORT precisa ser uma porta TCP válida");
  }

  // Quantos servidores ficam na frente da API (0 = ninguém). Um número maior
  // que o real deixaria o cliente inventar o próprio endereço.
  const hops = Number(config.TRUST_PROXY_HOPS ?? 0);
  if (!Number.isInteger(hops) || hops < 0 || hops > 5) {
    throw new Error("TRUST_PROXY_HOPS precisa ser um número de 0 a 5");
  }

  return { ...config, PORT: port, TRUST_PROXY_HOPS: hops };
}
