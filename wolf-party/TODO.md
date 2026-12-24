# Pendiente de Wolf Party

## Fallos
- [x] El juego exportado se cerraba al ver a alguien disfrazado subirse a un canto (`Disfraz._en_el_canto` pedía la animación ""): en
  las copias no se sabía cuál era. En el editor solo salía un error. Prueba: `prueba_red` con el guion «trepar».
- [ ] Crasheo avisado por quien lo ha probado: al descubrir a Cupido (que se ve como un elfo) por su doble salto o por disparar una
  flecha. Lo del doble salto puede ser lo de arriba (se agarra a un canto al caer); lo de la flecha no se ha reproducido. Si vuelve a
  pasar con la alpha5: el `godot.log` (`%APPDATA%/Godot/app_userdata/WolfParty/logs`), su sistema, su gráfica y a quién se le cerró.
  Una pista, sin confirmar: el 24 de diciembre, una prueba sin ventana de la mansión se cerró sola (señal 11) en el hilo de sonido de Godot 4.7.2, mientras mezclaba. Una
  vez en unas 30; no se ha podido repetir.

## El pueblo
- [x] Obstáculos de altura (murallas y muros altos): ya no se agarran (`SIN_AGARRE`, `pueblo.gd`) y solo la muralla de 1,75 m la pasa
  el elfo, como antes. Los regalos fijos sí se agarran: cualquiera se sube a ellos. El canal ya iba bien. Cupido ya no: su aletazo sube 0,5 m y la gatera tiene jambas invisibles (`GATERA_HUECO`).
- [x] Sonidos del pueblo (tanda 3, provisional): puertas, campanas, reja, barricada, resbalar en el hielo, recoger y romper
  lo de las casas, la cama, el tic tac de la torre y el ambiente de día y de noche (ver «Sonido» en el README). Pendiente:
  oírlo y ajustar.
- [x] Sonidos de la partida en red (tanda 4, provisional): quién eres, avisos, anochecer y amanecer, votación, muertes, ganar y
  perder (ver «Sonido» en el README). Probado en red con `prueba_red`. Pendiente: oírlo y ajustar.
- [x] Sonidos de los menús (tanda 5, provisional): moverse, aceptar, volver, casillas, errores y quién entra y sale de la sala
  (ver «Sonido» en el README, prueba `prueba_menus`). Pendiente: oírlo y ajustar.
- [ ] Sonidos que faltan: los pasos del elfo disfrazado y las voces.
- [x] Música (menús, día y noche) y controles de volumen (ver «Sonido» en el README, prueba `prueba_musica`). Pendiente: oírla y
  ajustar los dB de `Musica.SITIOS`.
- [ ] Mirar las licencias de sonido de lo generado con Gemini: las dos canciones de `sound/music` (`Beneath_the_Pine_Boughs` y
  `Bitter_North`) llevan la firma de Google. Antes de publicar el juego.
- [ ] Cambiar esas dos «canciones» por música propia (las rutas y por dónde empiezan, en `Musica.TEMAS`).
- [x] Un premio en el mirador de la torre del reloj: la estrella, una vida de más (una por ciclo de día y noche; antes servía para
  revivir a un muerto). Con ella, la carrera de la Navidad (12 adornos de las casas en el árbol de la plaza; si te dan, el adorno
  se rompe; los lobos los rompen). `red/objetivos.gd`, probado en red con `prueba_red` (guiones «estrella» y «adorno»). Pendiente:
  que los bots cojan adornos y la estrella (ahora no lo hacen).
- [x] Nadie queda eliminado: se reaparece por una de las cuatro entradas tras 30 s, 1 min y, desde la tercera, 2 min. Ganan los lobos con el doble de
  muertes que gente tiene el pueblo, y el pueblo con el árbol o cazando lobos el doble de veces que lobos hay; ya no hay límite de
  noches (ver «Morir y volver» y «Ganar» en el README). Pendiente: equilibrarlo con gente de verdad (la espera;
  cuántas muertes hacen falta; los adornos) y decidir si el que vuelve de noche debe ver a los demás en el minimapa.

