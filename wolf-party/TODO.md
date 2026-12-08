# Pendiente de Wolf Party

## Fallos
- [ ] **Cazador: se queda congelado al encadenar hachazos.** Si se vuelve a pulsar al final de un hachazo (a partir de 1 s de
  los 1,2 que dura), el brazo no se mueve aunque el golpe sí cuenta y hace daño; sigue así mientras se encadenen.
  Causa: `_accion_pulsada` pide el estado «hachazo» estando ya en él, y el `AnimationNodeTransition` de los brazos
  (`_crear_arbol`, en `personajes/cazador/cazador.gd`) no se reinicia. El elfo, Papá Noel y la vidente llevan
  `allow_transition_to_self = true`; al cazador le falta. Al arreglarlo, añadir a `prueba_cazador` que el segundo
  hachazo seguido mueve la mano. Si después se sigue colgando alguna vez, apuntar aquí con qué arma y haciendo qué.

## El pueblo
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
- [ ] Lobo y bruja: animaciones de derribo (ahora se tumba el modelo).
- [ ] Morir al caer de muy alto.
