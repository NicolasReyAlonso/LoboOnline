"""Los sonidos de la partida en red (tanda 4): empieza, avisos, anochecer y amanecer, la votación, una muerte, ganar y perder.

Lo usa hacer_efectos.py (familias()). Son de interfaz: se oyen igual en todas partes y solo en el equipo al que le toca
(Sonidos.avisar). Todos empiezan por "partida_". Sintetizados enteros: no llevan nada del pack de Meta. Los de UNA son
piezas con melodía: sale una sola variante, sin cambiarle el tono, para que estén siempre afinados.
"""
import numpy as np

import hacer_efectos as H
from efectos_personajes import R, z, u, eco, metal, campana, golpe_madera, pum, destellos
from efectos_pueblo import campana_iglesia

UNA = ("partida_empieza", "partida_anochecer", "partida_amanecer", "partida_votacion", "partida_ganar", "partida_perder")


def nota(midi): return 440.0*2**((midi - 69)/12)


def viento_metal(midi, d, brillo=1.0):
    """Una nota de trompa: armónicos que se abren al atacar y se cierran al soltar, con un poco de vibrato."""
    tt = H.t(d); f = nota(midi)*(1 + 0.004*np.sin(2*np.pi*5.2*tt)*np.clip(tt/0.3, 0, 1))
    ph = 2*np.pi*np.cumsum(f)/H.SR
    e = np.clip(tt/0.03, 0, 1)*(0.75 + 0.25*np.exp(-tt/0.12))*np.clip((d - tt)/min(0.12, d/3), 0, 1)
    return sum(np.sin(k*ph)/k**1.1*e**(1 + 0.35*(k - 1)/brillo) for k in range(1, 9))


def aullido(d=3.4, f0=300, f1=560):
    """Un lobo a lo lejos: sube, se queda arriba temblando y cae."""
    tt = H.t(d); x = tt/d
    f = np.interp(x, [0, 0.16, 0.3, 0.68, 1.0], [f0, f1*0.96, f1, f1*0.97, f0*1.05])
    f = f*(1 + 0.009*np.sin(2*np.pi*5.5*tt)*np.clip((x - 0.25)*5, 0, 1))
    ph = 2*np.pi*np.cumsum(f)/H.SR
    e = np.interp(x, [0, 0.12, 0.35, 0.7, 1.0], [0, 0.7, 1.0, 0.75, 0])
    y = (np.sin(ph) + 0.4*np.sin(2*ph) + 0.22*np.sin(3*ph) + 0.08*np.sin(4*ph))*e
    return H.paso_bajo(y + 0.04*H.banda(H.ruido(d), 400, 2500)*e, 2200, 2)


def pajaro(d=0.5):
    """Un pío: dos o tres silbidos cortos que suben y bajan."""
    y = z(d)
    for k in range(R().integers(2, 4)):
        l = R().uniform(0.05, 0.09); tt = H.t(l); a = R().uniform(2900, 4200)
        ph = 2*np.pi*np.cumsum(a + R().uniform(-900, 1300)*np.sin(np.pi*tt/l))/H.SR
        H.pegar(y, np.sin(ph)*np.hanning(len(tt)), 0.12*k, R().uniform(0.5, 1.0))
    return y


# --------------------------------------------------------------------------------------------------- la partida
def empieza(meta):
    """Sale quién eres: un golpe grave y cuatro campanas en menor, con misterio."""
    y = z(3.0)
    H.pegar(y, u(pum(95, 45, 0.7, 0.16)), 0.0, 1.0)
    for k, m in enumerate((62, 65, 69, 74)):
        H.pegar(y, u(campana(nota(m), 1.8, 0.7, 0.4)), 0.12 + 0.17*k, 0.5)
    H.pegar(y, u(destellos(1.4, 10, 2000, 5000)), 0.7, 0.18)
    return eco(y, 1.8, 0.25, 4000)


