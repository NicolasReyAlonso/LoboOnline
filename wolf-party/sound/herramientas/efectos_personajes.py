"""Los sonidos de lo que hace cada personaje (tanda 2): zarpazo y rugido del lobo, pociones y escoba de la bruja, disparos,
recargas y hacha del cazador, arco y aletazo de Cupido, azada y voltereta del elfo, puñetazos y paradas de Papá Noel,
cartas y bola de la vidente, bastón y escudo de Baltasar, y lo de todos: beber, curarse y quedarse aturdido. Sin voces.

Lo usa hacer_efectos.py (familias()): cada función recibe "meta" (la carpeta de ogg del Oculus Audio Pack, o None para la
versión sintetizada) y devuelve una muestra mono a 48 kHz. Quien hace la acción suena con esto; quien la recibe ya suena
con golpe_* (tanda 1), así que aquí no va la carne del golpe: va el arma, el aire y la magia.
"""
import glob, os
import numpy as np
from scipy import signal
import soundfile as sf

import hacer_efectos as H


def R(): return H.RNG
def z(d): return np.zeros(int(d*H.SR))


# --------------------------------------------------------------------------------------------------- piezas
def grabacion(meta, patron, desde=0.0, hasta=None):
    """Una grabación del pack al azar entre las que casan con "patron" (o None), recortada a [desde, hasta] s."""
    if not meta: return None
    fs = sorted(glob.glob(os.path.join(meta, patron)))
    if not fs: return None
    x, sr = sf.read(fs[R().integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
    if sr != H.SR: x = signal.resample_poly(x, H.SR, sr)
    x = x[int(desde*H.SR):(int(hasta*H.SR) if hasta else None)]
    e = np.abs(x); i = np.nonzero(e > 0.05*e.max())[0]
    return x[max(0, i[0] - int(0.003*H.SR)):] if len(i) else x


def u(x): return x/H.rms(x)


def al_pico(x, largo, antes=0.004):
    """El golpe más fuerte de una grabación, solo él: desde "antes" s antes del pico y "largo" s en total."""
    if x is None: return None
    i = max(0, int(np.argmax(np.abs(x))) - int(antes*H.SR)); y = x[i:i + int(largo*H.SR)].copy()
    n = int(min(0.04, largo/4)*H.SR); y[-n:] *= np.linspace(1, 0, n)**2
    return y                     # a la misma sonoridad, para mezclar por proporciones


def filtro_movil(x, fc, q):
    """Paso banda resonante cuyo centro sigue la curva fc (Hz, una por muestra): el 'fshhh' de algo que corta el aire."""
    y = np.zeros_like(x); s1 = s2 = 0.0
    for n in range(len(x)):                                     # filtro de estado variable (Chamberlin)
        f = 2*np.sin(np.pi*min(fc[n], H.SR/6)/H.SR)
        lp = s2 + f*s1; hp = x[n] - lp - s1/q; bp = f*hp + s1
        s1, s2 = bp, lp; y[n] = bp
    return y


def silbido(d, f0, f1, q=1.6, pico=0.45):
    """Algo que pasa cortando el aire: ruido con un filtro que sube de f0 a f1 y vuelve, más fuerte en "pico" (fracción)."""
    n = int(d*H.SR); tt = np.linspace(0, 1, n)
    curva = np.where(tt < pico, tt/pico, 1 - (tt - pico)/(1 - pico))
    fc = f0 + (f1 - f0)*curva
    e = np.where(tt < pico, (tt/pico)**2.2, np.exp(-(tt - pico)/(0.18*(1 - pico))))
    return H.cola(filtro_movil(H.ruido(d), fc, q)*e, 0.15)


def silbido_meta(meta, k=1.0, cual="SWSH_Swoosh_OS_*.ogg"):
    x = grabacion(meta, cual)
    return None if x is None else H.tono(x, k)


def eco(x, t60=0.8, mezcla=0.25, corte=2500, pre=0.03):
    """Un poco de sala al aire libre: cola de ruido filtrado que se apaga en t60 s, empezando "pre" s después."""
    n = int(t60*H.SR); ir = H.paso_bajo(H.ruido(t60), corte, 2)*np.exp(-6.9*np.arange(n)/n)
    ir = np.concatenate([np.zeros(int(pre*H.SR)), ir]); ir /= np.sqrt(np.sum(ir**2))
    y = signal.fftconvolve(x, ir)[:len(x) + len(ir)]
    seco = np.concatenate([x, np.zeros(len(y) - len(x))])
    return seco + mezcla*y*H.rms(x)/max(H.rms(y), 1e-9)


def metal(d, f0, brillo=1.0, caida=0.06):
    """Clac de pieza de metal (cerrojo, cartucho, azada): parciales inarmónicos que se apagan deprisa."""
    r = [1.0, 2.32, 3.81, 5.43, 7.1]
    return H.S(H.modos([f0*k for k in r], [caida/(1 + 0.6*i) for i in range(5)], [1, 0.7*brillo, 0.5*brillo, 0.35, 0.2], d),
               0.6*H.clic(0.004, 1500, 9000))


def campana(f0, d=1.2, caida=0.5, brillo=0.6):
    r = [1.0, 2.76, 5.40, 8.93]
    return H.modos([f0*k for k in r], [caida, caida*0.5, caida*0.3, caida*0.2], [1, 0.5*brillo, 0.3*brillo, 0.2*brillo], d, 0.004)


def burbuja(f0, d=0.06):
    """Una burbuja que revienta: seno que sube deprisa y se apaga (la base de los líquidos)."""
    tt = H.t(d); f = f0*(1 + 2.5*tt/d); ph = 2*np.pi*np.cumsum(f)/H.SR
    return np.sin(ph)*H.env(len(tt), 0.001, d/4)


def burbujeo(d, densidad, lo, hi, d_burbuja=(0.02, 0.06)):
    y = z(d)
    for _ in range(int(d*densidad)):
        H.pegar(y, burbuja(R().uniform(lo, hi), R().uniform(*d_burbuja)), R().uniform(0, d*0.9), R().uniform(0.3, 1.0))
    return y


def cristales(d, n, lo=2500, hi=9000):
    """Trozos de cristal que caen y tintinean: muchos clics resonantes agudos, cada vez más sueltos."""
    y = z(d)
    for k in range(n):
        t0 = d*0.9*R().random()**1.8
        f = R().uniform(lo, hi)
        g = H.modos([f, f*1.53, f*2.1], [0.02, 0.012, 0.008], [1, 0.5, 0.3], 0.06, 0.0)
        H.pegar(y, g, t0, R().uniform(0.2, 1.0)*np.exp(-2.5*t0/d))
    return y


def rotura_cristal(meta):
    x = grabacion(meta, "GLASBrk_*.ogg")
    y = z(0.9)
    H.pegar(y, 0.9*u(H.clic(0.01, 1500, 12000)), 0.0)                          # el chasquido del vidrio al ceder
    H.pegar(y, 0.6*u(cristales(0.8, 45)), 0.005)
    if x is not None: H.pegar(y, 1.2*u(x[:int(0.9*H.SR)]), 0.0)
    return y


def salpicadura(meta, d=0.5):
    """Líquido que se derrama de golpe: ruido medio que cae + burbujas."""
    y = z(d)
    H.pegar(y, u(H.banda(H.ruido(d), 300, 3500)*H.env(int(d*H.SR), 0.004, 0.09)), 0.0)
    H.pegar(y, 0.5*u(burbujeo(d, 60, 300, 1400)), 0.02)
    x = grabacion(meta, "GORESqsh_BloodSquishSlimy_OS_*.ogg")
    if x is not None: H.pegar(y, 0.7*u(x[:int(d*H.SR)]), 0.0)
    return y


def destellos(d, n, lo=1800, hi=5200, ataque=0.15):
    """Magia: muchas campanitas agudas que aparecen y se apagan, con un brillo de fondo."""
    y = z(d)
    for k in range(n):
        t0 = d*0.75*R().random()
        H.pegar(y, campana(R().uniform(lo, hi), 0.5, R().uniform(0.08, 0.25), 0.3), t0, R().uniform(0.3, 1.0))
    aire = H.banda(H.ruido(d), lo, hi*1.5)*H.env(int(d*H.SR), d*ataque, d*0.3)
    return y + 0.15*u(aire)*H.rms(y)


def golpe_madera(f0=180, d=0.25, caida=0.04):
    return H.S(H.modos([f0, f0*2.6, f0*4.1, f0*6.3], [caida, caida*0.6, caida*0.4, caida*0.25], [1, 0.6, 0.4, 0.2], d),
               0.5*H.clic(0.006, 800, 6000))


def pum(f0, f1, d, caida):                                          # un golpe grave (explosión, onda, pisotón)
    return H.golpe_sordo(f0, f1, d, caida)


# --------------------------------------------------------------------------------------------------- lobo
def zarpazo(meta):
    """El brazo que barre y las garras que rasgan el aire: silbido grave y tres arañazos casi a la vez."""
    y = z(0.6)
    w = silbido_meta(meta, 0.75) if meta else None
    H.pegar(y, u(silbido(0.4, 250, 1400, 1.4, 0.3)), 0.0, 0.8)
    if w is not None: H.pegar(y, u(w[:int(0.5*H.SR)]), 0.0, 1.0)
    for k in range(3):                                              # tres garras
        a = H.banda(H.ruido(0.07), 1800, 7000)*H.env(int(0.07*H.SR), 0.004, 0.018)
        H.pegar(y, 0.55*u(a), 0.09 + 0.014*k + R().uniform(-0.004, 0.004))
    return y


def gruñido(d, f0, aspereza=1.0):
    """Gruñido de bestia sintetizado (no es una voz humana): pulso grave áspero con formantes de garganta enorme."""
    n = int(d*H.SR); tt = np.arange(n)/H.SR
    f = f0*(1 + 0.06*np.sin(2*np.pi*3.1*tt) + 0.03*H.paso_bajo(H.ruido(d), 8, 2)*8)
    ph = np.cumsum(f)/H.SR
    saw = 2*(ph % 1) - 1
    am = 1 + 0.55*aspereza*np.sign(np.sin(2*np.pi*f0*0.42*tt))*np.abs(np.sin(2*np.pi*27*tt))
    x = saw*am + 0.35*aspereza*H.banda(H.ruido(d), 200, 2500)
    return sum(g*H.banda(x, fc*0.75, fc*1.3, 2) for fc, g in ((260, 1.0), (620, 0.7), (1150, 0.4), (2400, 0.15)))


def rugido(meta):
    """El rugido del lobo, de principio a fin: crece hasta la boca abierta del todo (0,6 s, cuando empuja) y se apaga."""
    d = 1.5; n = int(d*H.SR); tt = np.arange(n)/H.SR
    e = np.clip(tt/0.6, 0, 1)**1.6*np.exp(-np.maximum(tt - 0.62, 0)/0.33)
    y = u(gruñido(d, R().uniform(52, 60)))*e
    sub = H.paso_bajo(H.ruido(d), 120, 4)*e
    y = y + 0.6*u(sub)*e.max()
    x = grabacion(meta, "CREAHmn_*Effort_OS_*.ogg") if meta else None
    if x is not None:                                               # un gigante del pack, más grave aún
        x = H.tono(x, 0.62)[:n]; x = x*np.hanning(len(x))**0.3
        H.pegar(y, 0.9*u(x), 0.12)
    c = grabacion(meta, "CREAMnstr_CreatureCreepy_OS_*.ogg") if meta else None
    if c is not None: H.pegar(y, 0.45*u(H.tono(c[:int(1.2*H.SR)], 0.8)), 0.25)
    return y


def rugido_onda(meta):
    """La onda del rugido que empuja: un golpe de aire grave."""
    y = z(0.8)
    H.pegar(y, u(pum(80, 32, 0.7, 0.16)), 0.0, 1.0)
    H.pegar(y, u(H.paso_bajo(H.ruido(0.6), 400, 2)*H.env(int(0.6*H.SR), 0.01, 0.12)), 0.0, 0.7)
    return y


# --------------------------------------------------------------------------------------------------- bruja
def pocion_lanzar(meta):
    """La botella que sale volando: silbido corto y el líquido que se menea dentro."""
    y = z(0.45)
    w = silbido_meta(meta, 1.3, "WHSH_WhooshSmall_OS_*.ogg")
    H.pegar(y, u(w[:int(0.4*H.SR)]) if w is not None else u(silbido(0.3, 600, 2600, 1.8, 0.35)), 0.0)
    H.pegar(y, 0.45*u(burbujeo(0.25, 50, 500, 1300, (0.015, 0.03))), 0.03)
    return y


def pocion_roja(meta):
    """La roja revienta y empuja: cristal roto, el líquido y un 'buf' de explosión pequeña."""
    y = z(1.1)
    H.pegar(y, u(rotura_cristal(meta)), 0.0, 1.0)
    H.pegar(y, u(salpicadura(meta)), 0.01, 0.6)
    b = H.paso_bajo(H.ruido(0.7), 900, 2)*H.env(int(0.7*H.SR), 0.004, 0.11)
    H.pegar(y, u(b), 0.0, 0.9); H.pegar(y, u(pum(110, 40, 0.5, 0.1)), 0.0, 0.8)
    return eco(y, 0.6, 0.2)


def pocion_azul(meta):
    """La azul (vitalidad) se rompe y cura: cristal, líquido y un brillo mágico que sube."""
    y = z(1.4)
    H.pegar(y, u(rotura_cristal(meta)), 0.0, 0.8)
    H.pegar(y, u(salpicadura(meta, 0.4)), 0.01, 0.4)
    H.pegar(y, u(curar(meta)), 0.12, 0.8)
    return y


def escoba_montar(meta):
    """Se sube a la escoba: roce de capa y un 'fsss' que la levanta."""
    y = z(0.8)
    x = grabacion(meta, "CLOTHMvmt_ClothingMovement_OS_*.ogg", 0.0, 0.7)
    if x is not None: H.pegar(y, u(x), 0.0, 0.8)
    else: H.pegar(y, u(H.roce(0.5, 300, 3500, 0.6)), 0.0, 0.8)
    H.pegar(y, u(silbido(0.6, 300, 1600, 1.2, 0.6)), 0.1, 0.7)
    H.pegar(y, 0.6*u(destellos(0.6, 6, 2500, 6000)), 0.2, 0.5)
    return y


def escoba_bajar(meta):
    y = z(0.5)
    H.pegar(y, u(silbido(0.35, 1400, 300, 1.2, 0.2)), 0.0, 0.7)
    H.pegar(y, u(golpe_madera(160, 0.2, 0.03)), 0.25, 0.5)
    return y


# --------------------------------------------------------------------------------------------------- cazador
def disparo(meta, cual):
    """Un tiro al aire libre. Escopeta: estampido gordo y grave. Rifle: chasquido seco y agudo que restalla lejos."""
    escopeta = cual == "escopeta"
    d = 1.6; y = z(d)
    H.pegar(y, u(H.clic(0.006, 1500 if escopeta else 2500, 14000)), 0.0, 1.3)     # la detonación
    cuerpo = H.banda(H.ruido(0.25), 120 if escopeta else 400, 5000 if escopeta else 9000)
    cuerpo *= H.env(len(cuerpo), 0.0008, 0.035 if escopeta else 0.018)
    H.pegar(y, u(cuerpo), 0.0, 1.6)
    H.pegar(y, u(pum(150 if escopeta else 220, 45, 0.4, 0.07 if escopeta else 0.035)), 0.0, 1.4 if escopeta else 0.7)
    if not escopeta:                                                # el restallido de la bala
        H.pegar(y, u(H.paso_alto(H.ruido(0.01), 3000)*H.env(int(0.01*H.SR), 0.0003, 0.002)), 0.002, 0.8)
    y = eco(y, 1.3 if escopeta else 1.6, 0.35 if escopeta else 0.45, 1800 if escopeta else 3000, 0.04)
    rebote = H.paso_bajo(y[:int(0.4*H.SR)], 1500, 2)                # el tiro que vuelve del monte
    H.pegar(y, 0.25*rebote, R().uniform(0.22, 0.32))
    return y


def recargar_abrir(meta):
    """Abrir la escopeta (o tirar del cerrojo): chasquido de metal y muelle."""
    y = z(0.35)
    x = grabacion(meta, "MECHLvr_LeverPull_OS_*.ogg", 0.0, 0.3)
    if x is not None: H.pegar(y, u(x), 0.0, 0.9)
    H.pegar(y, u(metal(0.2, R().uniform(1300, 1600), 1.0, 0.05)), 0.0, 1.0)
    H.pegar(y, u(metal(0.15, R().uniform(2100, 2500), 0.6, 0.03)), R().uniform(0.06, 0.09), 0.6)
    return y


def recargar_cerrar(meta):
    """Cerrar la escopeta: clac más gordo."""
    y = z(0.3)
    H.pegar(y, u(metal(0.25, R().uniform(900, 1100), 1.2, 0.06)), 0.0, 1.0)
    H.pegar(y, u(golpe_madera(220, 0.15, 0.02)), 0.0, 0.6)
    return y


def cartucho(meta):
    """Un cartucho o una bala que entra: clic de latón y plástico."""
    y = z(0.2)
    x = grabacion(meta, "BLLTShel_ShellCasingMetal_OS_*.ogg", 0.0, 0.15)
    if x is not None: H.pegar(y, u(x), 0.0, 0.5)
    H.pegar(y, u(metal(0.12, R().uniform(2600, 3200), 0.8, 0.02)), 0.0, 1.0)
    H.pegar(y, u(H.clic(0.008, 600, 4000)), 0.03, 0.6)
    return y


def coger_arma(meta):
    """Coge un arma de la espalda: roce de correa y el arma que golpea la mano."""
    y = z(0.5)
    x = grabacion(meta, "CLOTHMvmt_MovementWithGear_OS_*.ogg", 0.0, 0.4)
    H.pegar(y, u(x) if x is not None else u(H.roce(0.3, 400, 4000, 0.7)), 0.0, 0.8)
    H.pegar(y, u(golpe_madera(260, 0.2, 0.025)), 0.2, 0.8)
    H.pegar(y, u(metal(0.15, 1800, 0.5, 0.02)), 0.21, 0.4)
    return y


def hachazo(meta):
    """El hacha baja y se clava: silbido grave y golpe seco de filo en el suelo."""
    y = z(0.8)
    H.pegar(y, u(silbido(0.18, 300, 1100, 1.3, 0.8)), 0.0, 0.7)
    x = al_pico(grabacion(meta, "WEAPAxe_WoodCutAxe_OS_*.ogg"), 0.45)
    if x is not None: H.pegar(y, u(x), 0.1, 1.0)
    H.pegar(y, u(golpe_madera(140, 0.3, 0.05)), 0.1, 0.8)
    H.pegar(y, u(pum(120, 50, 0.3, 0.05)), 0.1, 0.6)
    return y


# --------------------------------------------------------------------------------------------------- cupido
def aletazo(meta):
    """Un aletazo para el doble salto: 'fuump' de plumas que empujan el aire."""
    y = z(0.5)
    a = H.paso_bajo(H.ruido(0.35), 1200, 2)*H.env(int(0.35*H.SR), 0.03, 0.07)
    H.pegar(y, u(a), 0.0, 1.0)
    H.pegar(y, u(H.crujido(0.25, 900, 1500, 6000)), 0.02, 0.35)                # las plumas
    x = grabacion(meta, "CLOTHFlp_FlagFlapping_LOOP_*.ogg", 1.0, 1.35) if meta else None
    if x is not None: H.pegar(y, u(x*np.hanning(len(x))), 0.0, 0.6)
    return y


def arco(meta):
    """Disparar el arco: la cuerda que vibra (tuang) y la flecha que sale."""
    f0 = R().uniform(95, 115); d = 0.7; n = int(d*H.SR)
    L = int(H.SR/f0); buf = R().standard_normal(L)*0.6; y = np.zeros(n); i = 0
    for k in range(n):                                              # cuerda (Karplus-Strong)
        y[k] = buf[i]; j = (i + 1) % L
        buf[i] = 0.996*0.5*(buf[i] + buf[j]); i = j
    y = H.paso_bajo(y, 3000, 2)*H.env(n, 0.001, 0.18)
    s = z(0.8)
    H.pegar(s, u(H.clic(0.005, 800, 6000)), 0.0, 0.8)
    H.pegar(s, u(y), 0.0, 1.0)
    H.pegar(s, u(silbido(0.25, 1200, 4000, 2.2, 0.3)), 0.01, 0.4)
    return s


def flecha_clavada(meta):
    """La flecha se clava: golpe seco y la flecha que vibra un momento."""
    y = z(0.4)
    H.pegar(y, u(golpe_madera(R().uniform(380, 450), 0.15, 0.02)), 0.0, 1.0)
    tt = H.t(0.25); vib = np.sin(2*np.pi*R().uniform(55, 70)*tt)*(1 + np.sin(2*np.pi*14*tt))*np.exp(-tt/0.07)
    H.pegar(y, u(H.banda(vib, 40, 2000, 2)), 0.005, 0.45)
    return y


def enamorados(meta):
    """Dos que se enamoran: arpegio de campanitas que sube y un brillo."""
    y = z(1.6)
    base = R().uniform(880, 990)
    for k, m in enumerate((1, 1.26, 1.5, 2.0)):                      # do mi sol do
        H.pegar(y, campana(base*m, 1.0, 0.45, 0.35), 0.09*k, 0.8)
    H.pegar(y, 0.5*u(destellos(1.2, 14, 3000, 7000)), 0.05, 0.6)
    x = grabacion(meta, "UIMisc_BelltreeUp_OS_*.ogg")
    if x is not None: H.pegar(y, u(x[:int(1.2*H.SR)]), 0.0, 0.5)
    return y


# --------------------------------------------------------------------------------------------------- elfo
def azadazo(meta):
    """La azada que baja: silbido y el hierro que muerde (clac metálico con tierra helada)."""
    y = z(0.7)
    H.pegar(y, u(silbido(0.16, 400, 1500, 1.3, 0.8)), 0.0, 0.6)
    x = al_pico(grabacion(meta, "METLImpt_MetalHitSurface_OS_*.ogg"), 0.3)
    if x is not None: H.pegar(y, u(x), 0.1, 0.9)
    H.pegar(y, u(metal(0.4, R().uniform(700, 820), 0.9, 0.09)), 0.1, 0.8)
    H.pegar(y, u(H.crujido(0.2, 500, 800, 6000)), 0.1, 0.5)
    return y


def voltereta(meta):
    """La voltereta en el aire: ropa que da la vuelta."""
    y = z(0.6)
    x = grabacion(meta, "CLOTHMvmt_ClothingMovement_OS_*.ogg", 0.0, 0.55)
    H.pegar(y, u(x) if x is not None else u(H.roce(0.45, 400, 4000, 0.5)), 0.0, 0.8)
    H.pegar(y, u(silbido(0.45, 500, 2000, 1.4, 0.5)), 0.0, 0.7)
    return y


# --------------------------------------------------------------------------------------------------- papá noel
def punetazo(meta, fuerte):
    """El puño que sale (el golpe en sí lo pone quien lo recibe): silbido corto; el tercero, más grave y largo."""
    y = z(0.45)
    w = silbido_meta(meta, 0.8 if fuerte else 1.05, "WHSH_WhooshMedium_OS_*.ogg" if fuerte else "WHSH_WhooshSmall_OS_*.ogg")
    if w is not None: H.pegar(y, u(w[:int(0.4*H.SR)]), 0.0, 1.0)
    H.pegar(y, u(silbido(0.3 if fuerte else 0.2, 250 if fuerte else 400, 1300, 1.4, 0.35)), 0.0, 0.8)
    H.pegar(y, u(H.roce(0.2, 500, 4000, 0.4)), 0.0, 0.3)            # la manga
    return y


def parada(meta):
    """Encaja el golpe con la guardia: golpe sordo de guante grueso contra brazo."""
    y = z(0.35)
    H.pegar(y, u(pum(170, 90, 0.25, 0.04)), 0.0, 1.0)
    H.pegar(y, u(H.banda(H.ruido(0.12), 200, 1500)*H.env(int(0.12*H.SR), 0.001, 0.02)), 0.0, 0.8)
    return y


def parry(meta):
    """Desvía el golpe a tiempo: chasquido limpio, el aire que se aparta y un brillo corto."""
    y = z(0.8)
    H.pegar(y, u(H.clic(0.008, 1200, 9000)), 0.0, 1.0)
    H.pegar(y, u(pum(240, 120, 0.15, 0.02)), 0.0, 0.7)
    H.pegar(y, u(silbido(0.3, 1800, 600, 1.5, 0.15)), 0.01, 0.6)
    H.pegar(y, u(campana(R().uniform(1500, 1700), 0.6, 0.25, 0.5)), 0.0, 0.5)
    return y


# --------------------------------------------------------------------------------------------------- vidente
def carta_lanzar(meta):
    """La carta sale de los dedos: chasquido de cartulina y silbido fino."""
    y = z(0.35)
    x = grabacion(meta, "PAPRHndl_*.ogg", 0.0, 0.12)
    H.pegar(y, u(x) if x is not None else u(H.clic(0.01, 2000, 9000)), 0.0, 0.8)
    H.pegar(y, u(silbido(0.25, 1500, 5500, 2.5, 0.3)), 0.01, 0.8)
    return y


def carta_clavada(meta):
    """La carta se clava: 'tac' seco y fino."""
    y = z(0.25)
    H.pegar(y, u(golpe_madera(R().uniform(650, 800), 0.1, 0.012)), 0.0, 1.0)
    H.pegar(y, u(H.clic(0.004, 3000, 10000)), 0.0, 0.6)
    return y


def inspeccion(meta):
    """Mira en la bola de cristal: un zumbido de cristal que crece y se apaga, con destellos."""
    d = 1.6; n = int(d*H.SR); tt = np.arange(n)/H.SR
    e = np.sin(np.pi*np.clip(tt/d, 0, 1))**1.5
    f0 = R().uniform(520, 600)
    tono_ = sum(a*np.sin(2*np.pi*f0*k*tt*(1 + 0.003*np.sin(2*np.pi*5*tt)))
                for k, a in ((1, 1.0), (2.01, 0.4), (3.02, 0.25), (4.7, 0.12)))
    y = u(tono_*e*(1 + 0.25*np.sin(2*np.pi*6.5*tt)))
    H.pegar(y, 0.6*u(destellos(1.3, 12, 2200, 6000)), 0.15)
    x = grabacion(meta, "MAGSpel_MagicSpell_OS_*.ogg")
    if x is not None: H.pegar(y, 0.6*u(x[:n]), 0.1)
    return y


def teleporte(meta):
    """El teletransporte de la carta: un barrido de cristal que sube como si se fuera por un tubo, con destellos."""
    d = 0.7; n = int(d*H.SR); tt = np.arange(n)/H.SR
    f = 260*np.exp(np.log(1500/260)*np.clip(tt/0.45, 0, 1))
    ph = 2*np.pi*np.cumsum(f)/H.SR
    e = H.env(n, 0.01, 0.18)*np.clip(1.4 - tt/d, 0, 1)
    y = u(sum(a*np.sin(ph*k + 0.4*np.sin(2*np.pi*9*tt)) for k, a in ((1, 1.0), (1.5, 0.35), (2.01, 0.3), (3.0, 0.12)))*e)
    H.pegar(y, 0.5*u(destellos(0.6, 14, 2600, 7000, 0.05)), 0.08)
    H.pegar(y, 0.35*u(silbido(0.5, 600, 4000, 1.4, 0.3)), 0.0)
    x = grabacion(meta, "MAGSpel_MagicSpell_OS_*.ogg")
    if x is not None: H.pegar(y, 0.45*u(H.tono(x, 1.3)[:n]), 0.02)
    return eco(y, 0.5, 0.18)


def resbalon(meta):
    """El resbalón del plátano: un silbato de émbolo que sube de golpe y el roce del pie que se va."""
    d = 0.55; n = int(d*H.SR); tt = np.arange(n)/H.SR
    f0 = R().uniform(420, 500)
    f = f0*np.exp(np.log(3.2)*np.clip(tt/0.28, 0, 1)**0.8)
    ph = 2*np.pi*np.cumsum(f*(1 + 0.012*np.sin(2*np.pi*7*tt)))/H.SR
    e = H.env(n, 0.008, 0.12)*np.clip(1.3 - tt/0.42, 0, 1)
    y = u((np.sin(ph) + 0.18*np.sin(2*ph) + 0.05*H.ruido(d)[:n])*e)
    roce = filtro_movil(H.ruido(0.25), np.linspace(1800, 900, int(0.25*H.SR)), 1.2)*H.env(int(0.25*H.SR), 0.005, 0.08)
    H.pegar(y, 0.55*u(roce), 0.0)
    return y


# --------------------------------------------------------------------------------------------------- baltasar
def bastonazo(meta):
    """El bastón que barre: silbido grave y ancho (el golpe lo pone quien lo recibe)."""
    y = z(0.6)
    w = silbido_meta(meta, 0.7, "WHSH_WhooshMedium_OS_*.ogg")
    if w is not None: H.pegar(y, u(w[:int(0.5*H.SR)]), 0.0, 1.0)
    H.pegar(y, u(silbido(0.42, 200, 1000, 1.3, 0.4)), 0.0, 0.9)
    return y


def bastonazo_da(meta):
    """El bastón que da en alguien: el palo duro, encima del golpe en la carne."""
    y = z(0.4)
    x = al_pico(grabacion(meta, "WOODImpt_LargeWoodDrop_OS_*.ogg"), 0.22)
    if x is not None: H.pegar(y, u(x), 0.0, 0.8)
    H.pegar(y, u(golpe_madera(R().uniform(230, 270), 0.3, 0.035)), 0.0, 1.0)
    return y


def escudo_lanzar(meta):
    """El escudo sale volando hacia el aliado: silbido mágico que se aleja."""
    y = z(0.9)
    H.pegar(y, u(silbido(0.7, 600, 2400, 2.0, 0.3)), 0.0, 0.8)
    H.pegar(y, u(destellos(0.8, 10, 1500, 4500, 0.05)), 0.0, 0.7)
    return y


def escudo_puesto(meta):
    """El escudo se pone: 'vuuum' dorado que sube y queda zumbando un momento."""
    d = 1.2; n = int(d*H.SR); tt = np.arange(n)/H.SR
    f = 180 + 160*np.clip(tt/0.25, 0, 1)
    ph = 2*np.pi*np.cumsum(f)/H.SR
    zumbido = (np.sin(ph) + 0.5*np.sin(2*ph) + 0.3*np.sin(3.01*ph))*H.env(n, 0.06, 0.35)
    y = u(zumbido)
    H.pegar(y, 0.7*u(destellos(1.0, 10, 1200, 3800, 0.1)), 0.03)
    x = grabacion(meta, "UIMisc_Powerup_OS_*.ogg")
    if x is not None: H.pegar(y, 0.5*u(x[:n]), 0.0)
    return y


def escudo_golpeado(meta):
    """Un golpe que para el escudo: 'tonk' de energía con eco metálico."""
    y = z(0.7)
    H.pegar(y, u(metal(0.6, R().uniform(420, 480), 0.7, 0.18)), 0.0, 1.0)
    H.pegar(y, u(pum(200, 100, 0.2, 0.03)), 0.0, 0.7)
    x = grabacion(meta, "WEAPSwrd_SwordClash_OS_*.ogg", 0.0, 0.5)
    if x is not None: H.pegar(y, u(x), 0.0, 0.45)
    return y


def escudo_roto(meta):
    """El escudo se rompe a golpes: estallido de cristal mágico."""
    y = z(1.2)
    H.pegar(y, u(H.clic(0.012, 1200, 12000)), 0.0, 1.0)
    H.pegar(y, u(cristales(1.0, 60, 1800, 8000)), 0.0, 1.0)
    H.pegar(y, u(pum(160, 60, 0.4, 0.07)), 0.0, 0.7)
    x = grabacion(meta, "GLASBrk_WindowPaneSmallBreak_OS_*.ogg")
    if x is not None: H.pegar(y, u(x[:int(1.1*H.SR)]), 0.0, 0.8)
    return y


def escudo_fin(meta):
    """Se le acaba el tiempo al escudo: un brillo que baja y se apaga."""
    d = 0.9; n = int(d*H.SR); tt = np.arange(n)/H.SR
    f = 340 - 160*tt/d; ph = 2*np.pi*np.cumsum(f)/H.SR
    y = u((np.sin(ph) + 0.4*np.sin(2*ph))*H.env(n, 0.01, 0.25))
    H.pegar(y, 0.4*u(destellos(0.7, 5, 1200, 3000)), 0.0)
    return y


# --------------------------------------------------------------------------------------------------- todos
def beber(meta):
    """Destapa la botella y bebe: el corcho y tres tragos (líquido en la botella, no la garganta)."""
    y = z(1.4)
    pop = H.S(burbuja(R().uniform(380, 450), 0.03), 0.4*H.clic(0.006, 800, 5000))
    H.pegar(y, u(pop), 0.0, 1.0)
    for k in range(3):                                              # glug, glug, glug
        g = H.S(burbuja(R().uniform(170, 230), 0.09), 0.6*burbujeo(0.15, 80, 400, 1100, (0.01, 0.03)))
        H.pegar(y, u(H.paso_bajo(g, 1800, 2)), 0.45 + 0.24*k + R().uniform(-0.02, 0.02), 0.8)
    return y


def curar(meta):
    """Se cura: brillo cálido que sube."""
    y = z(1.1)
    base = R().uniform(620, 700)
    for k, m in enumerate((1, 1.25, 1.5)):
        H.pegar(y, campana(base*m, 0.9, 0.4, 0.3), 0.07*k, 0.7)
    H.pegar(y, 0.5*u(destellos(0.9, 10, 2000, 5000, 0.3)), 0.0)
    x = grabacion(meta, "MAGSpel_MagicSpell_OS_*.ogg")
    if x is not None: H.pegar(y, 0.4*u(x[:int(1.0*H.SR)]), 0.0)
    return y


def aturdido(meta):
    """Se queda aturdido: pajaritos, o mejor, estrellitas de dibujo que dan vueltas (tres 'tin' con vibrato)."""
    y = z(1.2)
    notas = R().permutation([1760, 2093, 2349, 2637])[:3]
    for k, f in enumerate(notas):
        tt = H.t(0.3); ph = 2*np.pi*f*tt + 0.6*np.sin(2*np.pi*11*tt)
        H.pegar(y, np.sin(ph)*H.env(len(tt), 0.004, 0.08), 0.16*k + 0.1, 0.6)
    H.pegar(y, 0.3*pum(200, 120, 0.2, 0.04)*np.abs(y).max(), 0.0)
    return y


def familias():
    """(nombre, función(meta), sonoridad RMS) de esta tanda."""
    f = [("zarpazo", zarpazo, 0.10), ("rugido", rugido, 0.13), ("rugido_onda", rugido_onda, 0.12),
         ("pocion_lanzar", pocion_lanzar, 0.06), ("pocion_roja", pocion_roja, 0.12), ("pocion_azul", pocion_azul, 0.10),
         ("escoba_montar", escoba_montar, 0.07), ("escoba_bajar", escoba_bajar, 0.07),
         ("disparo_escopeta", lambda m: disparo(m, "escopeta"), 0.16), ("disparo_rifle", lambda m: disparo(m, "rifle"), 0.14),
         ("recargar_abrir", recargar_abrir, 0.07), ("recargar_cerrar", recargar_cerrar, 0.08), ("cartucho", cartucho, 0.05),
         ("coger_arma", coger_arma, 0.06), ("hachazo", hachazo, 0.12),
         ("aletazo", aletazo, 0.08), ("arco", arco, 0.08), ("flecha_clavada", flecha_clavada, 0.08),
         ("enamorados", enamorados, 0.08),
         ("azadazo", azadazo, 0.11), ("voltereta", voltereta, 0.06),
         ("punetazo", lambda m: punetazo(m, False), 0.07), ("punetazo_fuerte", lambda m: punetazo(m, True), 0.09),
         ("parada", parada, 0.10), ("parry", parry, 0.10),
         ("carta_lanzar", carta_lanzar, 0.05), ("carta_clavada", carta_clavada, 0.06), ("inspeccion", inspeccion, 0.07),
         ("teleporte", teleporte, 0.08), ("resbalon", resbalon, 0.07),
         ("bastonazo", bastonazo, 0.09), ("bastonazo_da", bastonazo_da, 0.10),
         ("escudo_lanzar", escudo_lanzar, 0.07), ("escudo_puesto", escudo_puesto, 0.08),
         ("escudo_golpeado", escudo_golpeado, 0.10), ("escudo_roto", escudo_roto, 0.12), ("escudo_fin", escudo_fin, 0.06),
         ("beber", beber, 0.06), ("curar", curar, 0.07), ("aturdido", aturdido, 0.06)]
    return f
