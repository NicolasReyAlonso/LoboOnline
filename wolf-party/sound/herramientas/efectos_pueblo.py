"""Los sonidos del pueblo (tanda 3): puertas, campanas, la reja, la barricada, el hielo, recoger y romper lo que hay por las
casas, la cama, y los que se repiten sin parar (los "bucle_": el ambiente de día y de noche, el reloj de la torre y el
viento de ir en escoba).

Lo usa hacer_efectos.py (familias()). Los bucles salen de una sola pieza que empalma su final con su principio, sin
recortar ni cambiar de tono (los toca Sonidos.bucle).
"""
import numpy as np
from scipy import signal

import hacer_efectos as H
from efectos_personajes import R, z, u, grabacion, al_pico, silbido, eco, metal, campana, golpe_madera, pum, destellos, \
    cristales, burbujeo


def chirrido(d, f0, f1, aspereza=0.6):
    """Bisagra o madera que cruje: un tono que tiembla (el roce a tirones) entre f0 y f1, con su ruido."""
    n = int(d*H.SR); tt = np.arange(n)/H.SR
    f = f0 + (f1 - f0)*(tt/d) + 25*H.paso_bajo(H.ruido(d), 12, 2)*12
    ph = 2*np.pi*np.cumsum(f)/H.SR
    tirones = np.clip(1 + aspereza*np.sin(2*np.pi*R().uniform(28, 45)*tt + 3*H.paso_bajo(H.ruido(d), 6, 2)*6), 0, None)
    x = (np.sin(ph) + 0.5*np.sin(2*ph) + 0.3*np.sin(3*ph))*tirones
    x = H.banda(x, 300, 5000, 2) + 0.15*H.banda(H.ruido(d), 800, 4000)
    return x*np.sin(np.pi*np.clip(tt/d, 0, 1))**0.6


def empalmar(x, cruce=1.0):
    """Hace que x se repita sin costura: el final se funde en el principio. Devuelve len(x) - cruce s."""
    c = int(cruce*H.SR); y = x[:-c].copy(); f = np.linspace(0, 1, c)
    y[:c] = y[:c]*np.sqrt(f) + x[-c:]*np.sqrt(1 - f)
    return y


def rafagas(d, lento=0.15, fuerza=0.6):
    """Una curva que sube y baja despacio, al azar (las ráfagas del viento)."""
    g = H.paso_bajo(H.ruido(d + 4), lento, 2)[int(2*H.SR):int(2*H.SR) + int(d*H.SR)]
    g = (g - g.min())/(np.ptp(g) + 1e-9)
    return 1 - fuerza + fuerza*g


def viento(d, lo, hi, silbo=0.0, lento=0.15, fuerza=0.6):
    """Viento: ruido grave que sopla a ráfagas; con "silbo", un silbido fino que sube con ellas."""
    g = rafagas(d, lento, fuerza)
    x = H.banda(H.ruido(d), lo, hi, 2)*g
    if silbo:
        fc = 500 + 900*g
        x = x/H.rms(x) + silbo*u(_silbo(d, fc))*g**2
    return x


def _silbo(d, fc):
    n = int(d*H.SR); y = np.zeros(n); s1 = s2 = 0.0; q = 14.0; r = H.ruido(d)
    for i in range(n):
        f = 2*np.sin(np.pi*fc[i]/H.SR)
        lp = s2 + f*s1; hp = r[i] - lp - s1/q; bp = f*hp + s1; s1, s2 = bp, lp; y[i] = bp
    return y


# --------------------------------------------------------------------------------------------------- puertas
def puerta_abrir(meta):
    """El picaporte y la puerta de madera que se abre con su crujido."""
    y = z(0.9)
    x = grabacion(meta, "DOORWood_FrontDoorOpen_OS_*.ogg")
    if x is not None: H.pegar(y, u(x[:int(0.9*H.SR)]), 0.0, 1.0)
    H.pegar(y, u(metal(0.12, R().uniform(1800, 2300), 0.6, 0.02)), 0.0, 0.6)          # el picaporte
    H.pegar(y, u(chirrido(0.45, R().uniform(420, 560), R().uniform(650, 800))), 0.08, 0.45)
    return y


def puerta_cerrar(meta):
    """La puerta que golpea el marco y el pestillo que entra."""
    y = z(0.6)
    x = grabacion(meta, "DOORWood_FrontDoorClose_OS_*.ogg")
    if x is not None: H.pegar(y, u(al_pico(x, 0.55)), 0.0, 1.0)
    H.pegar(y, u(golpe_madera(R().uniform(95, 120), 0.4, 0.06)), 0.0, 0.9)
    H.pegar(y, u(pum(110, 55, 0.3, 0.05)), 0.0, 0.5)
    H.pegar(y, u(metal(0.1, R().uniform(2000, 2500), 0.6, 0.015)), 0.04, 0.4)          # el pestillo
    return y


