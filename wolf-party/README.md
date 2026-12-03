# WolfParty (Godot 4.7)

Escena de juego: `pruebas/entorno_lobo/entorno_lobo.tscn` (la principal). Al arrancar se elige personaje.

## Estructura
- `comun/`: `personaje.gd` (movimiento, salto, entrada; base de todos), `marchas.gd` (reposo y andar / trotar / correr sin
  que patinen los pies), `ficha_personaje.gd`, `selector.gd` y `camara_tercera_persona.gd`.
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
| Acción principal · secundaria (lobo: zarpazo · rugir) | clic izq. · der. | RT · LT |
| Elegir personaje | Esc | Start (B para volver) |
| Zoom | rueda | cruceta arriba / abajo |
| Reiniciar · cámara lenta · HUD | R · T · F1 | Back · – · – |

## Pruebas
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_juego.tscn -- /ruta/para/fotos
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/regresion_lobo.tscn -- /ruta/lobo.json
```
La segunda graba lo que hace el lobo fotograma a fotograma ante la misma partitura: se compara el JSON de antes y de
después de un cambio.

## La bruja
Modelo, física de la ropa y animaciones vienen del repo `lobo-characters` (`bruja/export`); `montaje.gd`, `control.gd`,
`mirada.gd` y `pocion.gd` son copias de `godot/prueba_rig`, y la versión del juego es esta.

## Pendiente
- Escoba en el mapa (montar con E / X, volar, durabilidad).
- Apuntado al hombro y pociones rojas (faltan animaciones de moverse apuntando, pose de apuntar y bajarse en el aire).
- Morir al caer de muy alto.
