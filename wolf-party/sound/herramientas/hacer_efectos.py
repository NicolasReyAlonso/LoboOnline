"""Efectos de sonido provisionales del juego: los del cuerpo (pasos, saltos, aterrizajes, golpes, caídas, agarrarse y
trepar, aquí), los de lo que hace cada personaje (efectos_personajes.py), los del pueblo (efectos_pueblo.py), los
de la partida (efectos_partida.py) y los de los menús (efectos_menu.py).

    python3 sound/herramientas/hacer_efectos.py [--meta <carpeta ogg del Oculus Audio Pack>] [--solo prefijo,prefijo...]

--solo rehace solo los sonidos cuyo nombre empieza por alguno de esos prefijos y deja los demás como estén.

Cada sonido sale en sound/efectos/sint/<nombre>/NN.ogg (sintetizado aquí, nuestro) y, si se da --meta, también en
sound/efectos/meta/<nombre>/NN.ogg (hecho con grabaciones del Oculus Audio Pack 01 de Meta, CC BY 4.0: ver
sound/efectos/meta/CREDITOS.md). El juego usa los de meta/ si están y si no los sintetizados: para quitar los de Meta basta
con borrar esa carpeta (y con ella la obligación de citarlos). sound/efectos/catalogo.json dice qué hay de cada uno.

Los pasos son dos capas mezcladas aquí: el suelo (nieve, piedra, madera, tejas, hielo) y el pie de cada personaje
(pezuña, bota pesada, bota, tacón, zapatito), que en la nieve suena amortiguado y en lo duro nítido. Todo es mono a 48 kHz,
con la misma sonoridad (RMS) en cada familia: el volumen de cada personaje lo pone el juego (Sonidos.gd).
Semilla fija por sonido: rehacerlo da los mismos archivos, y añadir sonidos nuevos no cambia los que ya había.
"""
import os, sys, json, glob, shutil, subprocess, tempfile, zlib
import numpy as np
from scipy import signal
import soundfile as sf

SR = 48000
AQUI = os.path.dirname(os.path.abspath(__file__))
EFECTOS = os.path.normpath(os.path.join(AQUI, "..", "efectos"))
RNG = np.random.default_rng(7)
SUELOS = ("nieve", "piedra", "madera", "tejas", "hielo")
PIES = ("pezuna", "bota_pesada", "bota", "tacon", "zapatito")
VARIANTES = 5
BLANDO = ("nieve",)                     # el pie suena amortiguado


# --------------------------------------------------------------------------------------------------- piezas sueltas
def t(d): return np.arange(int(d*SR))/SR
def ruido(d): return RNG.standard_normal(int(d*SR))
def banda(x, lo, hi, orden=4):
    lo = max(lo, 20.0); hi = min(hi, SR/2 - 100)
    return signal.sosfilt(signal.butter(orden, [lo, hi], "bandpass", fs=SR, output="sos"), x)
def paso_bajo(x, f, orden=4): return signal.sosfilt(signal.butter(orden, f, "lowpass", fs=SR, output="sos"), x)
def paso_alto(x, f, orden=4): return signal.sosfilt(signal.butter(orden, f, "highpass", fs=SR, output="sos"), x)
def env(n, ataque, caida):
    """Envolvente: sube en 'ataque' s y cae exponencial con constante 'caida' s."""
    tt = np.arange(n)/SR; a = np.clip(tt/max(ataque, 1e-4), 0, 1)
    return a*np.exp(-np.maximum(tt - ataque, 0)/caida)
def cola(x, f=0.25):
    """Apaga el último 'f' de la pieza (si no, el corte de una resonancia que aún suena hace clic)."""
    n = int(len(x)*f)
    if n > 1: x = x.copy(); x[-n:] *= np.cos(np.linspace(0, np.pi/2, n))**2
    return x
def pegar(dst, x, en, g=1.0):
    i = int(en*SR); n = min(len(x), len(dst) - i)
    if n > 0: dst[i:i + n] += g*x[:n]
    return dst
