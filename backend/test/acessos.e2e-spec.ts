import type { User } from "@prisma/client";
import { hash } from "bcrypt";
import { startApi, type Api } from "./api";

// Todos os pedidos saem do mesmo endereço, como na rede da escola.
describe("limite de acessos na mesma rede", () => {
  let api: Api;
  let reps: User[];
  const senha = "senha-ficticia-1";

  beforeAll(async () => {
    api = await startApi();
    await api.prisma.user.updateMany({
      where: { role: "REPRESENTANTE" },
      data: { passwordHash: await hash(senha, 4), active: true },
    });
    reps = await api.prisma.user.findMany({ where: { role: "REPRESENTANTE" } });
  });
  afterAll(() => api.app.close());

  const entrar = (enrollment: string, password: string) =>
    api.call("POST", "/auth/login", undefined, {
      identifier: enrollment,
      password,
    });

  it("aguenta 540 aparelhos abrindo e 60 entrando juntos", async () => {
    const abertos = await Promise.all(
      Array.from({ length: 540 }, () => api.call("GET", "/health")),
    );
    expect(abertos.filter((reply) => reply.status !== 200)).toHaveLength(0);
    const entradas = await Promise.all(
      Array.from({ length: 60 }, (_, i) =>
        entrar(reps[i % reps.length]!.enrollment, senha),
      ),
    );
    expect(entradas.filter((reply) => reply.status !== 201)).toHaveLength(0);
  });

  it("barra só a conta que errou 10 senhas", async () => {
    const [alvo, outra] = reps;
    for (let i = 0; i < 10; i += 1) {
      expect((await entrar(alvo!.enrollment, "errada-123")).status).toBe(401);
    }
    const barrada = await entrar(alvo!.enrollment, senha);
    expect(barrada.status).toBe(429);
    expect(barrada.body.message).toContain("nesta conta");
    expect((await entrar(outra!.enrollment, senha)).status).toBe(201);
  });

  it("limita os pedidos de uma conta sem afetar a vizinha", async () => {
    const [, , primeira, segunda] = reps;
    const pedir = (user: User) =>
      api.call("GET", "/auth/me", api.tokenOf(user));
    const replies = [];
    for (let i = 0; i < 185; i += 1) replies.push(await pedir(primeira!));
    expect(replies.filter((reply) => reply.status === 200)).toHaveLength(180);
    expect(replies.at(-1)!.status).toBe(429);
    expect((await pedir(segunda!)).status).toBe(200);
  });
});
