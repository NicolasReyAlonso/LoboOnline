"""Los sonidos de los menús (tanda 5): moverse, aceptar, volver, marcar y desmarcar, un error, y quién entra y sale de la sala.

Lo usa hacer_efectos.py (familias()). Cortos y flojos, de madera y campanita, como el pueblo. Todos empiezan por "menu_"
y los toca SonidosMenu. Sintetizados enteros. Los de UNA son melodías de dos o tres notas: una variante, sin cambiar el tono.
"""
import hacer_efectos as H
from efectos_personajes import R, z, u, campana, golpe_madera, pum
from efectos_partida import nota

UNA = ("menu_aceptar", "menu_volver", "menu_entra", "menu_sale")


def notas(d, *cuales):
    """Campanitas con un toque de madera debajo: (segundo, nota midi, fuerza)."""
    y = z(d)
    for en, m, g in cuales:
        H.pegar(y, u(campana(nota(m), 0.45, 0.13, 0.35)), en, g)
        H.pegar(y, u(golpe_madera(nota(m - 12), 0.08, 0.01)), en, 0.35*g)
    return y


def mover(meta): return u(golpe_madera(R().uniform(1050, 1150), 0.06, 0.007))
def aceptar(meta): return notas(0.5, (0.0, 79, 0.7), (0.055, 84, 1.0))
def volver(meta): return notas(0.5, (0.0, 79, 0.8), (0.055, 72, 0.9))
def marcar(meta): return H.S(u(golpe_madera(900, 0.1, 0.012)), 0.7*u(campana(nota(88), 0.25, 0.06, 0.3)))
def desmarcar(meta): return u(golpe_madera(620, 0.1, 0.014))


def error(meta):
    """No se puede: dos golpes sordos en la madera."""
    y = z(0.4)
    for en in (0.0, 0.12):
        H.pegar(y, u(H.S(golpe_madera(190, 0.22, 0.035), 0.7*pum(150, 95, 0.2, 0.035))), en, 1.0)
    return y


def entra(meta):
    """Alguien entra en la sala: la campanilla de la puerta, hacia arriba."""
    return notas(0.9, (0.0, 76, 0.8), (0.09, 79, 0.8), (0.18, 84, 1.0))


def sale(meta):
    """Alguien se va: hacia abajo."""
    return notas(0.8, (0.0, 79, 0.9), (0.11, 72, 0.9))


def familias():
    return [("menu_mover", mover, 0.02), ("menu_aceptar", aceptar, 0.035), ("menu_volver", volver, 0.035),
            ("menu_marcar", marcar, 0.03), ("menu_desmarcar", desmarcar, 0.03), ("menu_error", error, 0.05),
            ("menu_entra", entra, 0.04), ("menu_sale", sale, 0.04)]