def modos(frecs, caidas, amps, d, desafina=0.03):
    """Resonancias amortiguadas (golpe sobre un sólido): cada modo un seno que cae exponencial."""
    tt = t(d); y = np.zeros_like(tt)
    for f, c, a in zip(frecs, caidas, amps):
        f *= 1 + RNG.uniform(-desafina, desafina)
        y += a*np.sin(2*np.pi*f*tt + RNG.uniform(0, 2*np.pi))*np.exp(-tt/c)
    return cola(y)
def clic(d, lo, hi): x = banda(ruido(d), lo, hi); return x*env(len(x), 0.0005, d/4)
def golpe_sordo(f0, f1, d, caida):
    """Seno que baja de f0 a f1 (el 'pum' de un cuerpo o una bota)."""
    tt = t(d); f = f1 + (f0 - f1)*np.exp(-tt/(d/4)); ph = 2*np.pi*np.cumsum(f)/SR
    return cola(np.sin(ph)*env(len(tt), 0.002, caida))
def crujido(d, densidad, lo=900, hi=7000, grano=(0.002, 0.007)):
    """Nieve que se compacta: muchos granos cortos de ruido, densos al principio y cada vez más sueltos."""
    y = np.zeros(int(d*SR)); n = int(densidad*d)
    for k in range(n):
        u = RNG.random()**2.2; ti = u*d*0.85                     # casi todos al principio: la nieve cede de golpe
        g = RNG.uniform(*grano); x = ruido(g)*np.hanning(int(g*SR))
        pegar(y, x, ti, RNG.pareto(2.5)*np.exp(-3.0*u))          # unos pocos chasquidos fuertes entre muchos flojos
    return banda(y, lo, hi, 2)
def roce(d, lo, hi, aspereza=0.5):
    """Arrastrar el pie: ruido de banda con granos (más áspero cuanto más 'aspereza')."""
    x = banda(ruido(d), lo, hi); g = crujido(d, 900, lo, hi, (0.001, 0.003))
    return (x*(1 - aspereza) + g*aspereza)*env(len(x), d*0.15, d*0.35)
def S(*xs):
    """Suma de piezas de distinta duración (las cortas se rellenan con silencio)."""
    y = np.zeros(max(len(x) for x in xs))
    for x in xs: y[:len(x)] += x
    return y
def rms(x): return float(np.sqrt(np.mean(x**2)) + 1e-12)
def normal(x, objetivo=0.12):
    x = x - np.mean(x); x = x/rms(x)*objetivo; p = np.abs(x).max()
    return x*(0.95/p) if p > 0.95 else x
def recortar(x, umbral=0.002, cola=0.03):
    """Quita el silencio del principio (el juego lo toca en el instante del golpe) y del final, y deja una caída suave."""
    e = np.abs(x); i = np.nonzero(e > umbral*e.max())[0]
    ini = max(0, np.nonzero(e > 0.05*e.max())[0][0] - int(0.003*SR))
    fin = min(len(x), (i[-1] if len(i) else len(x)) + int(cola*SR)); x = x[ini:fin].copy()
    m = int(0.002*SR); x[:m] *= np.linspace(0, 1, m)
    n = int(min(cola, len(x)/SR/3)*SR); x[-n:] *= np.linspace(1, 0, n)**2
    return x
def tono(x, k):
    """Cambia el tono (y la duración) un factor k (>1 más agudo)."""
    if abs(k - 1) < 1e-4 or len(x) < 16: return x
    return signal.resample_poly(x, 1000, int(round(1000*k)))        # (con FFT el final se doblaba sobre el principio)


