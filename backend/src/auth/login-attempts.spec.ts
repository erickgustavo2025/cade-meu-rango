import { LoginAttempts } from "./login-attempts";

const erra = (attempts: LoginAttempts, key: string, vezes: number, now = 0) => {
  for (let i = 0; i < vezes; i += 1) attempts.fail(key, now);
};

describe("tentativas de login", () => {
  it("barra a conta depois de 10 senhas erradas e diz quanto falta", () => {
    const attempts = new LoginAttempts();
    erra(attempts, "a", 9);
    expect(() => attempts.assertAllowed("a", 1)).not.toThrow();
    attempts.fail("a", 1);
    expect(() => attempts.assertAllowed("a", 5 * 60_000)).toThrow("10 min");
  });

  it("não mistura contas", () => {
    const attempts = new LoginAttempts();
    erra(attempts, "a", 10);
    expect(() => attempts.assertAllowed("b", 1)).not.toThrow();
  });

  it("libera depois de 15 minutos e volta a contar do zero", () => {
    const attempts = new LoginAttempts();
    erra(attempts, "a", 10);
    const depois = 15 * 60_000;
    expect(() => attempts.assertAllowed("a", depois)).not.toThrow();
    attempts.fail("a", depois);
    expect(() => attempts.assertAllowed("a", depois)).not.toThrow();
  });

  it("senha certa zera a conta", () => {
    const attempts = new LoginAttempts();
    erra(attempts, "a", 9);
    attempts.succeed("a");
    erra(attempts, "a", 9);
    expect(() => attempts.assertAllowed("a", 1)).not.toThrow();
  });
});
