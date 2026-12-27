import type { User } from "@prisma/client";
import { io, type Socket } from "socket.io-client";
import { openToday, startApi, type Api } from "./api";

const espera = (ms: number) =>
  new Promise((resolve) => setTimeout(resolve, ms));

describe("avisos ao vivo", () => {
  let api: Api;
  let sessao: string;
  let gestor: User;
  let reps: User[];
  let alunos: User[];
  const abertos: Socket[] = [];
  const recebidos = new Map<string, Array<Record<string, unknown>>>();

  async function conectar(nome: string, token: string): Promise<Socket> {
    const socket = io(`${api.url}/live`, {
      transports: ["websocket"],
      auth: { token },
      forceNew: true,
      reconnection: false,
    });
    abertos.push(socket);
    recebidos.set(nome, []);
    socket.on("session.updated", (aviso: Record<string, unknown>) =>
      recebidos.get(nome)!.push(aviso),
    );
    await new Promise<void>((resolve) => socket.once("connect", resolve));
    return socket;
  }

  beforeAll(async () => {
    api = await startApi();
    gestor = await api.prisma.user.findUniqueOrThrow({
      where: { enrollment: "gestor" },
    });
    reps = await api.prisma.user.findMany({
      where: { role: "REPRESENTANTE" },
      orderBy: { enrollment: "asc" },
    });
    alunos = await api.prisma.user.findMany({
      where: { role: "ALUNO" },
      orderBy: { enrollment: "asc" },
    });
    sessao = (await openToday(api, api.tokenOf(gestor))).id;
    await conectar("gestor", api.tokenOf(gestor));
    for (const rep of reps) await conectar(rep.id, api.tokenOf(rep));
    for (let i = 0; i < 47; i += 1) {
      await conectar(`aluno-${i}`, api.tokenOf(alunos[i % alunos.length]!));
    }
    await espera(800);
  });
  afterAll(async () => {
    for (const socket of abertos) socket.disconnect();
    await api.app.close();
  });
  beforeEach(() => {
    for (const lista of recebidos.values()) lista.length = 0;
  });
  const total = () =>
    [...recebidos.values()].reduce((soma, lista) => soma + lista.length, 0);

  it("10 respostas seguidas viram um aviso só, para quem precisa", async () => {
    const respondem = alunos.slice(0, 10);
    for (const aluno of respondem) {
      const reply = await api.call(
        "POST",
        `/sessions/${sessao}/intents/me`,
        api.tokenOf(aluno),
        { status: "VAI_COMER" },
      );
      expect(reply.status).toBe(201);
    }
    await espera(3_600);
    const salas = new Set(respondem.map((aluno) => aluno.classroomId));
    expect(recebidos.get("gestor")).toHaveLength(1);
    expect(recebidos.get("gestor")![0]).toMatchObject({ scope: "answers" });
    for (const rep of reps) {
      expect(recebidos.get(rep.id)).toHaveLength(
        salas.has(rep.classroomId) ? 1 : 0,
      );
    }
    // Antes eram 600 avisos para os mesmos 60 aparelhos.
    expect(total()).toBe(1 + salas.size);
  });

  it("mudança na fila chega em todos os 60, já com a fila nova", async () => {
    const reply = await api.call(
      "PATCH",
      `/sessions/${sessao}/settings`,
      api.tokenOf(gestor),
      { automaticRelease: true },
    );
    expect(reply.status).toBe(200);
    await espera(500);
    expect(total()).toBe(60);
    expect(recebidos.get("aluno-0")![0]).toMatchObject({
      scope: "session",
      session: { id: sessao, automaticRelease: true },
    });
    const { session } = recebidos.get("aluno-0")![0] as {
      session: { releases: unknown[] };
    };
    expect(session.releases).toHaveLength(12);
  });
});
