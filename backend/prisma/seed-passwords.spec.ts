import {
  LOCAL_PASSWORD,
  assertPasswordsFor,
  isLocalDatabase,
  readPasswords,
} from "./seed-passwords";

const codes = ["1A-DS", "2A-DS"];
const local = {
  NODE_ENV: "development",
  DATABASE_URL: "postgresql://u:s@localhost:5432/banco",
};
const remote = {
  NODE_ENV: "development",
  DATABASE_URL: "postgresql://u:s@banco.example.com/banco",
};

describe("senhas da carga inicial", () => {
  it("só trata como teste o banco da própria máquina, fora de produção", () => {
    expect(isLocalDatabase(local)).toBe(true);
    expect(isLocalDatabase(remote)).toBe(false);
    expect(isLocalDatabase({ ...local, NODE_ENV: "production" })).toBe(false);
  });

  it("aceita a senha padrão no banco de teste", () => {
    expect(readPasswords(local, codes)).toEqual({
      manager: LOCAL_PASSWORD,
      representatives: { "1A-DS": LOCAL_PASSWORD, "2A-DS": LOCAL_PASSWORD },
    });
  });

  it("fora do teste, pede a senha de cada conta que falta", () => {
    const passwords = readPasswords(
      { ...remote, REPRESENTATIVE_PASSWORDS: '{"1A-DS":"ficticia-sala-1"}' },
      codes,
    );
    expect(() =>
      assertPasswordsFor({ manager: true, classroomCodes: codes }, passwords),
    ).toThrow("MANAGER_PASSWORD e REPRESENTATIVE_PASSWORDS para 2A-DS");
    expect(() =>
      assertPasswordsFor({ manager: false, classroomCodes: [] }, passwords),
    ).not.toThrow();
  });

  it.each([LOCAL_PASSWORD, "Rango@qualquer1", "curta1", "semnumeroalgum"])(
    "fora do teste, recusa %s",
    (password) => {
      expect(() =>
        readPasswords({ ...remote, MANAGER_PASSWORD: password }, codes),
      ).toThrow("A senha de gestão");
    },
  );

  it("recusa a mesma senha em duas contas, turma errada e texto que não é JSON", () => {
    const rep = (value: string) => () =>
      readPasswords({ ...remote, REPRESENTATIVE_PASSWORDS: value }, codes);
    expect(rep('{"1A-DS":"ficticia-1234","2A-DS":"ficticia-1234"}')).toThrow(
      "senha diferente",
    );
    expect(rep('{"9Z":"ficticia-1234"}')).toThrow("Turmas desconhecidas: 9Z");
    expect(rep("ficticia-1234")).toThrow("precisa ser um JSON");
  });
});