# --------------------------------------------------------------------------------------------------- los pies
def pie(tipo, blando, correr):
    """La capa del pie: el golpe del calzado (o la pezuña) contra el suelo, en lo duro nítido y en la nieve amortiguado."""
    d = 0.35; y = np.zeros(int(d*SR)); f = 1.0 + (0.08 if correr else 0.0)
    if tipo == "pezuna":
        # queratina dura y hueca: el 'clop' (casco de coco); la punta y luego el talón, 10-14 ms después
        clop = S(modos([620*f, 1180*f, 2050*f, 3200*f], [0.032, 0.022, 0.014, 0.009], [1.0, 0.7, 0.45, 0.25], 0.15),
                 0.5*clic(0.004, 2500, 9000))
        pegar(y, clop, 0.0); pegar(y, 0.45*tono(clop, 1.12), RNG.uniform(0.010, 0.014))
        pegar(y, 0.4*golpe_sordo(150, 70, 0.12, 0.025), 0.0)                    # es un reno de 300 kg
    elif tipo == "bota_pesada":
        pegar(y, 1.3*golpe_sordo(120, 55, 0.18, 0.05), 0.0)
        pegar(y, 0.5*clic(0.01, 300, 2500), 0.0); pegar(y, 0.35*roce(0.08, 200, 1800, 0.6), 0.02)
    elif tipo == "bota":
        pegar(y, 0.9*golpe_sordo(150, 75, 0.13, 0.035), 0.0)
        pegar(y, 0.6*clic(0.008, 400, 3500), 0.0); pegar(y, 0.3*roce(0.06, 300, 2500, 0.6), 0.015)
    elif tipo == "tacon":
        # el tacón primero (clic agudo y duro) y la suela un poco después
        tac = S(modos([2300*f, 3700*f, 5100*f], [0.012, 0.009, 0.006], [1.0, 0.6, 0.35], 0.06), 0.6*clic(0.003, 3000, 12000))
        pegar(y, tac, 0.0); pegar(y, 0.35*clic(0.02, 300, 2500), RNG.uniform(0.045, 0.07))
        pegar(y, 0.25*golpe_sordo(200, 110, 0.06, 0.02), 0.0)
    elif tipo == "zapatito":
        pegar(y, 0.6*clic(0.02, 400, 3000), 0.0); pegar(y, 0.35*golpe_sordo(240, 140, 0.06, 0.018), 0.0)
        pegar(y, 0.2*roce(0.05, 800, 4000, 0.5), 0.01)
    if blando:                                    # nieve: el golpe se queda dentro, solo pasa el grave
        y = paso_bajo(y, 700 if tipo != "tacon" else 1100, 2)*1.6
    return y


# --------------------------------------------------------------------------------------------------- los suelos
def suelo_sint(s, correr):
    d = 0.22 if correr else 0.32
    if s == "nieve":
        y = S(crujido(d*1.4, 900 if correr else 700, 400, 4500), 0.3*banda(ruido(d), 120, 500)*env(int(d*SR), 0.005, d/5))
    elif s == "piedra":
        y = S(roce(d*0.35, 250, 3500, 0.8), 0.3*clic(0.006, 1500, 6000))
    elif s == "madera":
        y = S(modos([240, 410, 650, 1100], [0.035, 0.025, 0.018, 0.012], [1.0, 0.8, 0.5, 0.3], 0.2), 0.3*roce(d*0.4, 300, 3000, 0.5))
    elif s == "tejas":
        cl = modos([1150, 1980, 2900, 4300], [0.018, 0.014, 0.010, 0.007], [1.0, 0.7, 0.5, 0.3], 0.1)
        y = np.zeros(int(0.3*SR)); pegar(y, cl, 0); pegar(y, 0.35*tono(cl, 0.9), RNG.uniform(0.02, 0.035))   # la teja se mueve
        y = S(y, 0.2*roce(0.1, 800, 5000, 0.8))
    elif s == "hielo":
        y = S(modos([2600, 4100, 6200], [0.018, 0.012, 0.008], [0.4, 0.3, 0.2], 0.1), 0.8*clic(0.004, 2000, 12000),
              0.25*banda(ruido(0.12), 1500, 3500)*env(int(0.12*SR), 0.03, 0.03))     # un chirrido al apoyar
    return y