# --------------------------------------------------------------------------------------------------- campanas
def campana_iglesia(f0, d, caida):
    """Campana de bronce: parciales de campana de verdad (hum, prima, tercera menor, quinta, nominal...) y el badajo."""
    rel = [(0.5, 1.0, 1.0), (1.0, 0.9, 0.75), (1.19, 0.6, 0.55), (1.5, 0.45, 0.4), (2.0, 0.8, 0.35), (2.5, 0.3, 0.22),
           (2.67, 0.25, 0.2), (3.0, 0.2, 0.15), (4.0, 0.12, 0.1)]
    tt = H.t(d); y = np.zeros_like(tt)
    for k, a, c in rel:
        f = f0*k*(1 + R().uniform(-0.002, 0.002))
        batido = 1 + 0.12*np.sin(2*np.pi*R().uniform(0.6, 1.8)*tt)             # las parejas de modos que baten
        y += a*np.sin(2*np.pi*f*tt + R().uniform(0, 6.28))*np.exp(-tt/(caida*c))*batido
    H.pegar(y, 0.5*H.clic(0.01, 1500, 9000), 0.0)                       # el badajo
    return H.cola(y, 0.1)


def campana_torre(meta):
    """La campana grande del campanario: un tañido grave que dura."""
    return eco(campana_iglesia(R().uniform(196, 210), 6.0, 3.0), 2.5, 0.35, 2500, 0.05)


def campana_pequena(meta):
    """La campana de la reja: más pequeña y aguda."""
    return eco(campana_iglesia(R().uniform(560, 610), 3.0, 1.3), 1.5, 0.25, 4000, 0.03)


# --------------------------------------------------------------------------------------------------- reja
def reja_mover(meta, d):
    """La reja de hierro que se mueve: cadena que traquetea y hierro que roza en las guías."""
    y = z(d + 0.2)
    c = grabacion(meta, "CHAINMvmt_ChainsCreepy_OS_*.ogg")
    if c is not None:
        c = np.resize(c, int(d*H.SR))*np.hanning(int(d*H.SR))**0.3; H.pegar(y, u(c), 0.0, 0.8)
    n = int(d*12)                                                    # eslabones
    for k in range(n):
        H.pegar(y, u(metal(0.08, R().uniform(1400, 2600), 0.6, 0.012)), d*k/n + R().uniform(0, 0.03), R().uniform(0.2, 0.5))
    roce = H.banda(H.ruido(d), 700, 4000)*np.sin(np.pi*np.linspace(0, 1, int(d*H.SR)))**0.5
    H.pegar(y, u(roce), 0.0, 0.35)
    H.pegar(y, u(chirrido(d, 900, 760, 0.9)), 0.0, 0.25)
    return y


def reja_golpe(meta):
    """La reja que llega abajo: golpe de hierro gordo contra la piedra."""
    y = z(1.2)
    x = grabacion(meta, "METLImpt_MetalObjDrop_OS_*.ogg")
    if x is not None: H.pegar(y, u(al_pico(x, 0.8)), 0.0, 0.8)
    H.pegar(y, u(metal(1.0, R().uniform(240, 290), 1.0, 0.25)), 0.0, 1.0)
    H.pegar(y, u(pum(120, 60, 0.4, 0.07)), 0.0, 0.8)
    return y


# --------------------------------------------------------------------------------------------------- barricada
def astillas(d, n):
    """Madera que se parte: chasquidos secos de fibras, muchos al principio."""
    y = z(d)
    for k in range(n):
        t0 = d*0.8*R().random()**2
        H.pegar(y, golpe_madera(R().uniform(600, 2400), 0.05, 0.008), t0, R().uniform(0.2, 1.0)*np.exp(-2*t0/d))
    return y


def barricada_golpe(meta):
    """Un golpe en las tablas: tablones que retumban y crujen."""
    y = z(0.6)
    x = grabacion(meta, "WOODImpt_LargeWoodDrop_OS_*.ogg")
    if x is not None: H.pegar(y, u(al_pico(x, 0.4)), 0.0, 0.9)
    H.pegar(y, u(golpe_madera(R().uniform(120, 150), 0.5, 0.07)), 0.0, 1.0)
    H.pegar(y, u(chirrido(0.25, 300, 380, 0.9)), 0.05, 0.25)
    return y