def anochecer(meta):
    """Dos campanadas graves y un aullido a lo lejos."""
    y = z(6.0)
    for k in range(2):
        H.pegar(y, u(campana_iglesia(nota(50), 4.0, 2.0)), 1.7*k, 0.8)
    H.pegar(y, u(eco(aullido(), 2.4, 0.6, 1800, 0.09)), 1.0, 0.75)
    return y


def amanecer(meta):
    """Campanas que suben en mayor y los primeros pájaros."""
    y = z(4.2)
    for k, m in enumerate((67, 71, 74, 79)):
        H.pegar(y, u(campana(nota(m), 2.2, 0.9, 0.4)), 0.2*k, 0.7)
    for m in (67, 74, 83):
        H.pegar(y, u(campana(nota(m), 2.6, 1.1, 0.3)), 0.95, 0.4)
    for k in range(5):
        H.pegar(y, u(pajaro()), 0.7 + 0.5*k + R().uniform(0, 0.15), 0.22)
    return eco(y, 1.6, 0.25, 5000)


def aviso_noche(meta):
    """Falta poco para la noche: una campana que llama, dos veces."""
    y = z(2.8)
    for k, (en, m) in enumerate(((0.0, 72), (0.28, 67), (0.85, 72), (1.13, 67))):
        H.pegar(y, u(campana_iglesia(nota(m), 1.5, 0.8)), en, 0.8)
    return y


def cuenta(meta):
    """Cada segundo de los últimos: un tic seco."""
    return u(golpe_madera(R().uniform(880, 920), 0.12, 0.014)) + 0.4*u(metal(0.12, 2300, 0.4, 0.01))


def aviso(meta):
    """Un aviso cualquiera: dos campanitas suaves."""
    y = z(0.8)
    H.pegar(y, u(campana(nota(76), 0.5, 0.14, 0.3)), 0.0, 0.7)
    H.pegar(y, u(campana(nota(81), 0.6, 0.18, 0.3)), 0.1, 0.8)
    return y


def delatado(meta):
    """Te han descubierto: un golpe y un acorde que chirría temblando."""
    d = 1.5; tt = H.t(d); y = z(d)
    for m in (50, 62, 63, 69):
        H.pegar(y, u(viento_metal(m, d, 0.7)), 0.0, 0.5)
    y *= (0.6 + 0.4*np.sin(2*np.pi*13*tt))*np.exp(-tt/0.6)
    H.pegar(y, u(pum(110, 48, 0.6, 0.13)), 0.0, 1.0)
    return eco(y, 1.0, 0.2, 3000)


def descubres(meta):
    """Descubres lo que es alguien: campanas que corren hacia arriba y se abren en brillo."""
    y = z(1.6)
    for k, m in enumerate((69, 72, 76, 81)):
        H.pegar(y, u(campana(nota(m), 0.9, 0.3, 0.5)), 0.065*k, 0.7)
    H.pegar(y, u(destellos(0.9, 10, 2500, 6000)), 0.25, 0.35)
    return y


def muerte(meta):
    """Alguien ha muerto: la campana que toca a muerto, una vez."""
    y = z(4.0)
    H.pegar(y, u(campana_iglesia(nota(45) * R().uniform(0.995, 1.005), 4.0, 1.9)), 0.0, 1.0)
    H.pegar(y, u(pum(70, 40, 0.6, 0.14)), 0.0, 0.5)
    return y


# --------------------------------------------------------------------------------------------------- la votación
def votacion(meta):
    """A votar: la campanilla que se agita para reunir a todos y dos golpes de mazo."""
    y = z(2.3)
    for k in range(8):
        H.pegar(y, u(campana(nota(84 if k % 2 else 81), 0.6, 0.22, 0.8)), 0.115*k, 0.55)
    for en in (1.15, 1.45):
        H.pegar(y, u(H.S(golpe_madera(230, 0.35, 0.05), 0.6*pum(130, 70, 0.3, 0.05))), en, 1.2)
    return eco(y, 0.9, 0.2, 3500)


