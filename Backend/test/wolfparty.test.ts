import { afterEach, beforeEach, describe, expect, it } from 'vitest';
import { WebSocket } from 'ws';
import { DEFAULT_ROOM_CONFIG } from '../src/config.js';
import { createLoboServer, type LoboServerInstance } from '../src/server.js';

let server: LoboServerInstance;
let base: string;
const abiertos: WebSocket[] = [];

beforeEach(async () => {
  server = createLoboServer({ port: 0, corsOrigin: '*', rooms: { ...DEFAULT_ROOM_CONFIG, season: null } });
  base = `localhost:${await server.listen(0)}`;
});

afterEach(async () => {
  for (const ws of abiertos.splice(0)) ws.terminate();
  await server.close();
});

/** Un jugador conectado al repetidor, con lo que le va llegando. */
async function conectar() {
  const ws = new WebSocket(`ws://${base}/wolf-party`);
  abiertos.push(ws);
  const textos: Record<string, unknown>[] = [];
  const binarios: Buffer[] = [];
  let cierre: number | null = null;
  ws.on('message', (d, esBinario) => {
    const b = d as Buffer;
    if (esBinario) binarios.push(b);
    else textos.push(JSON.parse(b.toString('utf8')) as Record<string, unknown>);
  });
  ws.on('close', (codigo) => {
    cierre = codigo;
  });
  await new Promise<void>((resolve, reject) => {
    ws.once('open', () => resolve());
    ws.once('error', reject);
  });
  return {
    ws,
    textos,
    binarios,
    cierre: () => cierre,
    mandar: (m: object) => ws.send(JSON.stringify(m)),
    paquete: (destino: number, cuerpo: string) => {
      const b = Buffer.alloc(4 + cuerpo.length);
      b.writeInt32LE(destino, 0);
      b.write(cuerpo, 4);
      ws.send(b);
    },
  };
}

async function hasta(cond: () => boolean, ms = 2000): Promise<void> {
  const fin = Date.now() + ms;
  while (!cond()) {
    if (Date.now() > fin) throw new Error('no ha pasado a tiempo');
    await new Promise((r) => setTimeout(r, 10));
  }
}

const de = (b: Buffer) => ({ id: b.readInt32LE(0), cuerpo: b.subarray(4).toString('utf8') });

describe('repetidor de Wolf Party', () => {
  it('crea una sala, la lista si es pública y deja entrar con el código', async () => {
    const a = await conectar();
    a.mandar({ t: 'crear', publica: true, nombre: 'Sala de Ana' });
    await hasta(() => a.textos.length > 0);
    expect(a.textos[0]).toMatchObject({ t: 'creada', id: 1 });
    const codigo = a.textos[0]!.codigo as string;
    expect(codigo).toMatch(/^[A-Z2-9]{6}$/);

    const lista = (await (await fetch(`http://${base}/wolf-party/salas`)).json()) as { salas: { codigo: string }[] };
    expect(lista.salas.map((s) => s.codigo)).toEqual([codigo]);

    const b = await conectar();
    b.mandar({ t: 'unirse', codigo: codigo.toLowerCase().slice(0, 3) + '-' + codigo.slice(3) });
    await hasta(() => b.textos.length > 0 && a.textos.length > 1);
    expect(b.textos[0]).toMatchObject({ t: 'unido', codigo });
    const idB = b.textos[0]!.id as number;
    expect(idB).toBeGreaterThan(1);
    expect(a.textos[1]).toEqual({ t: 'entra', id: idB });
  });

  it('las privadas no salen en la lista', async () => {
    const a = await conectar();
    a.mandar({ t: 'crear', publica: false, nombre: '' });
    await hasta(() => a.textos.length > 0);
    const lista = (await (await fetch(`http://${base}/wolf-party/salas`)).json()) as { salas: unknown[] };
    expect(lista.salas).toEqual([]);
  });

  it('reenvía los paquetes: los demás solo al anfitrión; el anfitrión a uno, a todos o a todos menos uno', async () => {
    const a = await conectar();
    a.mandar({ t: 'crear', publica: true, nombre: 'x' });
    await hasta(() => a.textos.length > 0);
    const codigo = a.textos[0]!.codigo as string;
    const b = await conectar();
    const c = await conectar();
    b.mandar({ t: 'unirse', codigo });
    c.mandar({ t: 'unirse', codigo });
    await hasta(() => b.textos.length > 0 && c.textos.length > 0);
    const idB = b.textos[0]!.id as number;
    const idC = c.textos[0]!.id as number;

    b.paquete(idC, 'hola');           // aunque diga otro destino, va al anfitrión
    await hasta(() => a.binarios.length === 1);
    expect(de(a.binarios[0]!)).toEqual({ id: idB, cuerpo: 'hola' });
    expect(c.binarios).toEqual([]);

    a.paquete(idC, 'solo C');
    a.paquete(0, 'todos');
    a.paquete(-idB, 'menos B');
    await hasta(() => c.binarios.length === 3 && b.binarios.length === 1);
    expect(c.binarios.map(de)).toEqual([
      { id: 1, cuerpo: 'solo C' },
      { id: 1, cuerpo: 'todos' },
      { id: 1, cuerpo: 'menos B' },
    ]);
    expect(b.binarios.map(de)).toEqual([{ id: 1, cuerpo: 'todos' }]);
  });

  it('avisa al anfitrión de quien se va, echa a quien diga y cierra la sala si se va él', async () => {
    const a = await conectar();
    a.mandar({ t: 'crear', publica: true, nombre: 'x' });
    await hasta(() => a.textos.length > 0);
    const codigo = a.textos[0]!.codigo as string;
    const b = await conectar();
    const c = await conectar();
    b.mandar({ t: 'unirse', codigo });
    c.mandar({ t: 'unirse', codigo });
    await hasta(() => b.textos.length > 0 && c.textos.length > 0);
    const idB = b.textos[0]!.id as number;

    b.ws.close();
    await hasta(() => a.textos.some((m) => m.t === 'sale'));
    expect(a.textos.find((m) => m.t === 'sale')).toEqual({ t: 'sale', id: idB });

    const d = await conectar();
    d.mandar({ t: 'unirse', codigo });
    await hasta(() => d.textos.length > 0);
    a.mandar({ t: 'echar', id: d.textos[0]!.id });
    await hasta(() => d.cierre() !== null);
    expect(d.cierre()).toBe(4004);

    a.ws.close();
    await hasta(() => c.cierre() !== null);
    expect(c.cierre()).toBe(4000);
    expect(server.wolfParty.salas.size).toBe(0);
  });

  it('con un código que no existe da error', async () => {
    const b = await conectar();
    b.mandar({ t: 'unirse', codigo: 'ZZZZZZ' });
    await hasta(() => b.cierre() !== null);
    expect(b.textos[0]).toMatchObject({ t: 'error' });
  });

  it('Socket.IO sigue funcionando a la vez', async () => {
    const r = await fetch(`http://${base}/health`);
    expect(r.status).toBe(200);
  });
});