def barricada_rota(meta):
    """Las tablas que saltan: crujido, chasquidos de astillas y tablones que caen."""
    y = z(1.6)
    H.pegar(y, u(golpe_madera(110, 0.5, 0.08)), 0.0, 1.0)
    H.pegar(y, u(astillas(0.7, 70)), 0.0, 1.0)
    for k in range(3):                                               # los tablones contra el suelo
        H.pegar(y, u(golpe_madera(R().uniform(140, 220), 0.4, 0.05)), 0.35 + 0.22*k + R().uniform(0, 0.08), 0.6)
    x = grabacion(meta, "WOODImpt_LargeWoodDrop_OS_*.ogg")
    if x is not None: H.pegar(y, u(x[:int(1.2*H.SR)]), 0.3, 0.6)
    return y


def barricada_montar(meta):
    """Se vuelve a montar: un tablón que se coloca y unos martillazos."""
    y = z(2.2)
    H.pegar(y, u(golpe_madera(150, 0.4, 0.06)), 0.0, 0.8)
    for k in range(5):
        H.pegar(y, u(H.S(metal(0.15, R().uniform(2600, 3000), 0.5, 0.02), golpe_madera(260, 0.2, 0.03))),
                0.45 + 0.3*k + R().uniform(-0.03, 0.03), 0.7)
    return y


# --------------------------------------------------------------------------------------------------- hielo
def hielo_resbalar(meta):
    """Resbalar sobre el hielo: un roce largo y fino, como de patín, con algún crujido."""
    d = 0.6; n = int(d*H.SR)
    x = H.banda(H.ruido(d), 2500, 9000)*np.sin(np.pi*np.linspace(0, 1, n))**0.7
    y = u(x) + 0.3*u(H.crujido(d, 300, 3000, 9000))
    tt = np.arange(n)/H.SR
    y += 0.25*u(np.sin(2*np.pi*R().uniform(1400, 1900)*tt)*np.sin(np.pi*tt/d))
    return y


# --------------------------------------------------------------------------------------------------- recoger y romper
def recoger(meta):
    """Coge algo y se lo guarda: un roce de ropa y un brillito."""
    y = z(0.7)
    x = grabacion(meta, "CLOTHMvmt_ClothingMovement_OS_*.ogg", 0.0, 0.3)
    H.pegar(y, u(x) if x is not None else u(H.roce(0.25, 500, 4000, 0.5)), 0.0, 0.7)
    H.pegar(y, u(destellos(0.5, 5, 2500, 5000)), 0.05, 0.5)
    return y


def recoger_pocion(meta):
    """Coge una poción: la botella que tintinea y el líquido."""
    y = z(0.6)
    H.pegar(y, u(H.modos([2400, 3900, 5600], [0.15, 0.08, 0.05], [1, 0.5, 0.3], 0.4)), 0.0, 1.0)
    H.pegar(y, u(H.modos([2550, 4150], [0.12, 0.06], [1, 0.4], 0.3)), 0.09, 0.6)
    H.pegar(y, u(burbujeo(0.3, 40, 500, 1200, (0.015, 0.03))), 0.05, 0.5)
    return y


def recoger_flechas(meta):
    """Coge flechas: astiles de madera que chocan en el carcaj."""
    y = z(0.5)
    for k in range(4):
        H.pegar(y, u(golpe_madera(R().uniform(900, 1300), 0.08, 0.01)), 0.03*k + R().uniform(0, 0.03), 0.7)
    H.pegar(y, u(H.roce(0.3, 1500, 6000, 0.5)), 0.0, 0.4)
    return y


def hallazgo_roto(meta):
    """Un lobo rompe lo que había: cristal hecho añicos y su magia que se escapa."""
    y = z(1.2)
    H.pegar(y, u(H.clic(0.01, 1500, 12000)), 0.0, 1.0)
    H.pegar(y, u(cristales(0.8, 40)), 0.0, 1.0)
    x = grabacion(meta, "GLASBrk_GlassBottleBreak_OS_*.ogg")
    if x is not None: H.pegar(y, u(x[:int(1.0*H.SR)]), 0.0, 0.7)
    s = silbido(0.6, 2500, 600, 2.0, 0.2)
    H.pegar(y, u(s), 0.05, 0.5)
    return y