- [x] Menús con mando: la cruceta llega a todo en el menú principal, la sala en red, el clásico, el selector y los volúmenes
  (`TemaLobo.vecino` / `unir_fila`, prueba `prueba_foco`); B vuelve atrás en la sala en red; la lista de salas y la de la
  votación conservan el foco al redibujarse. Pendiente: probar la votación con mando en una partida real.
- [x] Opciones con pestañas (sonido y gráficos: calidad, pantalla, resolución y fps) en los tres menús (ver «Opciones» en el README,
  prueba `prueba_opciones`). Pendiente: probarlas en Linux, en macOS y con dos monitores.
- [ ] Revisar los controles del móvil: funcionan, pero son algo toscos.
- [ ] Campos de texto con mando (nombre, código de sala, IP, servidor): no se pueden rellenar sin teclado; haría falta un teclado
  en pantalla.

## La mansión
- [x] Bloques grises: 21 salas, escaleras, espiral, atajos y camas, probados con los 10 personajes (`prueba_mansion`; ver «La mansión» en
  el README). Pendiente: jugarla con gente y ajustar las medidas en `plano.py`.
- [x] Elegir mapa para probar: en el menú principal y, jugando, en el de elegir personaje (`mapas/mapas.gd`, `prueba_mapas`).
- [x] Objetos al azar, en abundancia (`mapas/mansion/objetos.tscn`, `prueba_objetos_mansion`); en red, probado con tres equipos (`--wp-mapa`): a todos les
  sale lo mismo en el mismo sitio. Pendiente: ajustar las cantidades jugando.
- [x] Red: mapa a elegir en la sala, entradas propias, día y noche, campana, estrella, árbol de los adornos, bots y minimapa por pisos
  (`prueba_partida_mansion`; en red, `prueba_red` con `--wp-mapa=mansion`). Pendiente: jugarla con gente (si con pocos jugadores se hace grande,
  cuántos adornos, la luz del día) y verla en un móvil de verdad.
- [x] Cornisas: tres cuartos secretos y el mirador, a los que solo se llega colgado y yendo de lado, probados con los 10 personajes.
  Pendiente: ver si se tarda demasiado en cruzarlas (Cupido, 10 s).
- [x] Premios de los escondites de la mansión, a sorteo cada día: otra estrella, un racimo que vale por tres adornos y dos tazas de
  chocolate caliente que curan del todo a cualquiera, lobos incluidos. Pendiente: jugarlo con gente y ver si 12 adornos siguen siendo una
  buena meta (ahora puede haber hasta 12 al día: 9 y el racimo).
- [x] Plataformas que se mueven (`objetos/plataforma`): columpios, puentes del ático, tablas escondidizas, noria, engranaje y péndulo.
  Se choca con ellas, uno se agarra a sus cantos y sus vigas y cuerdas son sólidas; probadas con los 10 personajes. Probadas entre tres equipos (en un mismo ordenador: van a una o dos centésimas, y tras un tirón se corrigen solas); a quien está encima ya no lo lanza un
  parón de la red. Pendiente: ajustar los tiempos jugando.
- [x] Arte: toda la casa por dentro y por fuera, el atrio con el árbol, lo que se mueve y los muebles de las 21 salas y los tres cuartos secretos.
  Pendiente: verlo en un móvil.
- [x] Puertas que se abren (31; las escaleras, sin puerta) y el ciclo de día (`ciclo_mansion.gd`, con los globales `mansion_*`). Pendiente: jugarlo
  con gente y ver si estorban en las persecuciones.
- [x] Manchas blancas junto al árbol: valores imposibles en los sombreadores (`sin_nan`).
- [ ] A quien se queda quieto debajo de la noria, un asiento lo atraviesa hasta 4 s mientras lo aparta. No le hace daño ni lo encierra, pero se ve.

