/**
 * Repetidor de Wolf Party (el juego de Godot) para jugar por internet.
 *
 * El juego usa la red de alto nivel de Godot: el anfitrión es el servidor de la partida (peer 1) y decide todo; los demás
 * solo hablan con él. Por internet nadie tiene que abrir puertos: todos se conectan aquí por WebSocket (`/wolf-party`) y
 * esto reenvía los paquetes, sin mirar lo que llevan.
 *
 * Mensajes de texto (JSON) para lo de las salas:
 *  - `{"t":"crear","publica":bool,"nombre":str}`  → `{"t":"creada","codigo":str,"id":1}` (el que crea es el anfitrión)
 *  - `{"t":"unirse","codigo":str}`                → `{"t":"unido","id":n,"codigo":str}` o `{"t":"error","texto":str}`
 *  - anfitrión: `{"t":"estado","jugadores":n,"en_partida":bool,"nombre":str}` (para la lista), `{"t":"echar","id":n}`
 *  - al anfitrión: `{"t":"entra","id":n}` y `{"t":"sale","id":n}`
 * Mensajes binarios, los del juego: 4 bytes (int32 little endian) y el paquete. Del anfitrión aquí, los 4 bytes dicen a
 * quién va (n: a ese; 0: a todos; -n: a todos menos a n); de aquí a cada uno, quién lo manda. Los demás solo pueden
 * mandar al anfitrión. Si el anfitrión se va, la sala se cierra (código 4000).
 *
 * `GET /wolf-party/salas` da las salas públicas.
 */
import type { IncomingMessage, Server as HttpServer, ServerResponse } from 'node:http';
import type { Duplex } from 'node:stream';
import { WebSocketServer, type WebSocket, type RawData } from 'ws';

export const RUTA = '/wolf-party';
const LETRAS = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
const LARGO_CODIGO = 6;

export interface RelayConfig {
  maxSalas: number;
  maxJugadores: number;
  /** Bytes como mucho de un paquete del juego. */
  maxPaquete: number;
  /** ms para mandar "crear" o "unirse" tras conectarse. */
  presentarseMs: number;
  /** ms entre pings (para que no se corte una conexión parada y saber si el otro sigue). */
  pingMs: number;
}

export const DEFAULT_RELAY_CONFIG: RelayConfig = {
  maxSalas: 200,
  maxJugadores: 20,
  maxPaquete: 256 * 1024,
  presentarseMs: 15_000,
  pingMs: 20_000,
};

interface Sala {
  codigo: string;
  publica: boolean;
  nombre: string;
  anfitrion: WebSocket;
  jugadores: Map<number, WebSocket>;  // sin el anfitrión
  enPartida: boolean;
  /** Los que dice el anfitrión que hay en la sala (él incluido). */
  enSala: number;
}

interface Conexion {
  sala?: Sala;
  id: number;
  vivo: boolean;
}

export interface SalaPublica {
  codigo: string;
  nombre: string;
  jugadores: number;
  max: number;
  en_partida: boolean;
}

