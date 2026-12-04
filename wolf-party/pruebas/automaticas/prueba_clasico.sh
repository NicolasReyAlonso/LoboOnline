#!/usr/bin/env bash
# Arranca el Backend en local, lanza la prueba del cliente de Godot y un cliente como el de la web
# (socket.io-client) que entra en la misma sala. Uso, desde wolf-party/:
#   GODOT=/ruta/a/godot pruebas/automaticas/prueba_clasico.sh
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT=${GODOT:-godot}
PUERTO=${PUERTO:-3123}
BACKEND=../Backend
TMP=$(mktemp -d)
trap 'kill $(jobs -p) 2>/dev/null || true; rm -rf "$TMP"' EXIT

(cd "$BACKEND" && PORT=$PUERTO npx tsx src/index.ts > "$TMP/backend.log" 2>&1) &
for _ in $(seq 50); do curl -sf "http://localhost:$PUERTO/health" > /dev/null && break; sleep 0.2; done

cat > "$TMP/web.mjs" <<'EOF'
import { readFileSync, existsSync } from 'node:fs';
import { createRequire } from 'node:module';
const require = createRequire(process.env.BACKEND + '/package.json');
const { io } = require('socket.io-client');
const [url, ficheroCodigo] = process.argv.slice(2);
while (!existsSync(ficheroCodigo) || !readFileSync(ficheroCodigo, 'utf8')) await new Promise((r) => setTimeout(r, 100));
const code = readFileSync(ficheroCodigo, 'utf8').trim();
const s = io(url, { transports: ['websocket'] });
const mensajes = [];
s.on('chat:message', (m) => mensajes.push(m.text));
const res = await s.timeout(5000).emitWithAck('room:join', { code, name: 'Web' });
if (!res.ok) { console.log('WEB MAL: no entra', res); process.exit(1); }
await s.timeout(5000).emitWithAck('chat:send', { channel: 'general', text: 'hola desde la web' });
const hasta = Date.now() + 15000;
while (!(mensajes.includes('hola desde godot') && mensajes.includes('he vuelto')) && Date.now() < hasta)
  await new Promise((r) => setTimeout(r, 100));
const ok = mensajes.includes('hola desde godot') && mensajes.includes('he vuelto');
console.log(ok ? 'WEB OK   recibe los mensajes de Godot' : 'WEB MAL  no le llegan los mensajes: ' + mensajes);
s.close();
process.exit(ok ? 0 : 1);
EOF

BACKEND=$(cd "$BACKEND" && pwd) node "$TMP/web.mjs" "http://localhost:$PUERTO" "$TMP/codigo" &
WEB=$!
"$GODOT" --headless --path . res://pruebas/automaticas/prueba_clasico.tscn -- \
  --servidor="http://localhost:$PUERTO" --perfil=prueba "$TMP/codigo"
wait $WEB