## Personajes
- [x] Sonido, tanda 1 (provisional): sistema (`Sonidos`), pasos según pie y suelo, saltar, aterrizar, bordillos, golpes y el
  cuerpo al caer derribado (ver «Sonido» en el README, prueba `prueba_sonido`). Pendiente: oírlo y ajustar; el elfo
  disfrazado sigue sonando a elfo; probarlo en red.
- [x] Sonido, tanda 2 (provisional): lo de cada personaje (ver «Sonido» en el README), beber, curarse y quedarse aturdido.
  Sin voces. Pendiente: oírlo y ajustar. El viento de ir en escoba ya está (tanda 3).
- [x] Destello rojo al perder vida, en todos (`_destello_golpe`, prueba `prueba_destello`). Pendiente: probarlo en una partida
  en red y con el ragdoll (muere destellando).
- [x] Vidente: efectos de las cartas (estela, chispazo con runas y humo; `efectos_carta.gd`, `prueba_cartas`). Pendiente:
  verlo en el pueblo y en red.
- [x] Vidente: mazo de cartas (mano de hasta 10 que se gastan: empieza con 5, 2 cada noche y 4 sueltas al día por las
  casas; daño, resbalón, aturdir, teletransporte y revelación; adiós a la bola). Mazo en la pantalla para elegir
  (`personajes/vidente/mazo/`, `prueba_mazo`). Las caras son diseños preliminares (`mazo/hacer_cartas.py`). Pendiente:
  probarlo en red (sobre todo el teletransporte y el cambio de sitio) y en el móvil (elegir tocando). La guardia de
  Papá Noel no para el resbalón (decidido); el escudo de Baltasar sí.
- [x] Vidente: el teletransporte ya funciona en los tejados (`sitio_teleporte` sube los pies lo que cuesta el solape de la
  cápsula con la cuesta; `prueba_mazo`). Pendiente: probarlo en una casa real del pueblo y en red.
- [x] Lobo: el rugido aturde 3 s (`aturdimiento_rugido`) a todo el que esté a 6 m o menos (`prueba_rugido`). Pendiente:
  probarlo en red.
- [x] Bruja: poción verde (veneno: 30 de vida en 15 s; hasta 3, 4 al día por las casas; la azul lo quita) y las tres pociones en
  la pantalla para elegir, como el mazo de la vidente (`comun/veneno.gd`, `personajes/bruja/pociones/`, `prueba_veneno`).
  Las imágenes son diseños preliminares (`hacer_pociones.py`). Pendiente: equilibrarla (daño, duración y cuántas hay), un
  sonido propio (ahora es el de la azul, más grave) y probar a elegir tocando en el móvil.
- [x] Pruebas que fallaban: `prueba_juego` ya espera nueve fichas. `prueba_pueblo` pasa entera (0 fallos, el cazador toca la
  campana en las tres pasadas): no se ha podido reproducir; si vuelve a fallar, mirar la foto `apunta_campana_cazador`.
  Tras bajar cambios con clases nuevas hay que pasar `godot --headless --path . --import` antes de las pruebas, o no compilan.
- [x] `controles_tactiles.gd:98`: error en el cliente al empezar una partida en red (el objetivo de la cámara ya estaba
  borrado); ahora se mira con `is_instance_valid`. Probado con `prueba_red` en local (`--wp-tactil`). De paso,
  `efectos_carta.gd` (`_donde_poner`) ya no da error si la vidente se borra con una carta en el aire.
- [x] Bruja: efectos de la poción roja (`efectos_pocion.gd`, `prueba_pocion_roja`): brasas en vuelo, fogonazo, fuego,
  cristales, gotas, humo, anillo de fuego hasta el radio del daño y quemadura. Pendiente: verlo en el pueblo de noche y en
  red, y medir el coste con varias a la vez.
