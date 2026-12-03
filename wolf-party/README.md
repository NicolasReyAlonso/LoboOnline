# WolfParty (Godot 4.7)

Escena de juego: `pruebas/entorno_lobo/entorno_lobo.tscn` (la principal). Al arrancar se elige personaje.

## Estructura
- `objetos/`: cosas del mapa que se usan (de momento, `escoba/`).
- `comun/`: `personaje.gd` (movimiento, salto, entrada; base de todos),
  `clips.gd` (animaciones hechas en el juego a partir de las del modelo), `trayectoria.gd` (la parábola al apuntar), `marchas.gd` (reposo y andar / trotar / correr sin
  que patinen los pies), `ficha_personaje.gd`, `selector.gd`, `camara_tercera_persona.gd`, `interactuable.gd` (lo que se apunta y se usa con E / X) y `marcador.gd`
  (mira, avisos y durabilidad).
- `personajes/<nombre>/`: escena, script y `ficha.tres` de cada uno.

## Añadir un personaje
1. Carpeta `personajes/<nombre>/` con una escena: `CharacterBody3D` con un script `extends Personaje`, su colisión y el
   modelo en un hijo `Modelo` (mirando a +Z, con `AnimationPlayer`).
2. En el script, redefinir lo de «lo que pone cada personaje» de `personaje.gd` (como mínimo `_preparar_modelo`,
   `_poner_estado`, `_animar_marchas` y `_salto`). `bruja/bruja.gd` es el ejemplo corto.
3. `ficha.tres` (recurso `FichaPersonaje`): nombre, descripción, escena, orden, habilidades y cámara.

El selector lo encuentra solo; no hay que tocar la escena ni el menú.

## Controles
| Acción | Teclado y ratón | Mando Xbox |
|---|---|---|
| Moverse / cámara | WASD o flechas / ratón | stick izquierdo / derecho |
| Andar · trotar · correr | Ctrl · (nada) · Mayús | stick a medias · a fondo · pulsar stick izquierdo |
| Saltar | Espacio | A |
| Lobo: zarpazo · rugir | clic izq. · der. | RT · LT |
| Bruja: lanzar poción · apuntar (mantenido) | clic izq. · der. | RT · LT |
| Elegir personaje | Esc | Start (B para volver) |
| Usar lo apuntado (montar) · bajarse | E | X |
| Volando: subir · bajar · más deprisa | Espacio · Ctrl · Mayús | A · B · pulsar stick izquierdo |
| Zoom | rueda | cruceta arriba / abajo |
| Reiniciar · cámara lenta · HUD | R · T · F1 | Back · – · – |

## La escoba
Instancias de `objetos/escoba/escoba.tscn` puestas en el mapa (el nodo va a ras de suelo). Solo la monta quien tenga la
habilidad `escoba`: apuntándola a menos de 3,5 m y con E / X, parado en el suelo.
- Durabilidad = segundos de vuelo (`duracion`, 60). Montar, desmontar y estar en el menú no gastan. Al agotarse se rompe,
  el jinete cae y reaparece entera en su sitio a los 30 s (`reaparece_en`). Reiniciar (R) devuelve todas.
- Bajarse a menos de 1 m del suelo posa y desmonta con su animación; más arriba se salta de la escoba y se cae. La
  escoba se queda flotando donde estaba y, pasados 10 s, baja despacio hasta quedar al alcance.
- Ajustes del vuelo (velocidades, inclinación) en `personajes/bruja/bruja.tscn`, grupo «Escoba».
- Señales `rota` y `reaparecida` para colgar efectos.

## Las pociones
Solo quien tenga la habilidad `pociones`, a pie (parado o andando) o volando. Mantener apuntar acerca la cámara al hombro
y dibuja la parábola con la marca donde caerá; lanzar solo funciona apuntando.
- Infinitas, con 1,5 s de espera (la barrita bajo la mira). De momento solo la roja.
- Apuntando se anda hacia cualquier lado mirando al frente: las piernas se orientan hacia donde se va (de espaldas si es
  hacia atrás) y `torso.gd` contragira el tronco. No hay animaciones propias de andar de lado.
- Al romperse empuja las cajas (grupo `empujable`) y deja una mancha provisional. Los efectos de verdad se cuelgan de la
  señal `pocion_rota(posicion, normal)` de la bruja.
- Fuerza, ángulo, espera y estallido: `personajes/bruja/bruja.tscn`, grupo «Pociones». La cámara al hombro: grupo
  «Apuntando» de `comun/camara_tercera_persona.gd`.
- La pose de apuntar, el tiro corto y el salto desde la escoba se generan al cargar (`bruja.gd`,
  `_crear_animaciones_extra`) a partir de las animaciones del `.glb`.

## Pruebas
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_juego.tscn -- /ruta/para/fotos
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/regresion_lobo.tscn -- /ruta/lobo.json
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_escoba.tscn -- /ruta/para/fotos
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_apuntar.tscn -- /ruta/para/fotos
```
Las pruebas con ventana pueden fallar si se usa el ordenador mientras corren (al perder el foco se sueltan las teclas).

La segunda graba lo que hace el lobo fotograma a fotograma ante la misma partitura: se compara el JSON de antes y de
después de un cambio.

## La bruja
Modelo, física de la ropa y animaciones vienen del repo `lobo-characters` (`bruja/export`); `montaje.gd`, `control.gd`,
`mirada.gd` y `pocion.gd` son copias de `godot/prueba_rig`, y la versión del juego es esta.

## Pendiente
- Poción verde.
- Efectos de la poción roja (ahora: empujón y mancha provisional).
- Morir al caer de muy alto.