def suelo_meta(meta, s, correr):
    """Una grabación del pack para ese suelo (o None si no hay): nieve, hormigón (piedra) y madera; las tejas, hormigón
    más brillante con el clac de la teja."""
    base = {"nieve": "ShoeSnow", "piedra": "ShoeConcrete", "madera": "ShoeWood", "tejas": "ShoeConcrete"}.get(s)
    if not base or not meta: return None
    fs = sorted(glob.glob(os.path.join(meta, "FEETHmn_%s%s_OS_*.ogg" % (base, "Run" if correr else "Walk"))))
    if not fs: return None
    x, sr = sf.read(fs[RNG.integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
    if sr != SR: x = signal.resample(x, int(len(x)*SR/sr))
    if s == "tejas":
        x = paso_alto(x, 700)*1.4
        cl = modos([1150, 1980, 2900, 4300], [0.03, 0.022, 0.015, 0.009], [1.0, 0.7, 0.5, 0.3], 0.12)
        x = pegar(np.concatenate([x, np.zeros(SR//10)]), 0.25*rms(x)/rms(cl)*cl, 0.005)
    return x


def paso(meta, p, s, correr, peso_pie):
    """Un paso: el suelo + el pie (más fuerte el pie cuanto más duro el suelo)."""
    base = suelo_meta(meta, s, correr) if meta else suelo_sint(s, correr)
    if base is None: return None
    pi = pie(p, s in BLANDO, correr); base = base/rms(base); pi = pi/rms(pi)
    g_pie = (0.55 if s in BLANDO else 1.0)*peso_pie
    n = max(len(base), len(pi)); y = np.zeros(n); pegar(y, base, 0.0); pegar(y, g_pie*pi, 0.0)
    return y


PESO_PIE = {"pezuna": 1.2, "bota_pesada": 1.0, "bota": 0.8, "tacon": 1.0, "zapatito": 0.5}


# --------------------------------------------------------------------------------------------------- los demás
def aterrizar(meta, p, s):
    """Caer de un salto: los dos pies casi a la vez, más fuerte, y el cuerpo que se hunde."""
    a = paso(meta, p, s, True, PESO_PIE[p]*1.3)
    if a is None: return None
    if meta and s in ("nieve", "piedra", "madera"):
        fs = sorted(glob.glob(os.path.join(meta, "FEETHmn_Shoe%sLand_OS_*.ogg" % {"nieve": "Snow", "piedra": "Concrete", "madera": "Wood"}[s])))
        x, sr = sf.read(fs[RNG.integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
        a = pegar(np.concatenate([x/rms(x), np.zeros(SR//4)]), a/rms(a)*0.7, 0.0)
    y = np.zeros(len(a) + int(0.1*SR)); pegar(y, a/rms(a), 0.0)
    b = paso(meta, p, s, True, PESO_PIE[p]*1.3)
    pegar(y, 0.7*b/rms(b), RNG.uniform(0.02, 0.04))                           # el otro pie
    pegar(y, 0.8*golpe_sordo(90, 45, 0.25, 0.07)/0.3, 0.0)                  # el cuerpo
    return y


def saltar(meta, s):
    """Despegar: el pie que empuja contra el suelo y la ropa que se mueve."""
    y = np.zeros(int(0.5*SR))
    base = suelo_meta(meta, s, True) if meta else suelo_sint(s, True)
    if base is None: return None
    pegar(y, 0.6*base/rms(base), 0.0)
    if meta:
        fs = sorted(glob.glob(os.path.join(meta, "CLOTHMvmt_ClothingMovement_OS_*.ogg")))
        x, sr = sf.read(fs[RNG.integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
        x = x[int(0.12*SR):int(0.45*SR)]; x = x*np.hanning(len(x)); pegar(y, 0.5*x/rms(x), 0.02)
    else:
        w = banda(ruido(0.3), 300, 3000)*np.hanning(int(0.3*SR)); pegar(y, 0.35*w/rms(w), 0.02)
    return y


def golpe(meta, fuerza):
    """Un golpe que recibe un cuerpo: carne y hueso, sin voz."""
    if meta:
        n = {"debil": "PunchRegular", "medio": "PunchHarder", "fuerte": "PunchHardest"}[fuerza]
        fs = sorted(glob.glob(os.path.join(meta, "FGHTImpt_%s_OS_*.ogg" % n)))
        x, sr = sf.read(fs[RNG.integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
        return x
    k = {"debil": 0.7, "medio": 1.0, "fuerte": 1.4}[fuerza]
    y = np.zeros(int(0.4*SR))
    pegar(y, 1.2*clic(0.02, 500, 6000), 0.0)                                  # la piel (el chasquido)
    pegar(y, k*banda(ruido(0.15), 90, 700)*env(int(0.15*SR), 0.001, 0.025*k), 0.0)   # la carne
    pegar(y, 0.6*k*golpe_sordo(130, 60, 0.18, 0.03*k), 0.0)                   # el pecho que retumba un poco
    return y


def caida_cuerpo(meta, s):
    """Un cuerpo entero que cae al suelo (el ragdoll del derribo)."""
    y = np.zeros(int(0.9*SR))
    pegar(y, 1.6*golpe_sordo(85, 38, 0.5, 0.11), 0.0)
    pegar(y, 0.6*golpe_sordo(110, 50, 0.3, 0.06), RNG.uniform(0.08, 0.14))   # rebota un poco
    base = suelo_meta(meta, s, False) if meta else suelo_sint(s, False)
    if base is not None:
        base = tono(base, 0.75); pegar(y, 0.9*base/rms(base)*rms(y[:int(0.2*SR)]), 0.0)
    return y


def agarrar(meta):
    """Las manos que se agarran al canto: palmada contra piedra y un poco de roce."""
    y = np.zeros(int(0.35*SR))
    pegar(y, clic(0.012, 500, 5000), 0.0); pegar(y, 0.8*clic(0.012, 500, 5000), RNG.uniform(0.015, 0.03))
    pegar(y, 0.4*golpe_sordo(200, 120, 0.08, 0.02), 0.0); pegar(y, 0.3*roce(0.15, 600, 5000, 0.7), 0.03)
    return y


def trepar(meta):
    """Subirse al canto: roce de ropa y de manos y pies contra la pared."""
    y = np.zeros(int(0.9*SR))
    if meta:
        fs = sorted(glob.glob(os.path.join(meta, "CLOTHMvmt_MovementWithGear_OS_*.ogg")))
        x, sr = sf.read(fs[RNG.integers(len(fs))]); x = x.mean(1) if x.ndim > 1 else x
        x = x[:int(0.8*SR)]; pegar(y, x/rms(x)*0.6, 0.0)
    pegar(y, 0.5*roce(0.25, 400, 4000, 0.8)/0.05*0.05, 0.1); pegar(y, 0.4*roce(0.2, 400, 4000, 0.8), 0.45)
    return y


# --------------------------------------------------------------------------------------------------- catálogo
def familias():
    """(nombre, función(meta) -> muestra, sonoridad RMS)."""
    f = []
    for p in PIES:
        for s in SUELOS:
            for correr in (False, True):
                f.append(("paso_%s_%s_%s" % (p, s, "correr" if correr else "andar"),
                          lambda m, p=p, s=s, c=correr: paso(m, p, s, c, PESO_PIE[p]), 0.10))
            f.append(("aterrizar_%s_%s" % (p, s), lambda m, p=p, s=s: aterrizar(m, p, s), 0.14))
    for s in SUELOS:
        f.append(("saltar_%s" % s, lambda m, s=s: saltar(m, s), 0.07))
        f.append(("caida_cuerpo_%s" % s, lambda m, s=s: caida_cuerpo(m, s), 0.16))
    for k in ("debil", "medio", "fuerte"):
        f.append(("golpe_%s" % k, lambda m, k=k: golpe(m, k), 0.13))
    f.append(("agarrar", agarrar, 0.08)); f.append(("trepar", trepar, 0.06))
    return f + efectos_personajes.familias() + efectos_pueblo.familias() + efectos_partida.familias() \
        + efectos_menu.familias()


def ogg(x, ruta):
    os.makedirs(os.path.dirname(ruta), exist_ok=True)
    if not shutil.which("ffmpeg"):                    # sin ffmpeg, el vorbis de libsndfile (a trozos: de golpe puede fallar)
        with sf.SoundFile(ruta, "w", SR, 1, format="OGG", subtype="VORBIS") as f:
            for i in range(0, len(x), SR//4): f.write(x[i:i + SR//4].astype(np.float32))
        return
    tmp = ruta + ".wav"; sf.write(tmp, x.astype(np.float32), SR, subtype="PCM_16")
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-i", tmp, "-c:a", "libvorbis", "-q:a", "5", "-ac", "1", ruta], check=True)
    os.remove(tmp)


def main():
    global RNG
    a = sys.argv[1:]; meta = None; solo = None
    if "--meta" in a: meta = a[a.index("--meta") + 1]
    if "--solo" in a: solo = tuple(a[a.index("--solo") + 1].split(","))
    ruta_cat = os.path.join(EFECTOS, "catalogo.json")
    cat = json.load(open(ruta_cat)) if solo and os.path.exists(ruta_cat) else {}
    for origen, m in (("sint", None),) + ((("meta", meta),) if meta else ()):
        carpeta = os.path.join(EFECTOS, origen)
        for nombre, fn, sonoridad in familias():
            if solo and not nombre.startswith(solo):
                continue
            shutil.rmtree(os.path.join(carpeta, nombre), ignore_errors=True)
            cat.get(nombre, {}).pop(origen, None)
            RNG = np.random.default_rng(zlib.crc32(("%s/%s" % (origen, nombre)).encode()))
            hechos = 0
            bucle = nombre.startswith("bucle_")           # una sola pieza que empalma consigo misma: tal cual
            una = nombre in efectos_partida.UNA + efectos_menu.UNA           # una melodía: una sola variante, afinada
            for v in range(1 if bucle or una else VARIANTES):
                x = fn(m)
                if x is None: break
                x = normal(x, sonoridad) if bucle else recortar(normal(x if una else tono(x, 1 + RNG.uniform(-0.03, 0.03)), sonoridad))
                ogg(x, os.path.join(carpeta, nombre, "%02d.ogg" % (v + 1))); hechos += 1
            if hechos:
                cat.setdefault(nombre, {})[origen] = hechos
        print(origen, "hecho", flush=True)
    if meta:
        lic = os.path.join(meta, "..", "LICENSE")
        if os.path.exists(lic): shutil.copy(lic, os.path.join(EFECTOS, "meta", "LICENSE.txt"))
        open(os.path.join(EFECTOS, "meta", "CREDITOS.md"), "w").write(CREDITOS)
    cat = {k: v for k, v in cat.items() if v}
    json.dump(cat, open(ruta_cat, "w"), indent=1, sort_keys=True)


CREDITOS = """# Créditos de los sonidos de esta carpeta

Todo lo que hay en `sound/efectos/meta/` está hecho con grabaciones de:

> "Oculus Audio Pack 01" by Oculus VR, LLC (https://developers.meta.com/vr/downloads/package/oculus-audio-pack-1/),
> licensed under CC BY 4.0 (https://creativecommons.org/licenses/by/4.0/). Files renamed to the UCS naming convention;
> OGG previews transcoded from the original WAVs.

Cambios: mezcladas con capas sintetizadas (el pie de cada personaje, gruñidos, cuerdas, magia...), recortadas, cambiadas de tono y de volumen
(sound/herramientas/hacer_efectos.py). Mientras el juego lleve esta carpeta, el crédito tiene que salir en el juego.
Para quitarlos: borrar esta carpeta; el juego usa entonces los sintetizados de sound/efectos/sint/.
"""

sys.modules.setdefault("hacer_efectos", sys.modules[__name__])   # efectos_personajes usa este mismo módulo
sys.path.insert(0, AQUI)
import efectos_personajes
import efectos_pueblo
import efectos_partida
import efectos_menu

if __name__ == "__main__":
    main()
