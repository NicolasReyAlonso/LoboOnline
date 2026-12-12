# Pendiente de Wolf Party

## Fallos
Ninguno apuntado.

## El pueblo
- [ ] Rehacer los obstáculos pensados por altura (murallas, regalos de 1,75 m, el canal) ahora que todos se podrán
  agarrar a los cantos. Las casas, como están.
- [ ] Sonidos: puertas, campana, reja, barricada, hielo, recoger, beber y ambiente.
- [ ] Un premio en el mirador de la torre del reloj: se llega por los tejados y no hay nada.

## Personajes
- [ ] Vidente: el poder especial. La bola de cristal y la vela ya se recogen por las casas, pero no hacen nada.
- [ ] Vidente: efectos de las cartas.
- [ ] Bruja: poción verde.
- [ ] Bruja: efectos de la poción roja (ahora: empujón y mancha provisional).
- [ ] Cazador: guardar el arma en la espalda (ahora desaparece al coger otra), efectos de los disparos, y que las balas
  salgan de la boca del arma si algo se cruza entre ella y la mira.
- [ ] Elfo: efectos y sonidos, también los de la azada y el aturdimiento.
- [ ] Baltasar: sonidos, y los efectos del bastonazo y del escudo volando hacia el aliado (ahora es una bola dorada provisional).
- [ ] Baltasar: que el escudo solo señale a los de su equipo, cuando haya equipos.
- [ ] Lobo albino: su rol en el Backend. Es un lobo del bando del poblado (`team: 'village'`), pero no existe ese rol
  (`Backend/src/game/types.ts`: solo `werewolf` y los del poblado). Falta decidir si tiene poder y cuántos puede haber por
  partida. En Godot ya es su propio personaje (`personajes/lobo_albino`).
- [ ] Lobo y bruja: animaciones de derribo (ahora se tumba el modelo).
- [ ] Morir al caer de muy alto.
- [ ] Bordillos para los demás: animaciones `agarrarse`, `colgado`, `subir` y `encaramarse` de Papá Noel, Baltasar, Cupido,
  cazador, vidente, bruja y lobo (y el albino). Ahora solo el elfo (`ANIMACIONES.md` de `lobo-characters`, sección 6). Al
  dárselas, mirar los `fase == AIRE` de su script (estamina de Cupido, escoba de la bruja, `disfraz.gd`).
- [ ] Bordillos: moverse de lado colgado.
