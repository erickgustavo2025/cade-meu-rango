import type { User } from "@prisma/client";
import { openToday, startApi, today, type Api } from "./api";

describe("um dia de almoço", () => {
  let api: Api;
  let gestor: string;
  let aluno: User;

  beforeAll(async () => {
    api = await startApi();
    const { prisma } = api;
    await prisma.classPunishment.deleteMany();
    gestor = api.tokenOf(
      await prisma.user.findUniqueOrThrow({ where: { enrollment: "gestor" } }),
    );
    aluno = await prisma.user.findFirstOrThrow({ where: { role: "ALUNO" } });
  });
  afterAll(() => api.app.close());

  it("cria, pune, libera uma sala por vez e encerra", async () => {
    const criada = await openToday(api, gestor);
    expect(criada.releases).toHaveLength(12);
    const ordem = [...criada.releases].sort(
      (a, b) => a.effectivePosition - b.effectivePosition,
    );
    const punida = ordem[0]!.classroomId;

    const punicao = await api.call("POST", "/punishments", gestor, {
      classroomId: punida,
      startsOn: today(),
      endsOn: today(),
      reason: "Teste automático",
    });
    expect(punicao.status).toBe(201);
    const depois = await api.call("GET", `/sessions/${criada.id}`, gestor);
    const daPunida = depois.body.releases.find(
      (item: { classroomId: string }) => item.classroomId === punida,
    );
    expect(daPunida.effectivePosition).toBe(12);

    const resposta = await api.call(
      "POST",
      `/sessions/${criada.id}/intents/me`,
      api.tokenOf(aluno),
      { status: "VAI_COMER" },
    );
    expect(resposta.status).toBe(201);
    const previsao = await api.call(
      "GET",
      `/sessions/${criada.id}/forecast`,
      gestor,
    );
    expect(previsao.body.totals.expectedMeals).toBe(1);

    expect(
      (await api.call("POST", `/sessions/${criada.id}/start`, gestor)).status,
    ).toBe(201);
    for (let vez = 1; vez < 12; vez += 1) {
      const liberada = await api.call(
        "POST",
        `/sessions/${criada.id}/release-next`,
        gestor,
      );
      expect(liberada.status).toBe(201);
    }
    const fila = await api.call("GET", `/sessions/${criada.id}`, gestor);
    const liberadas = fila.body.releases.filter(
      (item: { status: string }) => item.status === "LIBERADA",
    );
    expect(liberadas).toHaveLength(1);

    const fim = await api.call("POST", `/sessions/${criada.id}/end`, gestor);
    expect(fim.status).toBe(201);
    expect(
      (await api.call("GET", `/sessions/${criada.id}`, gestor)).body.status,
    ).toBe("ENCERRADA");
  });

  it("aluno não cria sessão nem vê a lista de contas", async () => {
    const token = api.tokenOf(aluno);
    expect((await api.call("GET", "/users", token)).status).toBe(403);
    expect((await api.call("POST", "/sessions", token, {})).status).toBe(403);
    expect((await api.call("GET", "/sessions/today")).status).toBe(401);
  });
});
