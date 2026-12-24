# Lobo en Godot 4.7: Clásico y Wolf Party

Al arrancar sale el menú principal (`menu/menu_principal.tscn`), con dos modos:
- **Clásico**: el juego del Lobo online. Es un cliente más del mismo servidor que la web (`Backend/`): una sala puede
  tener jugadores de Godot y del navegador a la vez. Ver [Modo clásico](#modo-clásico).
- **Wolf Party**: el modo nuevo. Se elige mapa, [el pueblo](#el-pueblo) o [la mansión](#la-mansión), y al entrar, personaje; desde ese menú (Esc / Start)
  se pasa al otro mapa o se vuelve al menú principal. Los mapas que salen están en `mapas/mapas.gd` (`Mapas.LISTA`).

## Modo clásico
- `clasico/red/cliente_socketio.gd`: cliente de Socket.IO en GDScript sobre `WebSocketPeer` (Godot no trae uno). Habla
  el mismo protocolo que `socket.io-client`: eventos, respuestas (acks), ping y reconexión.
- `clasico/servidor_lobo.gd` (autoload `ServidorLobo`): lo que en la web hace `GameService`. Guarda el último
  `room:state`, el chat y la sesión (en `user://clasico.cfg`) para volver a la sala si se corta o se cierra el juego.
  Los eventos son los de `Backend/src/protocol.ts`: si se cambia el protocolo, hay que cambiarlo también aquí.
- `clasico/inicio/`: nombre, crear sala o unirse con código, y la dirección del servidor (botón *Servidor…*; por
  defecto el de Render).
- `clasico/buscar/`: **Buscar partidas**, las salas públicas que esperan jugadores (las mismas que ve la web). Se
  actualiza sola cada 5 s; con la cruceta se elige y con A se entra.
- `clasico/sala/`: la sala (de momento provisional: código, jugadores, pública / privada y salir).

Una sala es privada (solo con el código) salvo que se cree con *Sala pública* marcada o el anfitrión la haga pública
desde la sala; entonces sale en *Buscar partidas*, en Godot y en la web, mientras esté en el lobby y tenga sitio.

Para probar en local con el Backend arrancado (`npm run dev`, puerto 3000), y dos jugadores en el mismo ordenador:
```bash
godot --path . -- --servidor=http://localhost:3000             # no se guarda: solo esa vez
godot --path . -- --servidor=http://localhost:3000 --perfil=2  # otro jugador (otra sesión guardada)
```
Al exportar para Android hay que marcar el permiso **INTERNET**.

### Sacar una versión
Hacen falta las plantillas de exportación de la misma versión de Godot (*Editor → Administrar plantillas de exportación*) y, para
Android, Android Studio: en *Configuración del editor → Exportar → Android*, la ruta del SDK y la de Java (`…/Android Studio/jbr`).

1. Subir la versión en `project.godot` (`config/version`) y en `export_presets.cfg`: rutas, `file_version`, `product_version`,
   `version/name` y `version/code`, que en Android tiene que ser mayor que la anterior.
2. Exportar los cuatro, en modo *release*: `godot --headless --path . --export-release Windows ../builds/<versión>/<archivo>` (y
   `Linux`, `macOS`, `Android`). `builds/` no se sube al repositorio; los archivos van a la release de GitHub.
3. El APK va firmado con la clave de depuración (`%APPDATA%/Godot/keystores/debug.keystore`), en las variables de entorno
   `GODOT_ANDROID_KEYSTORE_RELEASE_PATH`, `_USER` y `_PASSWORD`. Conviene guardar una copia de ese archivo: si cambia, hay que
   desinstalar el juego antes de poner la versión nueva.

`exclude_filter` deja fuera el complemento de Godot MCP y `sound/music/` (las dos canciones, hasta revisar su licencia; sin
ellas el juego va igual, en silencio). Al arrancar sale un error de autoload por el complemento: no afecta.

## Estructura
- `mapas/pueblo/`: el mapa. `mapas/mansion/`: el segundo (ver [La mansión](#la-mansión)). `pruebas/entorno_lobo/` es el suelo de cuadros de antes, que siguen usando las pruebas.
- `objetos/`: cosas del mapa que se usan (`escoba/`, `azada/`, `puerta/`, `cama/` y `hallazgo/`) y las plataformas que se mueven (`plataforma/`, ver [La mansión](#la-mansión)).
- `comun/`: `personaje.gd` (movimiento, salto, entrada; base de todos),
  `clips.gd` (animaciones hechas en el juego a partir de las del modelo), `trayectoria.gd` (la parábola al apuntar), `marchas.gd` (reposo y andar / trotar / correr sin
  que patinen los pies), `mareo.gd` (la animación de aturdido), `ficha_personaje.gd`, `selector.gd`, `camara_tercera_persona.gd`, `interactuable.gd` (lo que se apunta y se usa con E / X), `marcador.gd`
  (mira, avisos, durabilidad, vida, estamina y munición), `torso.gd` (contragira el tronco al apuntar andando), `diana.gd`
  (muñeco de prácticas), `diana_que_pega.gd` (el sparring: avisa y pega, para practicar la guardia y el parry),
  `ropa_colisiones.gd` (ver abajo) y `toon/` (el sombreado de los personajes, ver [El toon](#el-toon-de-los-personajes)).
- La ropa suelta (capas, faldas, faldones) va con `SpringBoneSimulator3D`, que solo choca con el cuerpo por las
  articulaciones: un tramo largo entre dos se cuela por un muslo o el torso al dar la vuelta o pararse. Detrás de los
  simuladores, `RopaColisiones` (`comun/ropa_colisiones.gd`, lo crea el `montaje.gd` de la vidente, la bruja, Baltasar y
  el elfo con los grupos de ropa de su `fisica.json`; a Papá Noel y al cazador no les hace falta) mira también el medio de
  cada tramo contra las mismas cápsulas y gira el hueso hacia fuera; solo con los personajes que están cerca de la cámara
  y dentro de ella, y se apaga con el ragdoll. El pelo y las físicas de pecho, culo y paquete no pasan por ahí. La capa de la vidente lleva además, en su simulador, un plano
  pegado al pecho (`ESPALDA`, `montaje.gd`) que no la deja pasar por delante de los costados.
- El aire al avanzar (`Montaje.estela()` de cada personaje) es `external_force` del simulador, que va **en el espacio del
  esqueleto** (gira con el modelo): la velocidad del mundo hay que girarla antes. Si no, solo empuja hacia atrás yendo
  hacia +z; hacia -z mete la ropa por el cuerpo.
- `personajes/<nombre>/`: escena, script y `ficha.tres` de cada uno.

## Añadir un personaje
1. Carpeta `personajes/<nombre>/` con una escena: `CharacterBody3D` con un script `extends Personaje`, su colisión y el
   modelo en un hijo `Modelo` (mirando a +Z, con `AnimationPlayer`).
2. En el script, redefinir lo de «lo que pone cada personaje» de `personaje.gd` (como mínimo `_preparar_modelo`,
   `_poner_estado`, `_animar_marchas` y `_salto`). `bruja/bruja.gd` es el ejemplo corto.
   Las animaciones que tiene que traer cualquiera, y cómo, están en `ANIMACIONES.md` del repo `lobo-characters`.
3. `ficha.tres` (recurso `FichaPersonaje`): nombre, descripción, escena, orden, habilidades y cámara.

El selector lo encuentra solo; no hay que tocar la escena ni el menú.

El **hombre lobo** (`personajes/hombre_lobo`, el primero del selector) hereda de `Lobo`: mismos golpes y animaciones, con seis
prendas propias (`HombreLobo.PRENDAS`: vaquero roto, bermudas, leñador, bóxer, ovejitas y pijama) y la cola movida por un `SpringBoneSimulator3D`. El modelo sale de `lobo-characters/hombre_lobo` (`pipeline/al_juego.sh` lo trae y
pasa `prueba_hombre_lobo`). En las partidas en red el rol de lobo sigue siendo `personajes/lobo`.

## Skins
Cualquier personaje puede tener skins, y se eligen en el selector de personaje: con el personaje resaltado sale la fila
**◀ skin ▶** (cruceta o flechas izquierda / derecha, o clic en las flechas) y el modelo cambia en directo. Se juega con
la elegida y el menú recuerda la de cada uno (también si se cambia jugando, como hace el lobo con la rueda / cruceta).

Para darle skins a un personaje:
1. En su `ficha.tres`, grupo *Skins*: `skins`, un diccionario `id -> nombre que se ve`, en orden; la primera es la de
   por defecto. Con menos de dos no sale la fila.
2. En su script, redefinir `_poner_skin(skin: StringName)` para enseñar la prenda o el modelo de ese id
   (`lobo/lobo.gd` → `skins.gd` es el ejemplo). La propiedad `skin` de `Personaje` la llama al cambiar, también antes de
   estar en la escena, y `cambiar_skin(±1)` pasa a la siguiente / anterior.

## El toon de los personajes
Los personajes, su ropa y sus herramientas llevan un sombreado toon; el mapa no. La luz va en bandas (sombra, luz y un poco
más clara), y el contorno no es negro: es el color de al lado, más oscuro por la sombra y más claro por donde da la luz.

`Personaje` lo pone solo (`Toon.vestir(modelo)`, en `comun/toon/toon.gd`): cambia los materiales del `.glb` por su versión toon con
las mismas texturas. Los objetos sueltos que son de alguien (escoba, azada, pociones, cartas, hallazgos) lo piden ellos.

- **Qué es cada cosa**: `Toon.REGLAS`, una lista de `malla/material` (con comodines) → estilo; manda la primera que encaje y
  lo que no encaja es tela. El metal no hace falta decirlo: sale de la textura, y una hebilla brilla aunque esté en un cinturón de cuero.
- **Cómo es cada material**: un `EstiloToon` por material en `comun/toon/estilos/` (piel, tela, terciopelo, seda, cuero, metal, pelo,
  borrego, madera, vidrio...). Se retocan en el inspector: dónde corta la sombra y de qué tono es, el brillo, el contraluz y el
  contorno (`borde` es el ancho, `borde_oscuro` y `borde_claro` el tono por cada lado; con `borde` a 0 no hay).
- **Material nuevo**: duplicar un `.tres` de `estilos/`, cambiarlo y apuntarlo en `REGLAS`. Un personaje nuevo suele valer tal
  cual si sus materiales se llaman `M_Piel`, `M_Botas`, `M_Pelo`...; lo demás, con sus reglas.
- **Sombreadores**: `toon_luz.gdshaderinc` (la luz) y `toon_borde.gdshaderinc` (el contorno) son de todos; `toon.gdshaderinc` y
  `toon_contorno.gdshaderinc` los usan con las texturas de los `.glb`, y `personajes/elfo/elfo_toon.gdshader` y `elfo_borde.gdshader`
  con las del elfo (su estilo de cada zona está en `ESTILOS`, en `pintura.gd`). Ojo: dentro de `light()` una variable no se
  puede llamar como un uniform, aunque esté en otro archivo; Godot usa el uniform sin avisar.
- `Toon.activo = false`, antes de cargar los personajes, los deja como estaban.

## Opciones
`interfaz/opciones.gd` (`Opciones.abrir(nodo)`, o `Opciones.abrir(nodo, &"graficos")`): el botón «Opciones» del menú principal, del de
elegir personaje y del de la partida en red. Dos pestañas (LB / RB o Re Pág / Av Pág): **Sonido** (ver «Sonido») y **Gráficos**:
calidad (aquí abajo), pantalla, resolución y contador de fps. Todo se aplica al momento.
- **Pantalla**: ventana, ventana sin bordes (ocupa la pantalla entera) o pantalla completa. No sale en el móvil ni en la web.
- **Resolución**: en ventana, el tamaño de la ventana (los que caben en la pantalla). Con la pantalla entera, a la que se pinta el
  3D (se multiplica con la de la calidad); la interfaz va siempre a la nativa y no se cambia la del monitor.
- Lo lleva `Graficos` y se guarda en `user://graficos.cfg`; se pone solo al arrancar. Si no se ha elegido nada, la ventana no se toca.
  En las pruebas (escenas de `res://pruebas/` o `--wp-prueba...`) tampoco, ni con el juego metido en el editor.
- **Pestaña o fila nueva**: `PESTANAS`, y `_barra()` o `_lista()`. Prueba: `pruebas/automaticas/prueba_opciones.tscn`.

## Gráficos (móvil)
`comun/graficos.gd` (autoload `Graficos`) tiene tres niveles: **Alta** (el juego tal cual, sin tocar nada: es el del
escritorio), **Media** y **Baja** (para móviles). Se elige en «Opciones», pestaña *Gráficos* (en mitad
de una partida, las luces, el césped y la nieve no cambian hasta la siguiente). En **Automático**, el escritorio va en Alta y un móvil en Media, con resolución dinámica: el 3D se
pinta entre el 55 % y el 75 % de la pantalla y sube o baja solo según los fps (la interfaz siempre a la nativa).
Media y Baja: sin MSAA (el proyecto lo tiene en 4x), filtrado anisotrópico y LOD más bajos, sombra del sol en un solo corte
y más corta, sin glow, y menos césped y nieve. Lo de cada nivel está en `PERFILES`; las luces, el entorno, el césped y la
nieve se ajustan al entrar en el árbol, sin tocar las escenas.
Para probarlo en el escritorio: `--wp-movil` (simula un móvil), `--wp-graficos=alta|media|baja` y `--wp-fps` (fps, % de
resolución del 3D y dibujos por fotograma; también está en las opciones). Prueba: `pruebas/automaticas/prueba_graficos.tscn`.

## Controles
| Acción | Teclado y ratón | Mando Xbox |
|---|---|---|
| Moverse / cámara | WASD o flechas / ratón | stick izquierdo / derecho |
| Andar · trotar · correr | Ctrl · (nada) · Mayús | stick a medias · a fondo · pulsar stick izquierdo |
| Saltar | Espacio | A |
| Bordillos (todos): colgado, subir · soltarse | Espacio o empujar hacia la pared · Ctrl o tirar hacia atrás | A o empujar · B o tirar hacia atrás |
| Lobo: zarpazo · rugir | clic izq. · der. | RT · LT |
| Lobo: cambiar de skin | rueda · 1-9 | cruceta izquierda / derecha |
| Bruja: lanzar poción · apuntar (mantenido) | clic izq. · der. | RT · LT |
| Bruja: elegir poción (roja / vitalidad / veneno; en el móvil, tocándola) · beber la de vitalidad | rueda o 1 / 2 / 3 · R | cruceta izquierda / derecha · X |
| Cazador: hachazo / disparar · apuntar (mantenido) | clic izq. · der. | RT · LT |
| Cazador: cambiar de arma (hacha, escopeta, rifle) · recargar | rueda o 1 / 2 / 3 · R | cruceta izquierda / derecha · X |
| Vidente: lanzar carta · apuntar (mantenido) | clic izq. · der. | RT · LT |
| Vidente: elegir carta | rueda o 1-9 y 0 (en el móvil, tocándola) | cruceta izquierda / derecha |
| Papá Noel: puñetazos (combo de 3) · cubrirse (mantenido; a tiempo, parry) | clic izq. · der. | RT · LT |
| Papá Noel: cambiar de skin | rueda · números | cruceta izquierda / derecha |
| Elfo: esprintar (mantenido) | clic izq.; con azada, der. | RT; con azada, LT |
| Elfo: azadazo (solo con azada) | clic izq. | RT |
| Elfo: voltereta (doble salto) | Espacio en el aire | A en el aire |
| Elfo: coger la azada apuntada · soltarla | E | X |
| Elfo: cambiar de skin | rueda · números | cruceta izquierda / derecha |
| Baltasar: bastonazo (combo de 3) · apuntar el escudo (mantenido) | clic izq. · der. | RT · LT |
| Baltasar: poner el escudo, apuntando (al aliado señalado o a sí mismo) | clic izq. | RT |
| Baltasar: quitarse la corona | rueda · 1 / 2 | cruceta izquierda / derecha |
| Elegir personaje | Esc | Start (B para volver) |
| Usar lo apuntado (puerta, cama, recoger, montar) · levantarse o bajarse | E | X |
| Volando: subir · bajar · más deprisa | Espacio · Ctrl · Mayús | A · B · pulsar stick izquierdo |
| Zoom | rueda (no con el cazador) | cruceta arriba / abajo |
| Reiniciar · cámara lenta · HUD | Retroceso · T · F1 | Back · – · – |

## El pueblo
Casas de jengibre alrededor del árbol, con 21 en las que se puede entrar. Lo genera `lobo-characters/mapa/pueblo` (leer su
`NOTAS.md`): **`pueblo.tscn` y `casas/` se reescriben al volver a generarlo**. Se aparece en la entrada del sur (en partida, por las cuatro).
- **Puertas** (`objetos/puerta`): E / X abre y cierra. Cerradas paran el paso, los tiros y las pociones.
- **Camas** (`objetos/cama`): una o dos por casa. Cualquiera se tumba con E / X para dormir (no curan), sin poder
  defenderse. Se levanta al moverse, al saltar o con E / X (de noche en una partida, no); un golpe lo tira de la cama.
- **Objetos al azar** (`reparto.gd`, nodo `Reparto`): 7 pociones de vitalidad, 4 de veneno, 3 azadas, 4 cartas de la vidente y la vela,
  6 haces de flechas de Cupido y 2 cajas de cartuchos y 2 de balas del cazador, en
  mesas, estantes y suelos de las casas. Cada amanecer se vuelve a repartir todo en otras casas (`semilla` para repetir
  un reparto); lo recogido no vuelve hasta el día siguiente. Las escobas no: están fuera. Los lobos rompen de un zarpazo
  pociones, cartas, vela, flechas, cajas de munición y azadas.
  - *Poción de vitalidad* (la bruja, Papá Noel y Baltasar): la bruja la bebe (+50) o la lanza, y cura 50 a todos los que
    pille a 3 m (a Baltasar, además, +30 de maná la azul); Papá Noel se la bebe; Baltasar se la bebe para el maná. Bebida o lanzada,
    quita el veneno.
  - *Poción de veneno* (la bruja, hasta 3): ver [Las pociones](#las-pociones).
  - *Carta* (la vidente): una carta al azar para su mazo, si no lleva ya 10. *Vela* (la vidente y Papá Noel): de
    noche los salva fuera de la cama.
  - *Caja de cartuchos* y *caja de balas* (el cazador): una recarga entera de reserva, de escopeta (2) o de rifle (7),
    hasta 3 de cada (ver [El cazador](#el-cazador)). Son de cartón con la munición de pie (`Hallazgo.caja_municion`).
- **Día y noche** (`ciclo_dia.gd`, nodo `CicloDia`): sol, luna, cielo, niebla, estrellas y farolas cambian con la hora. El
  día (de 7:00 a 20:00) dura `dia_s` s (180) y la noche `noche_s` (60); `hora` es la de partida y `avanza` la para. En red
  lo lleva el servidor.
- **Césped** (`cesped.gd` y `cesped.gdshader`, nodo `Cesped`, añadido a mano en `pueblo.tscn`): manchas de matojos con los
  dibujos de `sprites/` (hierba verde junto a las casas y las farolas, nevada en el resto y algunas con flores) que se
  mecen con el viento y se apartan al paso de los personajes. Se siembran al cargar, igual en todos los equipos.
- **Campanario**: la campana de las torres del reloj (`campana_torre.gd`; `reloj_torre.gd` la saca del modelo) se
  balancea si le dan. En una partida, darle con la azada llama a votar. Al campanario se llega con el doble salto del elfo. **Nubes** (`nubes.gd`, nodo `Nubes`): manchas que se llevan el viento y se tiñen con la luz de cada hora. Los dos nodos están añadidos a mano en `pueblo.tscn`: si se vuelve a generar, hay que volver a ponerlos. Las torres del reloj (`reloj_torre.gd`, puesto en las dos instancias) marcan la hora del ciclo con agujas de verdad; las pintadas de `reloj.png` se borran al cargar.
- **Hielo**: el canal resbala (`agarre_hielo` de `Personaje`).
- **Retroceso / Back** vuelve a la entrada, cierra las puertas, repone los obstáculos y reparte otra vez.

| Obstáculo | Dónde | Quién |
|---|---|---|
| Muralla de 1,75 m con un agujero | cabaña, rumbo 247° | el elfo, con la voltereta o por el agujero; la bruja, volando. Se sale por unos regalos |
| Muros altos de 3,08 m, arcos y barricada | cabañas, 103° y 112° | nadie (la bruja, volando) |
| Barricada de tablas (90 de vida; vuelve a los 45 s) | cabaña, 112° | quien pegue de cerca; de lejos llega la cuarta parte del daño |
| Reja con campana (20 s abierta) | cabaña, 103° | quien le dé a la campana: bala, carta, poción o rugido |
| Canal helado de 4 m | alrededor de la plaza | el elfo lo salta; los demás, por los puentes o las rampas |
| Tejados: regalo, toldo, cumbrera y pasarela | tienda, 72° | el elfo, hasta el mirador de la torre del reloj. A cualquier tejado se sube agarrándose al alero (ver «Bordillos») |
| Regalos de 0,8 · 1,2 · 1,75 m | plaza y calles | cualquiera, agarrándose al borde (los tres) |

Por dentro, la barricada y la reja se abren solas: nadie se queda encerrado.

**Los obstáculos de altura no se agarran** (`SIN_AGARRE` en `pueblo.gd`: muros, arcos, más la reja
y la barricada, que ya lo hacen ellas): se pasan por encima de un salto, no con el agarre de los bordillos. Agarrándose
se sube hasta 3,1 m (el lobo, 3,5; Papá Noel, 3,4; la bruja, 2,8) y el elfo solo llega a 3,7 (Cupido, unos 3,1), así que ninguna
altura deja pasar al elfo y no a los demás; sin agarre, cuentan los saltos de siempre. Cupido da el aletazo, pero sube 0,5 m
(el elfo, 1 m con la voltereta): no pasa la muralla de 1,75. Ni la gatera: unas jambas invisibles (`GATERA_HUECO`, 0,52 m)
la dejan para la cápsula del elfo (0,48 m) y no la de Cupido (0,54). Lo marca `pueblo.gd` por el nombre
del nodo (sin el número), no `pueblo.tscn`, que se reescribe al volver a generar el mapa. Los regalos fijos (0,8, 1,2 y 1,75 m), los tejados y los
aleros sí se agarran. Las alturas que sube cada uno agarrándose: `pruebas/automaticas/prueba_alturas.tscn`.

## La mansión
El segundo mapa: 21 salas en cinco pisos alrededor de un atrio con el árbol. Tiene ya todo su arte, por dentro y por fuera, y se juega en red. Se
prueba desde el menú principal (*Wolf Party → La mansión*) o ejecutando `mapas/mansion/mansion.tscn` (F6). La genera
`lobo-characters/mapa/mansion` (leer su `NOTAS.md`): **`mansion.tscn` se reescribe al volver a generarla**.
- **Cómo se lee la casa**: canto de latón, ahí uno se puede subir o agarrar; terciopelo rojo, se mueve; friso dorado tallado, cornisa por la que se
  va colgado; hielo, nadie se agarra.
- **La luz va horneada** en `texturas/luz.webp` (una capa por zona; `luz.gdshaderinc`): las lámparas de `Luces` solo alumbran a los personajes y a las
  camas. Los sombreadores quitan los valores imposibles (`sin_nan`, en `luz.gdshaderinc`): en triángulos muy pequeños salía alguno, y con el resplandor era una mancha
  blanca enorme junto al árbol. Las caras se ven solo por delante, menos las de tela y hoja (`arte_doble.gdshader`). `sombras.gd` pone una sombra redonda debajo de cada personaje. A los modelos les pone el material `materiales.gd`, al importarlos.
- **Día y noche** (`ciclo_mansion.gd`, nodo `CicloDia`): el reloj es el del pueblo (`mapas/pueblo/ciclo_dia.gd`), pero aquí cambian cuánta luz entra por las
  ventanas, lo que alumbran las lámparas (de noche, más bajas), lo que se ve detrás de los cristales y lo de fuera. Va por los parámetros
  globales `mansion_*` de los sombreadores (`project.godot`).
- **Solo se dibuja lo que se ve desde la cámara**: `zonas.gd`, en el nodo `Arte`, enseña y esconde las partes de la casa según la celda en la que está.
  Los materiales van los primeros en la escena a propósito: si no, Godot se puede quedar colgado al cargarla.
- **A toda sala se llega andando**, por las escaleras del atrio y las dos de atrás. Los bots no trepan.
- **Puertas** (`puertas.tscn`, con `objetos/puerta`): 31, en todos los pasos de una sala a otra, a las galerías y a los pasillos del sótano. Empiezan
  cerradas y tapan la vista, el paso y los tiros. Las escaleras no llevan, para que siempre haya por dónde huir. La escena y las hojas (`c_puerta*.glb`) las
  escribe `puertas.py`, en `lobo-characters/mapa/mansion`, aparte de `mansion.tscn`; las pone `mansion.gd`. `prueba_puertas_mansion` mira que tapan, que al girar no se meten
  en nada y que se abren y se cierran por los dos lados.
- **Plataformeo** (canto de latón): la espiral del árbol hasta el ático, siete trampillas para subir de una sala a la de encima y el altillo de
  la biblioteca. El salto de la galería sur a la espiral (de hielo) es del elfo.
- **Plataformas que se mueven** (de terciopelo rojo, nodo `Moviles`): tres columpios de las galerías a la espiral, los puentes del ático, dos tablas de
  la espiral que se esconden en el árbol (tiemblan antes) y, en la torre, la noria, el engranaje y el péndulo que llevan a la campana.
  `objetos/plataforma/plataforma_movil.gd` dice dónde está cada una según la hora de un reloj común (`mecanismos.gd`); en red lo pone en
  hora el servidor, sin tirones. Si un equipo se ha separado más de medio segundo se pone en hora de golpe, pero nunca con alguien suyo subido o colgado,
  que saldría lanzado: se espera a que se baje. **Se choca con ellas por todos lados y uno se agarra a sus cantos**; a
  quien está en el suelo y le baja una encima, `mecanismos.gd` lo saca de debajo sin hacerle daño. De lo que cuelgan también es
  sólido: las vigas se pisan (a la del norte se entra desde la galería) y las cuerdas chocan, menos con la cámara (grupo `cuerdas`).
- **Cornisas** (con friso dorado): cuatro sitios a los que solo se llega colgado, saltando a la cornisa, yendo de lado unos 4,6 m (de 6 a 10 s) y
  subiendo donde se abre la pared. Tres son cuartos secretos entre dos pisos: el Camerino (de Calderas a la Sala de Música), el Vestidor
  (del Invernadero al Dormitorio Principal) y el Escondite (del Dormitorio Azul al Cuarto de Invitados). El cuarto es el Mirador de la
  Fachada, desde la pasarela del ático. Además de lo que sale en las demás salas, cada uno esconde un **premio**, y cada amanecer se sortea cuál toca en cuál (`Reparto.premios`,
  en `objetos.tscn`; probado con `prueba_premios`). Los coge cualquiera y no delatan (son `Hallazgo`):
  - **Otra estrella** (una): una vida de más, igual que la del observatorio. Las dos pueden estar en juego a la vez, pero cada uno lleva solo
    una. Mientras alguien lleve la de un escondite no sale otra: en su lugar hay chocolate. No se rompe.
  - **Un racimo de adornos** (uno): se lleva de una vez y vale por tres en el árbol. Como los adornos: los lobos no lo cogen, lo rompen, y si a
    quien lo lleva le dan un golpe se rompe entero.
  - **Chocolate caliente** (dos): cura del todo y quita el veneno a cualquiera, lobos incluidos. Se bebe al cogerlo; con toda la vida no se
    puede, así que se queda ahí para quien le haga falta, o hasta que un lobo lo rompa.
  - Fuera de una partida no hay ni vidas de más ni árbol: los cuatro son chocolate.
- **Objetos al azar**: los del pueblo (mismo `reparto.gd`), pero muchos más: 28 pociones de vitalidad, 16 de veneno, 20 cajas de cartuchos y 20 de balas,
  26 haces de flechas, 20 cartas, 6 velas y 12 azadas, unas cinco cosas por sala, sin dos iguales en la misma. Cuántos se cambia en
  `mapas/mansion/objetos.tscn` (nodo `Reparto`). Los 318 sitios donde pueden salir están en `sitios.tscn`, agrupados por sala, pasillo o cuarto secreto (en
  estos no salen cartas ni velas), y los pone `mansion.gd`, aparte de `mansion.tscn`. Si se mueven muebles, `prueba_objetos_mansion` dice qué
  sitios ya no valen; con `arreglar` cambia solo esos y con `buscar` los elige todos otra vez. A menos de 1,5 m de una puerta o de una cama no hay ninguno: E no sabría qué coger. Vuelven a salir al reiniciar (R) y cada amanecer.
  Solo se dibujan los de la parte de la casa que se ve y a menos de 20 m (`zonas.gd`).
- **Camas**: 21.
- **En una partida** (`mansion.gd` le dice a la red dónde está cada cosa; probado con `prueba_partida_mansion`):
  - Se aparece por ocho entradas, por todos los pisos (nodo `Entradas` de `objetos.tscn`), con sitio para seis en cada una.
  - La **campana** de votar está en lo alto de la torre del reloj; la **estrella**, en lo más alto del observatorio, y los **adornos** (9 al día) se cuelgan en el
    árbol del atrio desde cualquier lado.
  - El **minimapa** enseña el plano del piso en el que se está (`minimapa/piso_N.webp`); los que andan por otro salen apagados, con la punta hacia arriba o
    hacia abajo. Si cambia la casa hay que repetir los planos (`planos_mansion.tscn`).
  - Los **bots** suben y bajan por las escaleras, abren las puertas y pasean de sala en sala.
- **Medidas**: pisos de 5 m, así que caer al atrio desde el primero casi no duele, desde el segundo quita un 73 % y desde el ático mata.

## La escoba
Instancias de `objetos/escoba/escoba.tscn` puestas en el mapa (el nodo va a ras de suelo). Solo la monta quien tenga la
habilidad `escoba`: apuntándola a menos de 3,5 m y con E / X, parado en el suelo.
- Durabilidad = segundos de vuelo (`duracion`, 30). Montar, desmontar y estar en el menú no gastan. Al agotarse se rompe,
  el jinete cae y reaparece entera en su sitio a los 30 s (`reaparece_en`). Reiniciar (R) devuelve todas.
- Bajarse a menos de 1 m del suelo posa y desmonta con su animación; más arriba se salta de la escoba y se cae. La
  escoba se queda flotando donde estaba y, pasados 10 s, baja despacio hasta quedar al alcance.
- Ajustes del vuelo (velocidades, inclinación) en `personajes/bruja/bruja.tscn`, grupo «Escoba».
- Señales `rota` y `reaparecida` para colgar efectos.

## La azada
Instancias de `objetos/azada/azada.tscn` puestas en el mapa (el nodo va a ras de suelo; en el entorno hay dos). Solo la
coge quien tenga la habilidad `azada`: apuntándola de cerca y con E / X, en el suelo. Con E / X otra vez la suelta y se
queda clavada delante, con los golpes que le quedaban. También se le cae si lo derriban.
- Aguanta 3 golpes (`golpes`); solo cuentan los que dan a alguien. Con el último se rompe y reaparece entera en su sitio a
  los 30 s (`reaparece_en`). Reiniciar devuelve todas.
- Señales `rota` y `reaparecida` para colgar efectos.

## Las pociones
Solo quien tenga la habilidad `pociones`, a pie (parado o andando) o volando. La azul, de vitalidad, está en [El pueblo](#el-pueblo). Mantener apuntar acerca la cámara al hombro
y dibuja la parábola con la marca donde caerá; lanzar solo funciona apuntando.
- La roja: lleva hasta 5 (`max_rojas`, empieza con todas) y recupera una cada 7 s (`recarga_roja`) mientras le falte
  alguna; entre tiro y tiro, 1,5 s de espera (`espera_tiro`, la barrita bajo la mira). Sin ninguna no lanza, y el aviso dice
  cuánto falta para la siguiente; en el panel, «n / 5» y una barrita con lo que lleva recuperado. Se puede elegir aunque
  no quede ninguna. Lo prueba `prueba_rojas`.
- La verde es veneno (`comun/veneno.gd`): se encuentra por las casas, lleva hasta 3 (`max_veneno`) y envenena a todos los que
  pille a 3 m menos a ella. Quita 30 de vida en 15 s (`danio_veneno`, `dura_veneno`), 2 cada segundo, sin empujar ni cortarle
  nada, y puede matar (cuenta como de la bruja). En partida no se rebaja. Otra dosis vuelve a contar, no se suma. La azul lo
  quita; con el escudo de Baltasar no entra (si ya lo llevaba, sigue); a la pareja de Cupido le duele igual. El envenenado
  echa burbujas verdes y ve su barra de vida verde, con lo que le queda.
- Se elige como las cartas de la vidente: las tres en la pantalla (`personajes/bruja/pociones/pociones_hud.gd`), con cuántas
  lleva. Las imágenes y el modelo verde los saca `hacer_pociones.py`, en la misma carpeta (Python sin nada más).
- Apuntando se anda hacia cualquier lado mirando al frente: las piernas se orientan hacia donde se va (de espaldas si es
  hacia atrás) y `torso.gd` contragira el tronco. No hay animaciones propias de andar de lado.
- Al romperse empuja las cajas (grupo `empujable`). Los efectos de la roja (`personajes/bruja/efectos_pocion.gd`, en todos
  los equipos): brasas en vuelo; al romperse, destello y luz, bola de fuego, cristales, gotas y humo; un anillo de fuego que
  se abre por el suelo hasta `radio_estallido` (lo que alcanza el daño) y una quemadura con borde de brasas que se enfría y
  se va en 4,5 s. La quemadura va donde se rompe (suelo o pared); contra un personaje, al suelo de debajo. Lo prueba
  `prueba_pocion_roja`. La azul y la verde siguen con su mancha. Más efectos se pueden colgar de la señal
  `pocion_rota(posicion, normal)` de la bruja.
- Fuerza, ángulo, espera y estallido: `personajes/bruja/bruja.tscn`, grupo «Pociones». La cámara al hombro: grupo
  «Apuntando» de `comun/camara_tercera_persona.gd`.
- La pose de apuntar, el tiro corto y el salto desde la escoba se generan al cargar (`bruja.gd`,
  `_crear_animaciones_extra`) a partir de las animaciones del `.glb`.

## Bordillos
Todos los personajes se agarran solos a los cantos que tienen delante cuando están en
el aire, ya bajando: mientras suben no, y un doble salto pedido en el mismo instante gana al agarre. Ni con Ctrl / B mantenido
ni pidiendo ir hacia atrás. Según lo alto que les quede el canto sobre los pies:

| Canto | Qué hace |
|---|---|
| hasta 0,3 m | un saltito que lo sube encima |
| hasta el 72 % de lo que alcanza colgado (el elfo y Cupido: 1,08 y 1,01 m; Baltasar: 1,35 m; Papá Noel: 1,58 m; el lobo: 1,50 m; el cazador: 1,53 m; la vidente: 1,37 m; la bruja: 1,35 m) | se encarama (animación `encaramarse`) |
| más, hasta lo que alcanza con los brazos (`canto_m` de `montaje.json` + 0,15: el elfo 1,65 m, Cupido 1,55, Baltasar 2,03, Papá Noel 2,34, el lobo 2,23, el cazador 2,13, la vidente 1,90 y la bruja 1,87) | se cuelga (`agarrarse` y luego `colgado`), sin límite de tiempo |

- **Colgado**: Espacio / A, o seguir empujando hacia la pared 0,3 s, lo sube (`subir`); Ctrl / B, o tirar hacia atrás, lo suelta.
  A / D (empujando hacia un lado, sin apenas empujar hacia la pared ni hacia atrás) lo llevan por el canto, a 0,34 m/s por cada
  metro que alcanza colgado (`Personaje.velocidad_lateral`: el lobo 0,7 m/s, el elfo y Cupido 0,5; con `"lateral_m_s"` en sus medidas
  se cambia, y 0 lo desactiva): en cada paso se vuelve a buscar el canto en el sitio
  nuevo (mismos rayos que al agarrarse) y solo se mueve si sigue habiendo uno del que colgarse, a la misma altura y en la
  misma pared; donde se acaba el muro, una esquina o algo en medio, se para. Los personajes con animaciones propias de ir de
  lado (los nueve personajes: `colgado_lateral_der` y `colgado_lateral_izq`, mano sobre mano) las ponen con
  `"lateral_anim_m_s"` en sus medidas (lo que avanza el cuerpo en un ciclo); el ritmo de la animación se ajusta a
  `velocidad_lateral()` con un `TimeScale` (`nodo_lateral` y `ritmo_lateral` de `Personaje`, para los árboles de un nodo por estado) y, al soltar A / D, vuelve a `colgado`. Los demás se deslizan con la pose de `colgado`.
  No puede hacer nada más. Cualquier golpe, o un aturdimiento, lo suelta; subiendo, si le queda menos del 40 %, acaba arriba.
  Si el canto desaparece (una barricada rota), se cae.
- **Qué vale como canto**: una pared casi vertical con suelo plano encima, sitio para las dos manos y para estar de pie arriba.
  También **los aleros de los tejados** (y de los porches): el borde de una cubierta inclinada hasta 48° (`Bordillos.TEJADO_MAX`)
  que vuela por delante, sin nada debajo, y sube alejándose (no los hastiales). Se sube al faldón, y por los faldones se anda:
  `Personaje` cuenta como suelo hasta 48° (`PENDIENTE_MAX`; los tejados del pueblo tienen de 44 a 46°). El alero de las casas
  está a unos 2,6-2,8 m: llegan todos con un salto, menos Cupido, que necesita el aletazo. No valen los personajes, las cajas y regalos sueltos (`RigidBody3D`) ni lo del grupo `sin_agarre` (puertas, rejas,
  campanas).
- **Cornisas** (grupo `cornisa`): de estas se cuelga uno aunque encima no quepa de pie, y se va de lado hasta donde haya sitio para
  subir; mientras no lo hay, el aviso dice «A / D: ir de lado». Su cara tiene que bajar al menos 0,75 m, con 0,3 m libres encima para
  las manos. Las usa la mansión.
- **Plataformas que se mueven** (grupo `plataformas_moviles`): valen como los demás cantos. El canto apunta de cuál es (`"movil"`) y el
  cuerpo va con ella, colgado y subiendo. Si lo lleva contra una pared o un suelo, o le da otra plataforma, se suelta. La física las ve un
  paso por detrás del nodo (`Bordillos.como_la_ve_la_fisica`).
- **Código**: la parte «bordillos» de `comun/personaje.gd` (fases `COLGADO` y `SUBIENDO`) y `comun/bordillos.gd` (los rayos y la
  cápsula). Subiendo, el cuerpo sigue lo que avanza el hueso `Root` de la animación, que el `AnimationTree` no le aplica al modelo
  (`root_motion_track`); mientras está en el canto, el árbol avanza a mano (`advance`) en el mismo paso de física, para que con
  pocos fps las manos no se despeguen del canto. Para dárselo a otro personaje: sus cuatro animaciones y medidas
  (`lobo-characters`, `ANIMACIONES.md`, sección 6), `_datos_trepar()` en su script y lo del árbol (ver `elfo.gd`). Lo prueba
  `prueba_bordillos`.

## Vida y golpes
Todos los personajes (`Personaje`) tienen vida (100), en el marcador como barra con números («55 / 100», abajo a la
izquierda). `recibir_golpe(danio, empuje, autor, aturde)` quita vida y suma el empuje a la velocidad (dividido por `peso`: lobo
1,8, Papá Noel 1,6, Baltasar 1,4, cazador 1,3, vidente 0,9, bruja 0,8, elfo 0,7), con un momento casi sin control; si el empuje sube, lo levanta del suelo. A 0 queda
derribado `derribado_s` (3 s) y se levanta con la vida llena. Derribado es un ragdoll (`Ragdoll.activar_personaje`; la cápsula
va siguiendo su cadera, y con ella la cámara). Al levantarse (`Personaje._salir_del_ragdoll`, `comun/derribo.gd`) elige, de
`levantarse_boca_arriba`, `levantarse_lado_izq`, `levantarse_lado_der` y `levantarse_boca_abajo`, la que empieza con la cadera más
parecida a la del ragdoll (girada en vertical lo que mejor encaje), pone el cuerpo donde ha caído (sin meterlo en paredes) y funde en
0,35 s la pose del ragdoll con la animación (`PoseCongelada`). Las traen el elfo, Cupido, Baltasar, Papá Noel, el cazador, la
vidente, la bruja y el lobo (y el albino); a un personaje que no las tenga se le funde en 0,8 s su pose con la de pie. El disfraz de elfo hace lo mismo con su
propio esqueleto. En red cada uno lo calcula por su cuenta. Lo prueba `prueba_derribo [personaje]` (empujado hacia delante, atrás, a
cada lado y contra una pared). Los ataques buscan a quién dar en el grupo `golpeables`
(`Personaje.golpeables_cerca`):

| Golpe | Daño | Empuje |
|---|---|---|
| Lobo: zarpazo | 45 | fuerte, hacia delante y en el sentido del barrido |
| Lobo: rugido | hasta 10 (según la distancia) | radial, fuerte |
| Bruja: poción roja | hasta 25 (según la distancia) | radial |
| Cazador: hachazo | 30 | hacia delante |
| Cazador: escopeta | 3,75 por perdigón (30 si dan los 8), menos de 8 m en adelante (también en partida: no se rebaja) | poco por perdigón |
| Cazador: rifle | 10 (también en partida: no se rebaja) | poco |
| Vidente: carta de daño | 12 (aturdir: 0 y 5 s aturdido) | poco |
| Papá Noel: directo de izquierda · directo de derecha · gancho de izquierda | 14 · 16 · 26 (56 el combo) | poco · poco · fuerte |
| Cupido: flecha | 12 (también en partida: no se rebaja) | nada |
| Elfo: azadazo | 15; aturde 1,5 s | poco |
| Baltasar: bastonazo · de vuelta · remate | 0 · 0 · 10 (también en partida: no se rebaja) a quien se lleva los tres seguidos, y 3 s en el suelo; aturden 0,5 s | poco · poco · fuerte, a todos los que tiene delante |

Al perder vida, el personaje **destella en rojo** (`Personaje._destello_golpe`): sube de golpe y se apaga en 0,4 s, más fuerte
cuanto más daño (de 0,55 a 1; llega a 1 con un cuarto de la vida máxima de un solo golpe). Lo pinta cada equipo por su cuenta con el
uniforme de instancia `golpe` de la luz toon (`comun/toon/toon_luz.gdshaderinc`), puesto en cada malla del modelo, así que sirve
con cualquier material toon (el del elfo también) sin tocar los materiales, que se comparten. No destella si el escudo se come el
golpe ni derribado, y sin pantalla (`--headless`) no hace nada. Lo prueba `prueba_destello`.

**Daño por caída.** El dueño mide lo que ha caído desde lo más alto que estuvo desde que pisó suelo (`_vigilar_caida`; colgado, subiendo, en la cama o con una habilidad que lo sostiene, como la escoba, se empieza de cero) y, al aterrizar, se lo dice al servidor (`Red.caida` → `recibir_caida`). Hasta `CAIDA_SEGURA` (4,5 m: un doble salto del elfo, un muro de 3 m) no pasa nada; de ahí sube en línea recta y a `CAIDA_MORTAL` (12 m) mata con la vida llena. No lo frena el escudo, no se rebaja en partida ni se comparte con la pareja, y no empuja ni aturde. Un teletransporte a un suelo más bajo no cuenta, porque hace falta haber estado en el aire. Lo prueba `prueba_caida` (y `prueba_escoba`, con la bruja). Alturas del pueblo (`medir_alturas_pueblo`, rayos en una rejilla): casi todo está por debajo de 4 m, los tejados llegan a 4-8 m y lo más alto es el mirador de la torre del reloj (11,35 m), desde donde caer deja unos 9 de vida.

`aturdir(segundos)` deja a un personaje sin poder moverse ni atacar (`esta_aturdido()`, señal `aturdido`). Lo usan el
parry de Papá Noel y el azadazo del elfo. Corta lo que estuviera haciendo (el golpe a medias no llega), y a la bruja la
tira de la escoba. La animación es el estado `aturdido`: el elfo y Baltasar la traen en su modelo y a los demás se la hace
`comun/mareo.gd` al cargar, a partir de su reposo, con el estilo de la constante `MAREO` de cada uno. Mientras dura, unas
estrellas doradas giran sobre la cabeza (`comun/estrellas_mareo.gd`, las pone `aturdir()` en todos los equipos; siguen al hueso
Head y no se ven derribado ni con el modelo escondido).

Un **escudo** (`comun/escudo.gd`) para el daño hasta gastarse: `Escudo.poner(a_quien, cuanto, segundos, autor)`. Lo puede llevar
cualquier `Personaje` y también las dianas (variable `escudo`). Mientras aguanta no entra daño ni aturdimiento, y del empuje solo
el 25 %; el golpe que lo rompe deja pasar lo que sobra. Poner otro quita el anterior. Señales `golpeado(danio)` y `acabado(roto)`.
En el marcador es la barrita dorada de encima de la vida.

El lobo es el que más pega. Valores en el grupo «Golpes» / «Armas» / «Pociones» de cada personaje y «Vida» de
`Personaje`. En el entorno hay tres dianas (`comun/diana.gd`) a la derecha del inicio, una a 40 m para el rifle, y un sparring
(`comun/diana_que_pega.gd`) que se enciende 0,55 s antes de pegar 20 de daño a quien tenga al lado, cada 2 s.

## El lobo
Nueve skins, para que en una partida de 20 cada lobo lleve la suya: pantalón de Papá Noel, bóxer de muñecos de nieve, bermudas
de galletas, calzón de elfo, peto de acebo, pijama de estrellas, pantalón de luces, calzas de punto y pantalón de regalo. Cada una
con su color y su silueta, para distinguirlas de lejos, y todas tapan (en el selector, o jugando con la rueda o la cruceta; ver
[Skins](#skins)).
- Anda a 1,55 m/s, trota a 3,6 y corre a 6 (la velocidad sale de la zancada de cada animación: `ZANCADA`). Al saltar frena
  hasta `velocidad_salto` (4,2 m/s): sin ese tope cruzaba el canal del pueblo, que solo debe cruzar el elfo.
- Física propia, encima de las animaciones: nalgas (`fisica_carne.gd`; para más o menos,
  `intensidad`; igual con todas las prendas) y patas del bóxer ancho (`fisica_perneras.gd`, solo activa con las skins de `LoboSkins.PERNERAS`).
- **Estela de las garras** (`estela_garras.gd`): al dar el zarpazo, una cinta detrás de cada garra, clara con el borde rojo, mientras
  la mano barre (0,35 a 0,54 s). Se hace en el momento con las puntas de las garras, así que sigue a la animación que haya. Ancho,
  colores y duración, en sus constantes; es igual en el albino, para que los lobos no lo distingan. Lo prueba `prueba_zarpazo`.
- **Bordillos**: se agarra, se cuelga, se sube y se encarama (ver «Bordillos»); en el canto ni zarpazos ni rugidos. Sus medidas,
  en `BORDILLOS` de `lobo.gd` (de `informe.json`); las animaciones las hace `pipeline/bordillos.py` en `lobo-characters`.
- Modelo, skins y física vienen de `lobo-characters` (`export/lobo_v43`, aunque aquí el archivo se siga llamando `lobo_v41.glb`; `skins.gd` y `fisica_*.gd` son copias de
  `godot/prueba_rig`).

## El cazador
Shooter en tercera persona con tres armas; siempre lleva una en la mano y las otras dos colgadas a la espalda (las
escopetas cruzadas y el hacha de lado bajo la mochila: copias fijas pegadas a un hueso, `ESPALDA` en `montaje.gd`). La
rueda, la cruceta izquierda / derecha o tocarla en el panel cambia de arma (la coge de la espalda a mitad de `coger_*` y
la de antes va a la espalda; en un canto, las tres a la espalda).
- **Panel de armas** (`armas/armas_hud.gd`, abajo a la derecha, como el de las pociones de la bruja): las tres, con la
  que lleva levantada y más grande, su nombre y lo que hace, y debajo «cargador / reserva». Los iconos los dibuja
  `armas/hacer_iconos.tscn` con las armas del modelo.
- **Hacha**: clic izq. / RT, hachazo (sin apuntar).
- **Escopeta** (2 cartuchos): apuntar con clic der. / LT pone la cámara al hombro (fov 50) y una mira ancha, un círculo
  del tamaño de la dispersión; disparar suelta 8 perdigones (28 m de alcance).
- **Rifle de palanca** (7 balas): mira fina (cruz) y la cámara cierra (fov 24) y se mueve más despacio; 220 m. Tras
  cada tiro acciona la palanca.
- Se dispara solo apuntando. Recargar: R / X (X solo si no hay nada que usar delante), o sola al vaciarse. La
  escopeta abre la báscula y mete los que falten; el rifle mete bala a bala y disparar o apuntar corta tras la que esté
  metiendo.
- **Munición finita**: empieza con los cargadores llenos y sin reserva; recargar gasta de la reserva (`reserva`), y sin
  reserva no recarga (avisa: «Sin cartuchos: hay paquetes por las casas»; disparar en vacío suena a clic). La reserva se
  llena con las cajas de las casas, una recarga entera cada una, hasta `recargas_maximas` (3: 6 cartuchos y 21 balas).
- **Daño**: escopeta 3,75 por perdigón (30 si dan los 8 de cerca) y rifle 10; en partida no se rebaja (`ReglasPartida.danio`).
- Apuntando anda mirando al frente como la bruja (piernas hacia donde va, `torso.gd`) y además se inclina con la
  cámara. Los tiros van al centro de la pantalla pero salen de la boca del arma (`Montaje.boca`): se mira dónde apunta
  la cámara y se tira de la boca a ese punto; si algo se cruza antes (una esquina, un poste), dan en eso, y si la boca
  ha atravesado una pared por estar pegado a ella, en la pared. Efectos (`efectos_disparo.gd`): fogonazo con luz y
  humo en la boca, el rastro de cada perdigón o bala, y donde da, chispas y polvo y un agujero que se va a los 4 s
  (solo en lo fijo: en un personaje, una diana o una caja, el chispazo). Queda la señal `disparo(origen, direccion,
  impactos)`.
- Modelo, armas y animaciones vienen de `lobo-characters` (`cazador/export/cazador_v84`); `montaje.gd`, `fisica.gd` y
  `mirada.gd` son copias de `godot/prueba_rig` (cazador.gd, cazador_camisa.gd, mirada.gd). Animaciones: piernas (reposo
  y marchas, saltos, caídas, caerse, levantarse) y, de cintura para arriba, lo que hace con el arma.
- **Bordillos**: se agarra, se cuelga, se sube y se encarama (ver «Bordillos»). Al agarrarse guarda el arma (las dos manos van
  al canto) y la vuelve a coger arriba; colgado no apunta, ni dispara, ni recarga. Medidas en `BORDILLOS` de `cazador.gd`.

## La vidente
Lanza cartas: shooter en tercera persona, como el cazador.
- Apuntar con clic der. / LT pone la cámara al hombro (fov 52) y la mira en cruz; aparece la carta en la mano, junto a
  la mejilla. Clic izq. / RT lanza la elegida recta (30 m/s, sin caída) al centro de la pantalla: se clava donde da y
  se queda pegada a lo que tiene clavado (8 s; como mucho 24 clavadas). Solo apuntando. Una carta cada 0,42 s como
  mucho; pulsar antes de tenerla en la mano la deja pedida.
- **Mazo** (`personajes/vidente/mazo/`): una mano de hasta 10 cartas que se gastan (no se reponen solas). Empieza con 5,
  al anochecer le llegan 2 (CicloDia llama a `nueva_noche()`, grupo «nueva_noche») y por las casas hay 4 sueltas al día
  (`Reparto.cartas`, Hallazgo `&"carta"`; no salen en las casas difíciles). Cada carta nueva sale al azar
  (`Mazo.PROBABILIDAD`):

  | Carta | % | Al clavarse |
  |---|---|---|
  | Daño | 35 | quita 12 (`danio_carta`) y empuja |
  | Resbalón (el plátano) | 20 | ragdoll 3 s (`resbalo_s`, `Personaje.resbalar`): no pierde vida, le siguen dando y se levanta con la que tenga; si llega a 0, es un derribo de verdad. Con escudo de Baltasar, nada |
  | Aturdir | 20 | aturdido 5 s (`aturdir_s`); la guardia de Papá Noel y el escudo lo paran |
  | Teletransporte | 13 | ella aparece al pie de donde da, de su lado (`sitio_teleporte`, donde quepa); en un personaje en pie, se cambian de sitio (`Personaje.teletransportar`, en red lo mueve su dueño: `Red.efecto`) |
  | Revelación | 12 | lo que era la bola: solo ella lo ve como es (ReglasPartida), sale humo encima y a él se le avisa |

  Lo que hace cada una lo decide su dueña al clavarse (`_al_clavar`); en vuelo todos ven el dorso y en las copias de la
  red la mano solo vale por cuántas hay. Caras de las cartas (diseños preliminares, 256 × 452): las dibuja
  `mazo/hacer_cartas.py`. Efectos y sonidos: los de la carta, más el destello del teletransporte (`EfectosCarta.teleporte`,
  sonido `teleporte`) y el sonido `resbalon`. Lo prueba `prueba_mazo`.
- **El mazo en la pantalla** (`mazo/mazo_hud.gd`, lo pone el Marcador con `Personaje.panel_hud()`, solo a quien la juega):
  abajo a la derecha, las cartas en abanico con su cara; la elegida, levantada, más grande y con un borde de su color, y
  encima su nombre y lo que hace. Rueda / cruceta ←→ cambian la elegida; en el móvil, tocándola.
- Apuntando anda mirando al frente, como el cazador (`torso.gd`).
- Ropa que casi flota (`montaje.gd`, `FLOTAR` y `SIMULADORES`): falda con sus paños y el cinto colgante, capa con las
  caídas, capelina, bordes de la capucha y trenzas, con poca gravedad y poco arrastre; al correr la capa y las trenzas
  vuelan y la falda y la capucha se mueven poco. Un plano en el suelo hace que no lo atraviesen al caerse.
- La vela (por las casas: la salva de noche fuera de la cama) y la bola de cristal (ya no se usa: la sustituye la carta de
  revelación) están montadas en las palmas y ocultas: `accesorio("bola" | "vela", true)` y `punto_efecto(...)`.
- Señales `carta_lanzada(carta)` y `carta_clavada(posicion, normal, quien)` para colgar efectos.
- **Efectos de las cartas** (`personajes/vidente/efectos_carta.gd`, en violeta, lavanda y plata, los colores de la carta):
  en vuelo, una estela fina de cara a la cámara (unos 3 m, se va en 0,11 s) y unas chispitas; al clavarse, un chispazo
  con copos y un círculo de runas que se abre pegado a la superficie y se apaga en 0,45 s (en un personaje, sin runas y
  el chispazo más grande); al desvanecerse a los 8 s, una voluta de humo. Se ven en todos los equipos. Colores, tamaños y
  tiempos, en sus constantes. Lo prueba `prueba_cartas`.
- Modelo, carta, bola, vela y animaciones vienen de `lobo-characters` (`vidente/export/vidente_v18` y
  `vidente/export/accesorios`). Animaciones: piernas (reposo y marchas, salto, caída, caerse, levantarse) y, de cintura
  para arriba, apuntar y lanzar la carta.
- **Bordillos**: se agarra, se cuelga, se sube y se encarama (ver «Bordillos»); colgada no apunta ni lanza cartas. Medidas en
  `BORDILLOS` de `vidente.gd`.

## Papá Noel
Boxeador, cuerpo a cuerpo. El segundo más grande después del lobo. Skins: sin camisa y con chaqueta (en el selector, o
jugando con la rueda o la cruceta).
- **Combo**: clic izq. / RT. Directo de izquierda, directo de derecha y gancho de izquierda, que es el que manda lejos.
  Pulsando seguido se encadenan; si se para, el siguiente vuelve a ser el primero. Parado pega de cuerpo entero y da un
  paso adelante; en marcha, de cintura para arriba sin frenar.
- **Guardia**: clic der. / LT, mantenido. De frente (75° a cada lado) pasa el 20 % del daño y el 35 % del empuje, y no lo
  levanta del suelo; por la espalda entra todo. Se anda hacia cualquier lado mirando al frente (`torso.gd`). No se gasta.
  Lo para todo: tampoco lo aturde la azada del elfo.
- **Parry**: si el golpe llega en los 0,2 s siguientes a cubrirse. No hace daño, y quien lo ha dado a menos de 3,2 m sale
  empujado y queda aturdido 0,9 s. Los tiros y las cartas solo se desvían. Machacar el botón no vale: tiene que haber
  0,5 s entre una pulsación y otra.
- Valores en `papanoel.gd`, grupos «Golpes» y «Guardia». Señales `punetazo(cual, posicion, alcanzados)`,
  `golpe_parado(posicion, autor)` y `parry_hecho(posicion, autor)` para colgar efectos y sonidos.
- Física de la barba, la punta del gorro con el pompón y el faldón: `montaje.gd` con `modelo/fisica.json`. `AJUSTES` la
  retoca sin volver a exportar el modelo.
- **Bordillos**: se agarra, se cuelga, se sube y se encarama (ver «Bordillos»), con lo que tenga en las manos (la guardia y
  el combo se cortan). Subir le lleva 1,5 s: es el que más pesa.
- Modelo y animaciones vienen de `lobo-characters` (`papanoel/export/papanoel_v14`).

## El elfo
El más bajito (1,43 m sin el pelo; cápsula de 1,45 m) y el más rápido. Corre, da volteretas y, si encuentra una azada, la
usa: quita 15 de vida y aturde. Todos los valores están en el inspector de `personajes/elfo/elfo.tscn` (`elfo.gd`):

| Grupo | Qué se ajusta (valor de ahora) |
|---|---|
| Marchas | andar 0,96 · trotar 2,3 · correr 4,2 · esprintar 6,5 m/s. Los pies no patinan aunque se cambien |
| Estamina | barra 100 · gasto al esprintar 22/s · recupera 16/s tras 0,8 s sin gastar · vaciada, no esprinta hasta el 20 % y parado jadea hasta el 50 % |
| Doble salto | sube 1 m · pide el 25 % de la barra (`doble_salto_umbral`) · gasta el 25 % (`doble_salto_coste`) |
| Azada | quita 15 de vida (`danio_azada`) · aturde 1,5 s (`aturdimiento`) · empuje 2,5 m/s · alcance 1,9 m · 45° a cada lado |

- **Barra de estamina**: verde, encima de la vida, con una raya donde empieza a haber para la voltereta; naranja cuando se ha
  quedado sin aliento. La enseña `marcador.gd` a quien redefina `barra_estamina()`.
- **Voltereta**: una por salto, hacia delante. Puede cambiar de rumbo en el aire.
- **Azadazo**: parado, de cuerpo entero con un paso adelante; en marcha, de cintura para arriba sin frenar.
- **La azada en la pantalla** (`personajes/elfo/azada/azada_hud.gd`, lo pone el Marcador con `panel_hud()`): abajo a la
  derecha, como las armas del cazador. Sin azada, apagada y con lo que hay que hacer para tener una; con ella, levantada, con
  lo que hace y una muesca por cada golpe que aguanta (llenas las que le quedan). El icono lo dibuja `azada/hacer_icono.tscn`.
- **Efectos** (`efectos_azada.gd`, con las piezas comunes de `comun/efectos.gd`): una estela dorada y verde detrás de la chapa mientras baja (de 0,20 a 0,38 s del
  azadazo, cuando va a más de 20 m/s), una nube de nieve con terrones donde cae, aunque no dé a nadie, y un chispazo con un
  anillo dorado en cada uno al que da. Salen en todos los equipos. Lo prueba `prueba_azada`.
- **Colores**: no hay ninguna textura de color. Las texturas solo dicen qué zona es cada cosa (tela, remiendo, hilo, ojeras...),
  el relieve y la rugosidad; los colores salen de un recurso `PaletaElfo`. Para hacer otro elfo: duplicar un `.tres` de
  `personajes/elfo/skins/`, cambiar los colores en el inspector y apuntarlo en `skins` de `ficha.tres`. `materiales` cambia
  un material entero y `rugosidad` su brillo. Desde código:
  ```gdscript
  elfo.paleta = load("res://personajes/elfo/skins/azul.tres")
  elfo.paleta = elfo.paleta.duplicate(); elfo.paleta.chaleco = Color.RED; elfo.repintar()
  elfo.poner_gorro(false)     # el pelo de la coronilla sale solo sin gorro
  ```
- **Física** del gorro con el cascabel, el faldón, los bajos del chaleco y los del pantalón: `montaje.gd` con
  `modelo/fisica.json`. `AJUSTES` la retoca sin volver a exportar el modelo y `ESTELA` es el aire al correr.
- Señales `azadazo_dado(posicion, alcanzados)`, `azada_cogida(azada)`, `azada_soltada`, `voltereta(posicion)` y `agotado`
  para colgar efectos y sonidos.
- **Bordillos**: se agarra, se cuelga, se sube y se encarama (ver «Bordillos»). Mientras, la azada no se ve.
- Modelo, azada y animaciones vienen de `lobo-characters` (`elfo/export/elfo_v8`). Al reexportar:
  `python juego/a_godot.py C:/ruta/a/wolf-party`, desde `elfo/`.

## Baltasar
El protector de la temporada navideña. Skins: con corona y sin corona (la corona y el velo se quitan juntos).
- **Bastonazo**: clic izq. / RT. Barre de lado a lado y da a todos los que tenga delante (2,7 m, 80° a cada lado). No quita vida:
  aturde 0,5 s y empuja. Pulsando seguido encadena hasta tres (el de vuelta y el remate). Parado pega de cuerpo entero; en marcha,
  de cintura para arriba sin frenar.
- **Remate**: a quien le dan los tres golpes seguidos del combo le quita 10 de vida (`danio_remate`) y lo deja 3 s en el suelo hecho
  un ragdoll (`derribo_remate`). Al tirar a alguien tarda 5 s en volver (`recarga_remate`, sale en el marcador); mientras, el combo
  es de dos. Los primeros golpes empujan poco (`empuje_1`) para que lleguen los siguientes, y el último del combo, mucho
  (`empuje_ultimo`). Un golpe parado por la guardia de Papá Noel no cuenta, y con escudo no se cae.
- **Escudo**: clic der. / LT, mantenido, para apuntar (cámara al hombro); el aliado que está más cerca de la mira, a menos de 18 m
  y sin nada en medio, queda señalado con un aro dorado. Clic izq. / RT se lo pone; si no hay nadie señalado, se lo pone él.
  Aguanta 60 de daño, dura 6 s y tarda 10 s en recargarse. De momento no hay equipos: «aliado» es cualquiera.
- **Efectos** (`efectos_baltasar.gd`, con los colores del escudo): una estela dorada con el borde morado detrás de la cabeza del
  bastón mientras barre (de 0,26 a 0,46 s del bastonazo y de 0,13 a 0,35 s del de vuelta, cuando va a más de 18 m/s); un
  chispazo dorado en cada uno al que da, mayor cuanto más avanza el combo; y el escudo para un aliado vuela como un escudito de oro con
  fondo morado y una estrella, que late, alumbra y deja una cola de chispas. Al llegar, o al ponérselo él mismo, un destello
  de dos aros y chispas que suben. Salen en todos los equipos. Lo prueba `prueba_baltasar_efectos`.
- Valores en el inspector de `personajes/baltasar/baltasar.tscn` (`baltasar.gd`). Señales `bastonazo_dado(cual, posicion, alcanzados)`,
  `escudo_lanzado(a)` y `escudo_puesto(escudo)` para colgar efectos y sonidos.
- **Física** de las faldas (12 cadenas) y la capa (9): `montaje.gd` con `modelo/fisica.json`. `AJUSTES` la retoca sin volver a
  exportar el modelo y `ESTELA` es el aire al correr. La falda va rígida a propósito: más suelta, asoma la rodilla al correr.
- Modelo, bastón y animaciones vienen de `lobo-characters` (`baltasar/export/baltasar_v5`). Al reexportar:
  `python juego/a_godot.py C:/ruta/a/wolf-party`, desde `baltasar/`.

## Cupido
- **Flechas**: clic der. / LT para apuntar y clic izq. / RT para disparar. Cada una quita 12 de vida (`danio_flecha`). La primera
  deja esperando a quien le da y la segunda, a otro antes de 5 s (`espera_segunda`), los enamora. Lleva hasta 20
  (`max_flechas`), empieza con 7 (`flechas_al_empezar`) y encuentra más por las casas en haces de 5 (`por_hallazgo`).
- **Enamorados** (`comun/vinculo.gd`): el daño que recibe uno se lo lleva también el otro, el de las flechas incluido (el de caída,
  no). No se pasa con el tiempo: dura hasta que Cupido enamora a otra pareja (solo tiene una, `enlace`) o uno de los dos muere.
- **Efectos** (`efectos_cupido.gd`, con las piezas comunes de `comun/efectos.gd`): la flecha deja una cola de chispas rosas y
  al clavarse salta un chispazo rosa. Al enamorar, un corazón late sobre cada uno con un aro y corazoncitos; al romperse el
  vínculo, un corazón partido en dos que cae. Estos dos solo los ve quien ve el hilo (`ReglasPartida.ve_vinculo`). El aletazo
  echa un soplo de aire y plumas, y al planear se le van soltando plumas de las alas. Lo prueba `prueba_cupido_efectos`.
- Lo prueba `prueba_cupido`.

## La partida en red
Desde «Wolf Party en red» (`red/sala_red.gd`) se crea una sala o se entra en una. Cada sala tiene un código de 6 letras:
- **Pública**: sale en «Partidas en tu red» a los que estén en la misma red (`red/salas_lan.gd`, anuncios por UDP en los
  puertos 7778-7785). **Privada**: no sale; se entra con el código (en la misma red basta el código; desde fuera, la IP del
  anfitrión y el código, y el anfitrión tiene que abrir el puerto 7777 en su router).
- **Por internet** (pestaña «Por internet»): todos se conectan por WebSocket al Backend de Render (el mismo servidor del
  modo clásico, `ServidorLobo.servidor`), que reenvía los paquetes (`red/peer_repetidor.gd` y
  `Backend/src/wolfparty/relay.ts`). Nadie abre puertos. Las públicas salen en «Partidas en internet»
  (`red/salas_internet.gd`); a las privadas se entra con el código. El plan gratis de Render se duerme tras 15 min sin
  uso: la primera conexión puede tardar hasta un minuto. Por internet se manda la mitad de veces por segundo.
- El anfitrión elige el mapa (`mapas/mapas.gd`: el pueblo o la mansión) y qué roles especiales entran (vidente, Cupido, Baltasar, bruja, Papá Noel, cazador y lobo albino) y
  empieza con 3 jugadores o más. El servidor reparte: lobos según los jugadores (3-5: 1 · 6-8: 2 · 9-12: 3 · 13-15: 4 ·
  16-20: 5), los especiales que quepan en el resto (al azar si no caben todos) y los demás, elfos. Nadie elige personaje
  (`--personaje` solo para las pruebas).

- **Bots** (`red/bot.gd`): el anfitrión pone o quita bots en la sala (− / +) y cuentan como jugadores para el reparto.
  Los lleva su equipo con un mando virtual (`comun/mando_virtual.gd`, `Personaje.mando`) por una malla de navegación que
  se hace al empezar (`red/nav_bots.gd`). Solo saben lo que sabría un jugador con su rol (los lobos creen que el albino
  es uno de ellos; los del pueblo, solo de quien han visto delatarse). De día pasean; los del pueblo se van a una cama
  antes de anochecer y se levantan al amanecer. Si les pegan se defienden (Papá Noel, Baltasar, el cazador con el
  hacha y los lobos) o huyen (los demás, o con poca vida); los del pueblo cuentan en el chat al lobo que descubren y
  los que pelean van a por él. El lobo acecha a su presa al caer la tarde, caza de noche (se reparten las presas) y de
  día embosca a quien esté solo y sin testigos; el albino caza lobos de noche. En las votaciones, el pueblo vota a los
  lobos que conoce o a quien le ha pegado, y los lobos, todos al mismo. No usan las habilidades especiales de su rol.

- **Controles táctiles** (`comun/controles_tactiles.gd`, autoload Tactil): en Android, joystick a la izquierda,
  arrastrar para la cámara y botones (Acción, Acción 2, Saltar, Usar, Correr, Menú; Arma y Recargar del cazador,
  Bajar de la bruja). Solo durante el juego; en los menús el dedo hace de ratón. En el escritorio: `--wp-tactil`.

Al empezar sale una pantalla de carga (`interfaz/pantalla_carga.gd`) hasta que han cargado todos. Encima de los demás se ve
su nombre en su color. Las reglas van en `red/reglas_partida.gd`:
- Se empieza por las entradas del mapa (cuatro en el pueblo, ocho en la mansión), al azar y repartidos: ninguna tiene más de uno que otra.
- Todos se ven como elfos. Quien ve a otro usar algo de su rol lo ve desde entonces como es (se ha delatado ante él,
  y al delatado se le avisa); los demás lo siguen viendo disfrazado. Los lobos se ven entre ellos.
- **Noche**: al anochecer muere quien no esté tumbado en una cama, menos los lobos, la vidente o Papá Noel con vela (se
  gasta) y el último al que Baltasar (vivo) le ha puesto el escudo. De noche no se sale de la cama a propósito y el que
  duerme no ve nada. Si de noche un lobo mata a alguien (menos el albino a un lobo), a los 3 s se hace de día.
- **Votación** (`red/votacion.gd`): un elfo que da con la azada a la campana de la torre del reloj abre una votación, de
  día y una vez al día. Durante 60 s (o hasta que voten todos los vivos) el reloj se para, nadie se mueve y sale un chat
  y la lista de los vivos. El más votado muere; con empate, o si gana «Nadie», no se echa a nadie.
- **Minimapa** (`red/minimapa.gd`): arriba a la izquierda, el pueblo desde arriba y un punto por jugador vivo, del
  color de su nombre (el propio, una flecha). M (o el botón «Mapa» en el móvil) lo agranda. Los lobos y el lobo albino
  ven con un aro rojo a quien ven como lobo (lo mismo que en el pueblo); los demás no, salvo a quien se haya delatado
  ante ellos. De noche, durmiendo, no se ve.
- **Morir y volver** (`ReglasPartida._ha_muerto`, `_ha_vuelto`): nadie queda eliminado.
  - Quien muere espera `ESPERA_S` (30 s) y vuelve con toda la vida por una de las cuatro entradas del pueblo, al azar (el final
    de las calles sur, este, norte y oeste: `PartidaRed.entrada`). Cada vez se espera el doble que la anterior, hasta
    `ESPERA_TOPE` (2 min): 30 s, 1 min, 2 min, 2 min… Con la votación abierta la cuenta se para.
  - Mientras, mira a los que siguen vivos. Sigue hablando por el chat (el general y, si es de la manada, el de los lobos), pero no
    vota ni escribe en la votación. De noche no ve nada (salvo los lobos y el albino): si no, volvería
    sabiendo quién andaba por el pueblo.
  - Se dice quién ha muerto, no lo que era, y vuelve disfrazado. Solo lo ve como es quien ya lo hubiera descubierto.
- **La estrella del mirador** (`red/objetivos.gd`, nodo `Objetivos` de las reglas):
  - Al empezar y cada amanecer, si no hay ninguna en juego, aparece una estrella en el mirador de la torre del reloj a la
    que se llega por los tejados. Se ve de lejos por una columna de luz.
  - La coge cualquiera, lobos incluidos (E / X), y se le ve encima mientras la lleva. Los golpes no se la quitan.
  - Es una vida de más: si muere, sea por lo que sea, se gasta y a los `ESTRELLA_S` (2 s) se levanta con toda la vida donde ha
    caído o, si ahí no se puede estar de pie, en el sitio más cercano donde sí. Esa muerte no cuenta para nadie ni alarga la
    espera de la siguiente.
- **Salvar la Navidad**:
  - En partida, por las casas hay `Reparto.adornos` (5) adornos al día: bolas de Navidad de colores (`Hallazgo`, tipo
    `adorno`). Cualquiera menos los lobos los coge, de uno en uno, y se le ve encima. El albino también: es del pueblo.
  - Se cuelgan en el árbol gigante de la plaza (E / X a su lado). El reloj enseña cuántos hay.
  - En la mansión hay además un racimo que vale por tres (ver los premios de los escondites, en «La mansión»).
  - Si a quien lleva uno le dan un golpe, o muere, se rompe. Los lobos rompen de un zarpazo los que están en las casas.
- **Ganar** (`ReglasPartida._mirar_victoria` y `ganar`):
  - **Los lobos**, cuando han matado a gente del pueblo el doble de veces (`VECES`) que gente tenía el pueblo al empezar: con 6
    del pueblo, 12 muertes. Solo cuentan las que hace un lobo, no la noche, la votación, las caídas ni otro del pueblo.
  - **El pueblo** (con el albino), con `Objetivos.META` (12) adornos en el árbol o cuando ha cazado lobos el doble de veces que
    lobos había: con 2, 4. Cuentan los que mata alguien del pueblo y los que echa la votación.
  - **Los enamorados**, con Cupido, si son de bandos distintos y en algún momento solo quedan ellos en pie.
  - Si se van de la partida todos los de un bando, gana el otro.
  - El reloj enseña las dos cuentas, pero solo se ponen al día al amanecer: con cada muerte, se sabría lo que era el muerto.
  - Sale quién ha ganado y por qué, lo que era cada uno (★ los que ganan) y cuántas veces ha muerto, y a los 10 s todos vuelven
    a la sala.

## Sonido
Provisional, pero cada cosa suena a lo que es. Efectos y música, sin voces.
- **Música** (`comun/sonido/musica.gd`, `Sonidos.musica.poner(sitio)`): en los menús y de día, `Beneath_the_Pine_Boughs` (en
  la partida, más floja); de noche, `Bitter_North`, desde el segundo 10,5 (antes casi no se oye). Se cruzan poco a poco; la
  cambia `Ambiente` con la hora. Qué tema y a cuántos dB va en cada sitio, en `SITIOS`.
- **Volúmenes** (en las opciones, pestaña *Sonido*): general, música, efectos y ambiente, uno por bus. Se guardan en
  `user://sonido.cfg` (`Sonidos.volumen`, `poner_volumen`, `guardar_volumenes`).
- **Dónde está**: `sound/efectos/<origen>/<nombre>/NN.ogg`, varias variantes de cada uno, y `sound/efectos/catalogo.json`.
  Los hace `sound/herramientas/hacer_efectos.py` (Python con numpy, scipy y soundfile, y ffmpeg si está); con `--meta <carpeta ogg
  del Oculus Audio Pack 01>` hace también los de `meta/`. Siempre salen iguales (semilla fija).
- **Dos orígenes**: `sint/`, sintetizados por nosotros, y `meta/`, hechos con grabaciones del «Oculus Audio Pack 01» de
  Oculus VR (CC BY 4.0, repo `facebookincubator/meta-open-sound`) mezcladas con capas sintetizadas. Si están los de `meta/`
  suenan esos. **Para quitarlos basta con borrar `sound/efectos/meta/`**: el juego usa entonces los sintetizados y el
  crédito del menú principal desaparece solo. Mientras estén, ese crédito tiene que salir (lo pide la licencia).
- **`Sonidos`** (autoload, `comun/sonido/sonidos.gd`): `Sonidos.tocar(nombre, donde, volumen_db, tono, sigue)`. En 3D,
  bus «Efectos», cada vez una variante distinta de la anterior y un ±4 % de tono al azar; `ALCANCE` dice hasta dónde se
  oye cada familia.
- **Pasos** (`comun/sonido/sonido_cuerpo.gd`): suenan cuando un pie (`LeftFoot`/`RightFoot`) baja al suelo después de
  levantarse (medido sobre el modelo), andando o corriendo; así van con la animación y suenan igual en las copias de la red, sin mandar nada.
  `paso_<pie>_<suelo>_<andar|correr>`. El pie es `pie_sonido` de cada personaje: `pezuna` (los lobos: golpe duro de
  pezuña), `bota_pesada` (Papá Noel, cazador), `bota` (Baltasar, vidente), `tacon` (bruja), `zapatito` (elfo, Cupido).
  Volumen y tono van con `peso`: el lobo retumba, el elfo apenas se oye.
- **Suelos** (`comun/sonido/suelos.gd`): nieve, piedra, madera, tejas o hielo, mirando qué hay debajo: el grupo «hielo»;
  el terreno del pueblo es nieve o adoquines según su mapa (`terreno.png`, canal R); en las casas, tejas si está inclinado
  y madera si no; las piezas del pueblo, por su escena (`POR_PIEZA`); lo demás, piedra.
- **Otros**: `saltar_<suelo>` al despegar, `aterrizar_<pie>_<suelo>` al caer, `agarrar` y `trepar` en los bordillos,
  `golpe_debil|medio|fuerte` según lo que quita el golpe, y `caida_cuerpo_<suelo>` cuando el ragdoll da contra el suelo.
  Se cuelgan de `Personaje._sonar_estado` (los estados que ya viajan por la red) y `_sonar_golpe`.
- **Lo de cada personaje** (`sound/herramientas/efectos_personajes.py`): suena con `Personaje.sonar(nombre, donde,
  extra_db, del_cuerpo, sigue)`, colgado de lo que ya se hace en todos los equipos (los métodos de `metodos_red`), así que
  también se oye en red. Quien hace la acción suena con su arma, el aire o la magia; quien la recibe, con `golpe_*`.
  - Lobo: `zarpazo` (silbido y garras), `rugido` (crece hasta la boca abierta) y `rugido_onda` (el empujón).
  - Bruja: `pocion_lanzar`, `pocion_roja` (cristal, líquido y explosión pequeña), `pocion_azul` (cristal y brillo que
    cura), `escoba_montar` y `escoba_bajar`.
  - Cazador: `disparo_escopeta`, `disparo_rifle` (con eco de monte), `recargar_abrir`, `cartucho`, `recargar_cerrar`,
    `coger_arma` y `hachazo`.
  - Cupido: `aletazo` (su doble salto), `arco`, `flecha_clavada` y `enamorados` (en los dos).
  - Elfo: `voltereta` (su doble salto) y `azadazo`.
  - Papá Noel: `punetazo`, `punetazo_fuerte` (el tercero), `parada` y `parry`.
  - Vidente: `carta_lanzar`, `carta_clavada` e `inspeccion` (flojo, que no la delate de lejos).
  - Baltasar: `bastonazo`, `bastonazo_da` (si da a alguien), `escudo_lanzar`; el escudo (`comun/escudo.gd`):
    `escudo_puesto`, `escudo_golpeado`, `escudo_roto` y `escudo_fin`.
  - Todos: `beber` y `curar` (la bruja y `Bebedor`), y `aturdido` (`Personaje.aturdir`).
- **El pueblo** (`sound/herramientas/efectos_pueblo.py`): `puerta_abrir` y `puerta_cerrar` (al llegar al marco; al
  volver a empezar se cierran sin sonar), `campana_torre` y `campana_pequena` (un tañido al darles y otro cada vez que el
  balanceo llega a un lado, más flojo según se paran), `reja_subir`, `reja_bajar` y `reja_golpe` (al llegar abajo),
  `barricada_golpe`, `barricada_rota` y `barricada_montar`, `hielo_resbalar` (`SonidoCuerpo`: en el hielo, deprisa, al
  frenar o torcer), `recoger`, `recoger_pocion`, `recoger_flechas`, `cartucho` (las cajas de munición; `Hallazgo`),
  `hallazgo_roto`, `azada_rota`,
  `reaparecer` y `cama`.
- **Bucles** (`bucle_*`, una pieza que empalma consigo misma; `Sonidos.bucle(nombre, sigue, volumen_db, donde)`): el
  ambiente (`comun/sonido/ambiente.gd`, lo pone el pueblo: `bucle_dia` y `bucle_noche`, que se funden en una hora
  alrededor de AMANECE y ANOCHECE, en el bus «Ambiente»), el tic tac de la torre (`bucle_reloj`) y el viento de la escoba
  (`bucle_escoba`, más fuerte y agudo cuanto más deprisa vuela).
- **La partida en red** (`sound/herramientas/efectos_partida.py`; suenan con `Sonidos.avisar(nombre)`): igual en todas partes y
  solo en el equipo al que le toca, así que no delatan a nadie. Van con los avisos de `ReglasPartida` (`_avisar(texto, son)`) y
  con `Votacion`: `partida_empieza` (quién eres), `partida_aviso`, `partida_aviso_noche` (faltan 30 s), `partida_cuenta` (los
  últimos 5 s antes de la noche y 10 de la votación), `partida_anochecer`, `partida_amanecer`, `partida_delatado` (te han
  visto), `partida_descubres` (has visto tú), `partida_muerte`, `partida_votacion`, `partida_voto`, `partida_echado`,
  `partida_nadie`, `partida_ganar` y `partida_perder` (con la música callada). Son todos sintetizados.
- **Los menús** (`sound/herramientas/efectos_menu.py`; `SonidosMenu`, que está en `Sonidos.menu`): se engancha solo a cada
  botón, casilla, campo y barra, así que un menú nuevo suena sin hacer nada. `menu_mover`, `menu_aceptar`, `menu_volver` (los
  botones de `VUELVEN` y Esc), `menu_marcar`, `menu_desmarcar`, `menu_error`, `menu_entra` y `menu_sale` (alguien entra o se
  va de la sala). Solo suena lo que hace el jugador, no el foco que pone el juego, y uno por fotograma (`ORDEN`). Para que un
  botón suene a otra cosa, o a nada: `set_meta(&"son", &"menu_volver")` o `&""`.
- Para añadir uno: una función en `hacer_efectos.py`, `efectos_personajes.py`, `efectos_pueblo.py`, `efectos_partida.py` o
  `efectos_menu.py` (y en su `familias()`),
  `python3 sound/herramientas/hacer_efectos.py --meta <carpeta> --solo <nombre>`, `godot --headless --path . --import`,
  y `sonar(&"nombre", ...)` donde toque.

## Pruebas
```bash
GODOT=/ruta/a/godot pruebas/automaticas/prueba_clasico.sh   # modo clásico contra el Backend en local (necesita Node)
```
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
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cazador.tscn -- /ruta/para/fotos   # y secuencias para GIFs
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_tiros.tscn -- /ruta/para/fotos   # de la boca, daño, efectos, cajas y panel
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_armas_espalda.tscn -- /ruta/para/fotos   # vale con --headless
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_vidente.tscn -- /ruta/para/fotos   # y secuencias para GIFs
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_papanoel.tscn -- /ruta/para/fotos   # y secuencias para GIFs
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_elfo.tscn -- /ruta/para/fotos   # y secuencias para GIFs
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_baltasar_efectos.tscn -- /ruta/para/fotos   # la estela del bastón, el chispazo, el escudito que vuela y el destello; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cupido_efectos.tscn -- /ruta/para/fotos   # la cola de la flecha, los corazones, el corazón roto, el aletazo y las plumas al planear; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_objetivos.tscn -- /ruta/para/fotos   # la estrella del mirador, las entradas por las que se reaparece, los adornos y el árbol (sin red); vale con --headless
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_premios.tscn   # los premios de los escondites de la mansión: el sorteo, la segunda estrella, el racimo y el chocolate
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_azada.tscn -- /ruta/para/fotos  # la azada en la pantalla, la estela, el golpe y las estrellas del aturdimiento; vale con --headless
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_baltasar.tscn -- /ruta/para/fotos   # y secuencias para GIFs
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_bordillos.tscn -- /ruta/para/fotos   # con --headless, sin fotos y en segundos
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_aturdido.tscn -- /ruta/para/fotos   # todos los personajes
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cupido.tscn   # las flechas, los enamorados y el haz; con ventana y una carpeta, fotos
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_zarpazo.tscn -- /ruta/para/fotos   # la estela de las garras del lobo; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_cartas.tscn -- /ruta/para/fotos    # los efectos de las cartas de la vidente; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_pocion_roja.tscn -- /ruta/para/fotos    # los efectos de la poción roja; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_rojas.tscn -- /ruta/para/fotos    # cuántas rojas lleva la bruja y cómo las recupera; vale con --headless
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mazo.tscn -- /ruta/para/fotos      # el mazo de la vidente: la mano, elegir, los cinco tipos y el mazo en la pantalla; vale con --headless
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_skins.tscn -- /ruta/para/fotos
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_camara.tscn   # la cámara no choca con los demás jugadores y sí con las paredes
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_pueblo.tscn -- /ruta/para/fotos   # el mapa entero; solo=camas,tejados para una parte
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_toon.tscn -- /ruta/para/fotos   # todos, de día, al ocaso y de noche; "antes" sin toon, solo=lobo,bruja, horas=10,0
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ropa_mov.tscn -- /ruta vidente 0 -1   # cuánto se mete la ropa en el cuerpo corriendo y girando; "sin" sin RopaColisiones, "fotos" del giro, "direcciones" fotos en 8 direcciones, "giros"
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_caida.tscn   # el daño por caída (1,5, 4, 8 y 15 m) en los nueve personajes
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_destello.tscn -- /ruta/para/fotos lobo,elfo   # el destello rojo al perder vida: fotos antes, en el golpe y después
```
```bash
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_ropa.tscn -- /ruta/para/fotos vidente   # la ropa con el aire de cada lado, de lado, espalda y frente
```
```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_sonido.tscn -- /ruta lobo,bruja,elfo   # pasos (ritmo, pie, suelo), saltar, aterrizar, golpes, el cuerpo al caer derribado, resbalar en el hielo, subirse a un tejado y volver, y lo de cada personaje
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_sonido_pueblo.tscn   # puertas, campanas, reja, barricada, recoger y romper, cama, reloj y ambiente
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_musica.tscn -- /ruta/para/fotos   # la música de cada sitio, los controles de volumen en los tres menús y los avisos
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_menus.tscn   # lo que suena en cada menú, y al entrar y salir alguien de la sala
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mapas.tscn   # elegir mapa en el menú, jugar, pasar de uno a otro y volver
godot --path . res://pruebas/automaticas/prueba_opciones.tscn -- /ruta/para/fotos   # las opciones: pestañas, listas, cada modo de pantalla y cada resolución
```
Las pruebas con ventana pueden fallar si se usa el ordenador mientras corren (al perder el foco se sueltan las teclas).

La segunda graba lo que hace el lobo fotograma a fotograma ante la misma partitura: se compara el JSON de antes y de
después de un cambio.

```bash
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mansion.tscn -- solo=malla,andar quien=lobo   # la mansión: a toda sala se llega sin saltar
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mansion.tscn -- solo=moviles quien=bruja      # también agarres (a las móviles, y choques con ellas), cornisas, saltos, camas, mono (corre al azar) y reloj; con parte=1/3 se reparten entre procesos
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_partida_mansion.tscn      # lo que necesita para una partida: entradas, hora, objetivos y por dónde andan los bots; solo=entradas,hora,objetivos,bots
godot --path . --rendering-method mobile res://pruebas/automaticas/planos_mansion.tscn      # hace los planos del minimapa
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_objetos_mansion.tscn      # los objetos al azar de la mansión: sitios, reparto y recogerlos; con "-- arreglar" cambia los que ya no valen y con "-- buscar" los elige todos otra vez
godot --headless --path . --fixed-fps 60 res://pruebas/automaticas/prueba_puertas_mansion.tscn -- parte=1/3      # las puertas de la mansión, una por una
godot --path . --fixed-fps 60 res://pruebas/automaticas/prueba_mansion.tscn -- solo=fotos /ruta/para/fotos
godot --path . --resolution 960x540 res://pruebas/automaticas/fotos_mansion.tscn -- /ruta/ entrada salon2      # fotos rápidas del arte; en el script, cómo pedir otras y cómo sacarlas sin tarjeta gráfica
```

## La bruja
Modelo, física de la ropa y animaciones vienen del repo `lobo-characters` (`bruja/export`); `montaje.gd`, `control.gd`,
`mirada.gd` y `pocion.gd` son copias de `godot/prueba_rig`, y la versión del juego es esta.
- **Bordillos**: a pie, se agarra, se cuelga, se sube y se encarama (ver «Bordillos»); al agarrarse deja a medias el tiro y el
  trago, y colgada no apunta, ni lanza, ni bebe, ni monta en la escoba. Medidas en `BORDILLOS` de `bruja.gd`.

## Pendiente
En [TODO.md](TODO.md).