export function crearRepetidor(config: RelayConfig = DEFAULT_RELAY_CONFIG) {
  const salas = new Map<string, Sala>();
  const conexiones = new Map<WebSocket, Conexion>();
  const wss = new WebSocketServer({ noServer: true, maxPayload: config.maxPaquete + 4 });

  const ping = setInterval(() => {
    for (const [ws, c] of conexiones) {
      if (!c.vivo) {
        ws.terminate();
        continue;
      }
      c.vivo = false;
      ws.ping();
    }
  }, config.pingMs);
  ping.unref();

  function codigoNuevo(): string {
    for (;;) {
      let c = '';
      for (let i = 0; i < LARGO_CODIGO; i++) c += LETRAS[Math.floor(Math.random() * LETRAS.length)];
      if (!salas.has(c)) return c;
    }
  }

  function idNuevo(sala: Sala): number {
    for (;;) {
      const id = 2 + Math.floor(Math.random() * 0x7ffffffd);
      if (!sala.jugadores.has(id)) return id;
    }
  }

  function mandar(ws: WebSocket, datos: object): void {
    if (ws.readyState === ws.OPEN) ws.send(JSON.stringify(datos));
  }

  function conCabecera(id: number, cuerpo: Buffer): Buffer {
    const b = Buffer.allocUnsafe(4 + cuerpo.length);
    b.writeInt32LE(id, 0);
    cuerpo.copy(b, 4);
    return b;
  }

  function limpiarCodigo(c: unknown): string {
    return typeof c === 'string' ? c.trim().toUpperCase().replace(/[\s-]/g, '').slice(0, LARGO_CODIGO) : '';
  }

  function texto(ws: WebSocket, c: Conexion, crudo: string): void {
    let m: Record<string, unknown>;
    try {
      m = JSON.parse(crudo) as Record<string, unknown>;
    } catch {
      return;
    }
    if (typeof m !== 'object' || m === null) return;
    const sala = c.sala;
    if (!sala) {
      if (m.t === 'crear') {
        if (salas.size >= config.maxSalas) {
          mandar(ws, { t: 'error', texto: 'El servidor está lleno de partidas. Prueba en un rato.' });
          ws.close(4001, 'lleno');
          return;
        }
        const nueva: Sala = {
          codigo: codigoNuevo(),
          publica: m.publica !== false,
          nombre: String(m.nombre ?? '').slice(0, 40),
          anfitrion: ws,
          jugadores: new Map(),
          enPartida: false,
          enSala: 1,
        };
        salas.set(nueva.codigo, nueva);
        c.sala = nueva;
        c.id = 1;
        mandar(ws, { t: 'creada', codigo: nueva.codigo, id: 1 });
      } else if (m.t === 'unirse') {
        const s = salas.get(limpiarCodigo(m.codigo));
        if (!s) {
          mandar(ws, { t: 'error', texto: 'No hay ninguna partida con ese código.' });
          ws.close(4002, 'no existe');
          return;
        }
        if (s.jugadores.size + 1 >= config.maxJugadores) {
          mandar(ws, { t: 'error', texto: 'La partida está llena.' });
          ws.close(4003, 'llena');
          return;
        }
        c.sala = s;
        c.id = idNuevo(s);
        s.jugadores.set(c.id, ws);
        mandar(ws, { t: 'unido', id: c.id, codigo: s.codigo });
        mandar(s.anfitrion, { t: 'entra', id: c.id });
      }
      return;
    }
    if (ws !== sala.anfitrion) return;   // lo demás solo lo manda el anfitrión
    if (m.t === 'estado') {
      if (typeof m.jugadores === 'number') sala.enSala = Math.max(1, Math.min(config.maxJugadores, m.jugadores));
      if (typeof m.en_partida === 'boolean') sala.enPartida = m.en_partida;
      if (typeof m.nombre === 'string') sala.nombre = m.nombre.slice(0, 40);
    } else if (m.t === 'echar' && typeof m.id === 'number') {
      sala.jugadores.get(m.id)?.close(4004, 'echado');
    }
  }

  function binario(ws: WebSocket, c: Conexion, datos: Buffer): void {
    const sala = c.sala;
    if (!sala || datos.length < 4) return;
    const cuerpo = datos.subarray(4);
    if (ws !== sala.anfitrion) {
      const a = sala.anfitrion;
      if (a.readyState === a.OPEN) a.send(conCabecera(c.id, cuerpo));
      return;
    }
    const destino = datos.readInt32LE(0);
    const paquete = conCabecera(1, cuerpo);
    if (destino > 0) {
      const j = sala.jugadores.get(destino);
      if (j && j.readyState === j.OPEN) j.send(paquete);
      return;
    }
    for (const [id, j] of sala.jugadores) {
      if (id !== -destino && j.readyState === j.OPEN) j.send(paquete);
    }
  }

  function cerrada(ws: WebSocket): void {
    const c = conexiones.get(ws);
    conexiones.delete(ws);
    const sala = c?.sala;
    if (!c || !sala) return;
    if (ws === sala.anfitrion) {
      salas.delete(sala.codigo);
      for (const j of sala.jugadores.values()) j.close(4000, 'el anfitrión se ha ido');
      sala.jugadores.clear();
    } else if (sala.jugadores.delete(c.id)) {
      mandar(sala.anfitrion, { t: 'sale', id: c.id });
    }
  }

  wss.on('connection', (ws) => {
    const c: Conexion = { id: 0, vivo: true };
    conexiones.set(ws, c);
    const espera = setTimeout(() => {
      if (!c.sala) ws.close(4005, 'sin presentarse');
    }, config.presentarseMs);
    ws.on('pong', () => {
      c.vivo = true;
    });
    ws.on('message', (datos: RawData, esBinario: boolean) => {
      c.vivo = true;
      const b = Array.isArray(datos) ? Buffer.concat(datos) : Buffer.from(datos as ArrayBuffer);
      if (esBinario) binario(ws, c, b);
      else texto(ws, c, b.toString('utf8'));
    });
    ws.on('close', () => {
      clearTimeout(espera);
      cerrada(ws);
    });
    ws.on('error', () => ws.terminate());
  });

  function publicas(): SalaPublica[] {
    return [...salas.values()]
      .filter((s) => s.publica)
      .map((s) => ({ codigo: s.codigo, nombre: s.nombre, jugadores: s.enSala, max: config.maxJugadores, en_partida: s.enPartida }))
      .sort((a, b) => b.jugadores - a.jugadores)
      .slice(0, 50);
  }

  return {
    get salas() {
      return salas;
    },
    publicas,
    /** Si la petición HTTP es de la lista, la contesta y da true. */
    peticion(req: IncomingMessage, res: ServerResponse): boolean {
      if (req.method !== 'GET' || !req.url) return false;
      const ruta = new URL(req.url, 'http://x').pathname;
      if (ruta !== `${RUTA}/salas`) return false;
      res.writeHead(200, { 'content-type': 'application/json', 'cache-control': 'no-store' });
      res.end(JSON.stringify({ ok: true, salas: publicas() }));
      return true;
    },
    /** Si el upgrade es a la ruta del repetidor, se lo queda y da true. */
    upgrade(req: IncomingMessage, socket: Duplex, cabeza: Buffer): boolean {
      const ruta = new URL(req.url ?? '/', 'http://x').pathname;
      if (ruta !== RUTA) return false;
      wss.handleUpgrade(req, socket, cabeza, (ws) => wss.emit('connection', ws, req));
      return true;
    },
    attach(httpServer: HttpServer): void {
      httpServer.on('upgrade', (req: IncomingMessage, socket: Duplex, cabeza: Buffer) => {
        this.upgrade(req, socket, cabeza);
      });
    },
    close(): Promise<void> {
      clearInterval(ping);
      for (const ws of conexiones.keys()) ws.terminate();
      return new Promise((resolve) => wss.close(() => resolve()));
    },
  };
}

export type Repetidor = ReturnType<typeof crearRepetidor>;