- [x] Bruja: la roja ya no es infinita: hasta 5, una cada 7 s, y 1,5 s entre tiros (`max_rojas`, `recarga_roja`,
  `espera_tiro`; `prueba_rojas`). En el panel, «n / 5» con la barrita de la siguiente. Pendiente: probarlo en una partida
  de verdad y ver si 5 y 7 s quedan bien.
- [ ] Cazador: mejorar el modelado y las animaciones (más adelante; en `lobo-characters`).
- [x] Cazador: las armas que no lleva van colgadas a la espalda (`prueba_armas_espalda`); efectos de los disparos
  (fogonazo, rastro, chispas, polvo y agujero); las balas salen de la boca del arma y dan en lo que se cruce entre ella y
  la mira (`prueba_tiros`). Pendiente: verlo en el pueblo de noche y en una partida en red de verdad.
- [x] Cazador: daño de la escopeta 30 si dan los 8 perdigones y del rifle 10, sin rebaja en partida. Munición finita:
  empieza con los cargadores llenos y sin reserva; 2 cajas de cartuchos y 2 de balas al día por las casas, una recarga
  cada una, hasta 3 de cada arma. Panel de armas abajo a la derecha (`ArmasHud`), con «cargador / reserva». Probado en
  red local (guion `municion` de `prueba_red`). Pendiente: probarlo en una partida de verdad (¿bastan 4 cajas al día?) y
  un sonido propio para disparar en vacío (ahora es `cartucho` muy bajo) y para recoger las cajas.
- [x] Elfo: la azada en la pantalla (`personajes/elfo/azada/azada_hud.gd`: apagada sin ella; con ella, levantada y con una
  muesca por golpe), estela de la chapa al dar el azadazo, nube y terrones donde cae y chispazo en quien recibe
  (`efectos_azada.gd`). Estrellas girando sobre la cabeza de cualquiera que esté aturdido (`comun/estrellas_mareo.gd`).
  Prueba `prueba_azada`. Pendiente: verlo en el pueblo de noche y en red.
- [x] Cupido: efectos (las flechas, el enamoramiento y el aletazo). Cola rosa en la flecha y chispazo al clavarse; corazón que
  late sobre los enamorados y corazón partido al romperse (solo para quien ve el hilo); soplo y plumas en el aletazo y plumas
  al planear. `efectos_cupido.gd`, prueba `prueba_cupido_efectos`. Pendiente: verlo en el pueblo y en red.
- [x] Baltasar: estela del bastón, chispazo al dar, el escudo vuela como un escudito de oro con luz y cola de chispas, y un
  destello al ponerse (`personajes/baltasar/efectos_baltasar.gd`; la estela y las piezas, comunes con el elfo, en
  `comun/efectos.gd`). Prueba `prueba_baltasar_efectos`. Pendiente: verlo en el pueblo de noche y en red.
- [ ] Baltasar: que el escudo solo señale a los de su equipo, cuando haya equipos.
- [x] Lobo albino en el Backend (modo clásico): del pueblo, máximo 1, los lobos lo ven como uno más (y en su chat), él los conoce y
  mata a un lobo una noche de cada dos (`night_albino`, `ALBINO_COOLDOWN_NIGHTS`). Hecho también en el Frontend. Pendiente: su
  tarjeta dibujada (ahora sale la provisional) y que el albino de Godot use la misma cadencia si se quiere igualar.