def voto(meta):
    """Alguien vota: un toque en la mesa."""
    return u(golpe_madera(R().uniform(480, 560), 0.16, 0.022))


def echado(meta):
    """El pueblo echa a alguien: redoble que se acelera y un golpe."""
    y = z(2.2); en = 0.0
    for k in range(9):
        H.pegar(y, u(H.S(pum(150, 85, 0.2, 0.035), 0.5*golpe_madera(210, 0.12, 0.02))), en, 0.35 + 0.05*k)
        en += 0.15*0.86**k
    H.pegar(y, u(pum(95, 42, 0.9, 0.2)), en + 0.1, 1.6)
    H.pegar(y, u(golpe_madera(120, 0.4, 0.07)), en + 0.1, 0.8)
    return eco(y, 1.0, 0.2, 2500)


def nadie(meta):
    """No se echa a nadie: dos notas de madera que se quedan a medias."""
    y = z(1.0)
    for en, m in ((0.0, 72), (0.2, 67)):
        H.pegar(y, u(H.modos([nota(m), nota(m)*3.9], [0.16, 0.05], [1, 0.25], 0.6, 0.002)), en, 0.8)
    return y


# --------------------------------------------------------------------------------------------------- el final
def ganar(meta):
    """Ganas: fanfarria de trompas en mayor y campanas."""
    y = z(4.6)
    for en, d, m in ((0.0, 0.16, 67), (0.18, 0.16, 67), (0.36, 0.16, 67), (0.54, 0.42, 72), (0.98, 0.2, 71), (1.2, 0.2, 74)):
        H.pegar(y, u(viento_metal(m, d)), en, 0.8); H.pegar(y, u(viento_metal(m - 12, d)), en, 0.4)
    for m in (48, 60, 64, 67, 72, 76):
        H.pegar(y, u(viento_metal(m, 1.9)), 1.43, 0.42)
    for k, m in enumerate((84, 88, 91, 96)):
        H.pegar(y, u(campana(nota(m), 1.6, 0.6, 0.4)), 1.43 + 0.11*k, 0.4)
    H.pegar(y, u(pum(110, 55, 0.6, 0.12)), 1.43, 0.8)
    return eco(y, 1.4, 0.22, 4500)


def perder(meta):
    """Pierdes: trompas que bajan en menor y una campana grave."""
    y = z(5.0)
    for en, d, m in ((0.0, 0.5, 62), (0.52, 0.5, 60), (1.04, 0.5, 58)):
        H.pegar(y, u(viento_metal(m, d, 0.6)), en, 0.8); H.pegar(y, u(viento_metal(m - 12, d, 0.6)), en, 0.5)
    for m in (38, 50, 53, 57):
        H.pegar(y, u(viento_metal(m, 2.2, 0.5)), 1.6, 0.55)
    H.pegar(y, u(campana_iglesia(nota(50), 3.2, 1.6)), 1.6, 0.6)
    return eco(H.paso_bajo(y, 3200, 2), 1.6, 0.25, 2500)


def familias():
    return [("partida_empieza", empieza, 0.06), ("partida_anochecer", anochecer, 0.08), ("partida_amanecer", amanecer, 0.06),
            ("partida_aviso_noche", aviso_noche, 0.07), ("partida_cuenta", cuenta, 0.04), ("partida_aviso", aviso, 0.035),
            ("partida_delatado", delatado, 0.09), ("partida_descubres", descubres, 0.06), ("partida_muerte", muerte, 0.08),
            ("partida_votacion", votacion, 0.08), ("partida_voto", voto, 0.05), ("partida_echado", echado, 0.10),
            ("partida_nadie", nadie, 0.05), ("partida_ganar", ganar, 0.10), ("partida_perder", perder, 0.09)]
