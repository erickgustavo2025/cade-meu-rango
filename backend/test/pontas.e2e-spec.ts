import type { User } from "@prisma/client";
import { existsSync, readdirSync } from "node:fs";
import { join } from "node:path";
import { io, type Socket } from "socket.io-client";
import { startApi, today, type Api } from "./api";

const PNG = Buffer.concat([
  Buffer.from([0x89, 0x50, 0x4e, 0x47, 0x0d, 0x0a, 0x1a, 0x0a]),
  Buffer.alloc(16),
]);

describe("detalhes da API", () => {
  let api: Api;
  let gestor: string;
  let aluno: User;

  beforeAll(async () => {
    api = await startApi();
    await api.prisma.weeklyMenu.deleteMany();
    gestor = api.tokenOf(
      await api.prisma.user.findUniqueOrThrow({
        where: { enrollment: "gestor" },
      }),
    );
    aluno = await api.prisma.user.findFirstOrThrow({
      where: { role: "ALUNO", active: true },
      orderBy: { enrollment: "desc" },
    });
  });
  afterAll(async () => {
    await api.prisma.user.update({
      where: { id: aluno.id },
      data: { active: true },
    });
    await api.app.close();
  });

  const cardapio = (status: string) => {
    const form = new FormData();
    form.set("weekStart", today());
    form.set("status", status);
    form.set("image", new Blob([PNG], { type: "image/png" }), "teste.png");
    return api.call("POST", "/menus", gestor, form);
  };
  const conectar = (token: string) =>
    new Promise<{ socket: Socket; ficou: boolean }>((resolve) => {
      const socket = io(`${api.url}/live`, {
        transports: ["websocket"],
        auth: { token },
        forceNew: true,
        reconnection: false,
      });
      socket.once("disconnect", () => resolve({ socket, ficou: false }));
      setTimeout(() => resolve({ socket, ficou: socket.connected }), 700);
    });

  it("cardápio em rascunho só aparece para a gestão", async () => {
    expect((await cardapio("RASCUNHO")).status).toBe(201);
    expect((await api.call("GET", "/menus/current")).body).toBeNull();
    const doAluno = await api.call("GET", "/menus", api.tokenOf(aluno));
    expect(doAluno.body).toHaveLength(0);
    expect((await api.call("GET", "/menus", gestor)).body).toHaveLength(1);
  });

  it("trocar a imagem do cardápio apaga a antiga", async () => {
    const pasta = join(api.uploads, "menus");
    const [antiga] = readdirSync(pasta);
    expect((await cardapio("PUBLICADO")).status).toBe(201);
    expect(existsSync(join(pasta, antiga!))).toBe(false);
    expect(readdirSync(pasta)).toHaveLength(1);
    const atual = await api.call("GET", "/menus/current");
    const imagem = await fetch(`${api.url}${atual.body.imageUrl}`);
    expect(imagem.status).toBe(200);
  });

  it("o acesso do primeiro cadastro não entra no canal ao vivo", async () => {
    const { socket, ficou } = await conectar(
      api.tokenOf(aluno, "ACCOUNT_SETUP"),
    );
    socket.disconnect();
    expect(ficou).toBe(false);
  });

  it("conta desativada sai do canal ao vivo na hora", async () => {
    const { socket, ficou } = await conectar(api.tokenOf(aluno));
    expect(ficou).toBe(true);
    const saiu = new Promise((resolve) => socket.once("disconnect", resolve));
    const reply = await api.call("PATCH", `/users/${aluno.id}`, gestor, {
      active: false,
    });
    expect(reply.status).toBe(200);
    await expect(saiu).resolves.toBe("io server disconnect");
    expect((await conectar(api.tokenOf(aluno))).ficou).toBe(false);
  });

  it.each([
    ["GET", "/sessions/codigo-errado", undefined],
    ["GET", "/sessions/00000000-0000-4000-8000-000000000000", undefined],
    ["PATCH", "/menus/codigo-errado", { note: "x" }],
    ["PATCH", "/users/codigo-errado", { name: "Nome Teste" }],
    ["PATCH", "/punishments/codigo-errado/cancel", {}],
  ])("%s %s responde não encontrado", async (method, path, body) => {
    expect((await api.call(method, path, gestor, body)).status).toBe(404);
  });
});