def azada_rota(meta):
    """Un lobo rompe la azada: el mango que se parte y el hierro que cae."""
    y = z(1.0)
    H.pegar(y, u(astillas(0.3, 30)), 0.0, 1.0)
    H.pegar(y, u(golpe_madera(300, 0.2, 0.03)), 0.0, 0.8)
    H.pegar(y, u(metal(0.5, R().uniform(650, 780), 0.9, 0.1)), 0.25, 0.8)
    return y


def reaparecer(meta):
    """Algo que vuelve a su sitio: un 'plop' suave con brillo."""
    y = z(0.8)
    H.pegar(y, u(H.S(pum(300, 600, 0.12, 0.03))), 0.0, 0.6)
    H.pegar(y, u(destellos(0.6, 8, 2000, 5500, 0.1)), 0.0, 0.7)
    return y


def cama(meta):
    """Se mete en la cama: el somier que cruje y la manta."""
    y = z(1.0)
    H.pegar(y, u(chirrido(0.35, 260, 330, 0.8)), 0.0, 0.6)
    H.pegar(y, u(chirrido(0.3, 300, 250, 0.8)), 0.35, 0.4)
    x = grabacion(meta, "CLOTHMvmt_ClothingMovement_OS_*.ogg", 0.0, 0.8)
    H.pegar(y, u(x) if x is not None else u(H.roce(0.7, 300, 3000, 0.4)), 0.05, 0.8)
    H.pegar(y, u(pum(90, 50, 0.3, 0.06)), 0.0, 0.5)
    return y


# --------------------------------------------------------------------------------------------------- bucles
def bucle_dia(meta):
    """El ambiente de día: viento suave a ráfagas y, si está el pack, pájaros y árboles a lo lejos."""
    d = 24.0
    y = u(viento(d + 1, 120, 900, 0.0, 0.12, 0.5))
    x = grabacion(meta, "WINDVege_LightWindTreesBirds_LOOP_*.ogg") if meta else None
    if x is not None:
        x = np.resize(x, len(y)); y = y + 0.8*u(H.paso_bajo(x, 6000, 2))
    return empalmar(y, 1.0)


def bucle_noche(meta):
    """El ambiente de noche: viento más frío, con ráfagas que silban entre las casas."""
    d = 24.0
    y = u(viento(d + 1, 70, 700, 0.35, 0.09, 0.75))
    y += 0.3*u(H.paso_bajo(H.ruido(d + 1), 60, 2))                   # el fondo que retumba
    return empalmar(y, 1.0)


def bucle_reloj(meta):
    """El reloj de la torre: tic... tac, uno por segundo."""
    y = z(2.0)
    for k, f in ((0, 2300), (1, 1900)):
        H.pegar(y, u(H.S(metal(0.12, f, 0.5, 0.012), golpe_madera(700, 0.12, 0.01))), k*1.0, 1.0)
        H.pegar(y, u(eco(metal(0.12, f, 0.5, 0.012), 0.6, 0.5, 2000, 0.01))[:int(0.6*H.SR)], k*1.0, 0.3)
    return y


def bucle_escoba(meta):
    """Ir en escoba: el aire que pasa deprisa, con ráfagas (el juego le sube el volumen y el tono con la velocidad)."""
    d = 6.0
    y = u(viento(d + 0.5, 200, 3000, 0.0, 0.6, 0.45)) + 0.4*u(H.banda(H.ruido(d + 0.5), 2500, 7000))
    return empalmar(y, 0.5)


def familias():
    return [("puerta_abrir", puerta_abrir, 0.07), ("puerta_cerrar", puerta_cerrar, 0.10),
            ("campana_torre", campana_torre, 0.12), ("campana_pequena", campana_pequena, 0.10),
            ("reja_subir", lambda m: reja_mover(m, 0.9), 0.06), ("reja_bajar", lambda m: reja_mover(m, 2.2), 0.05),
            ("reja_golpe", reja_golpe, 0.11),
            ("barricada_golpe", barricada_golpe, 0.10), ("barricada_rota", barricada_rota, 0.12),
            ("barricada_montar", barricada_montar, 0.07),
            ("hielo_resbalar", hielo_resbalar, 0.05),
            ("recoger", recoger, 0.05), ("recoger_pocion", recoger_pocion, 0.05), ("recoger_flechas", recoger_flechas, 0.05),
            ("hallazgo_roto", hallazgo_roto, 0.09), ("azada_rota", azada_rota, 0.09), ("reaparecer", reaparecer, 0.05),
            ("cama", cama, 0.06),
            ("bucle_dia", bucle_dia, 0.05), ("bucle_noche", bucle_noche, 0.06), ("bucle_reloj", bucle_reloj, 0.05),
            ("bucle_escoba", bucle_escoba, 0.08)]