- [x] Ragdoll al morir en los nueve (`comun/ragdoll.gd`, gancho `Personaje._cuerpo_muerto`, prueba `prueba_ragdoll`). Cada personaje puede
  retocar cápsulas y límites con `ragdoll_ajustes` (`Ragdoll.activar`); hecho en el lobo (y el albino): columna y cuello más
  rígidos y más freno al giro, y ya cae tendido en vez de hecho un ovillo. El elfo y Papá Noel se revisaron y no necesitan ajustes. El cazador: su arma quedaba tiesa en el aire con la mano en el suelo; ahora el hueso de la mano lleva una caja del tamaño del arma (`objetos` en `ragdoll_ajustes`) y cae tumbada. Igual en Baltasar (el bastón, con `nodo` en vez de `malla`); la vidente se revisó y no necesita ajustes. Cupido: cápsulas del tronco y la cabeza más gordas (es rechoncho) y el arco con `objetos`. La bruja no necesita ajustes. Los nueve revisados. Pendiente: probarlo en partida en red y que en la cama se quede en ella.
- [x] La ropa suelta atravesaba el cuerpo al dar la vuelta, pararse o girar (el `SpringBoneSimulator3D` solo choca por las
  articulaciones): `comun/ropa_colisiones.gd` en la vidente, la bruja, Baltasar y el elfo, prueba `prueba_ropa_mov`. Peor
  penetración de 5–9 cm a 0–3 cm y de ~150 fotogramas por escena con más de 1 cm a 0–8; cuesta 0,3–0,45 ms por personaje
  cercano y visible (medido en el editor). Pendiente: medir el coste con ~20 personajes en una partida en red.
- [x] La capa de la vidente se metía por delante del cuerpo andando en ciertas direcciones: el aire de `estela()` se daba
  en el espacio del mundo y el simulador lo toma en el del esqueleto (solo empujaba hacia atrás yendo hacia +z). Ahora se
  gira al esqueleto en todos los personajes, y la capa lleva un plano en el pecho que no la deja pasar por delante
  (`prueba_ropa_mov ... direcciones` y `giros`: la capa no pasa de 2,4 cm por delante del pecho en ninguna dirección).
  En la bruja el pecho va en el mismo simulador, así que su balanceo con el aire ya no depende de hacia dónde corre; de
  paso, rebote algo más exagerado (rigidez 0,32, arrastre 0,075, gravedad 0,036: andando 50° frente a 39°, igual en reposo).
- [x] Derribo con ragdoll: de pie, ragdoll y se levanta con la animación que mejor encaje (boca arriba, de lado por la izquierda, por
  la derecha o boca abajo). `comun/derribo.gd`, `comun/pose_congelada.gd`, prueba `prueba_derribo`. Hecho en el elfo, Cupido,
  Baltasar, Papá Noel, el cazador, la vidente, la bruja y el lobo (y el albino). Pendiente: probarlo en red.
- [x] Daño por caída (`_vigilar_caida` en `personaje.gd`: nada hasta 4,5 m, mata a 12 m). Probado con la bruja en escoba (volar y bajar con B no hace daño; saltar desde 9 m quita lo que toca) y medido el pueblo con `medir_alturas_pueblo` (tejados de 4 a 8 m: de nada a la mitad; el mirador de la torre del reloj, a 11,35 m, deja ~9 de vida). Pendiente: probarlo en red.
- [x] `prueba_bordillos` con pantalla a 12 fps: las manos se esperan hasta que llegan (`_manos_llegan`) en vez de mirarlas a un
  tiempo fijo; el disfraz de elfo sube a la par que el cuerpo (`TimeSeek` en `disfraz.gd`); y lo que avanza colgado de lado se
  compara con lo que se pulsa D de verdad.
- [x] Bordillos: moverse de lado colgado (A / D, `_desplazarse_colgado` en `personaje.gd`, en todos los personajes: 0,34 m/s por
  cada m que alcanzan colgados, `velocidad_lateral()`). Se desliza con la pose de colgado, sin mover las manos ni los pies.
  Probarlo en red.
- [x] Animaciones de moverse de lado colgado de los nueve personajes (`colgado_lateral_der_loop` / `_izq_loop` en
  `lobo-characters`, `pipeline/bordillos.py`; en `lobo.gd`, estados `colgado_lateral_der` / `_izq` con el ritmo atado a
  `velocidad_lateral()`). Probado con `prueba_bordillos`.
