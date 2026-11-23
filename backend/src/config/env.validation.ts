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

  return { ...config, PORT: port };
}
