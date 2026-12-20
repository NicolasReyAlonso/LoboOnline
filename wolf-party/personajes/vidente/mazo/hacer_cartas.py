#!/usr/bin/env python3
"""Dibuja las caras de las cinco cartas del mazo de la vidente (diseños preliminares) para la interfaz.

Mismo estilo que la carta de verdad (personajes/vidente/modelo/carta_W_*.png): fondo azul marino, marco de línea fina
plateada con las esquinas recortadas, dibujo plano de línea, y un color de acento por tipo. Arriba, tres lunas como en el
anverso; abajo, el nombre.

    python3 personajes/vidente/mazo/hacer_cartas.py        # deja <tipo>.png (256 x 452) junto a este archivo

Se dibuja a 4x y se reduce, para que las líneas salgan suaves.
"""
import math
import os

from PIL import Image, ImageDraw, ImageFont

AQUI = os.path.dirname(os.path.abspath(__file__))
W, H = 256, 452
K = 4                                   # sobremuestreo
FONDO = (13, 17, 37)
FONDO_CLARO = (24, 30, 62)
PLATA = (204, 228, 245)
PLATA_OSCURA = (120, 140, 170)
FUENTE = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"

TIPOS = {
    "resbalo": {"nombre": "RESBALÓN", "color": (250, 214, 70)},
    "danio": {"nombre": "DAÑO", "color": (232, 70, 78)},
    "aturdir": {"nombre": "ATURDIR", "color": (96, 196, 255)},
    "revelar": {"nombre": "REVELACIÓN", "color": (178, 110, 255)},
    "teleporte": {"nombre": "TELETRANSPORTE", "color": (70, 226, 186)},
}


def p(x, y):
    """De coordenadas de la carta (0..W, 0..H) al lienzo grande."""
    return (x * K, y * K)


def linea(d, puntos, color, ancho):
    d.line([p(*q) for q in puntos], fill=color, width=round(ancho * K), joint="curve")


def circulo(d, cx, cy, r, color=None, borde=None, ancho=1.0):
    d.ellipse([p(cx - r, cy - r), p(cx + r, cy + r)], fill=color, outline=borde, width=round(ancho * K) if borde else 0)


def poligono(d, puntos, color=None, borde=None, ancho=1.0):
    d.polygon([p(*q) for q in puntos], fill=color, outline=borde, width=round(ancho * K) if borde else 0)


def marco_recortado(x0, y0, x1, y1, corte):
    return [(x0 + corte, y0), (x1 - corte, y0), (x1, y0 + corte), (x1, y1 - corte), (x1 - corte, y1), (x0 + corte, y1),
            (x0, y1 - corte), (x0, y0 + corte), (x0 + corte, y0)]


def estrella(cx, cy, r, puntas=4, dentro=0.35, giro=0.0):
    pts = []
    for i in range(puntas * 2):
        a = giro + math.pi * i / puntas - math.pi / 2
        rr = r if i % 2 == 0 else r * dentro
        pts.append((cx + rr * math.cos(a), cy + rr * math.sin(a)))
    return pts


def mezcla(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def base(d, color):
    # fondo con un brillo suave del color del tipo detrás del dibujo
    d.rectangle([0, 0, W * K, H * K], fill=FONDO)
    for i in range(40, 0, -1):
        t = i / 40
        circulo(d, W / 2, 200, 30 + 80 * t, color=mezcla(FONDO, mezcla(FONDO_CLARO, color, 0.25), (1 - t) ** 1.6))
    # marco doble con las esquinas recortadas
    linea(d, marco_recortado(8, 8, W - 8, H - 8, 16), PLATA, 2.2)
    linea(d, marco_recortado(15, 15, W - 15, H - 15, 12), PLATA_OSCURA, 1.0)
    # rombos en las esquinas (las piedras del marco, del color del tipo)
    for cx, cy in [(24, 24), (W - 24, 24), (24, H - 24), (W - 24, H - 24)]:
        poligono(d, [(cx, cy - 6), (cx + 6, cy), (cx, cy + 6), (cx - 6, cy)], color=color, borde=PLATA, ancho=1.0)
    # las lunas de arriba: creciente, llena, menguante
    circulo(d, W / 2, 46, 12, color=PLATA)
    for lado in (-1, 1):
        cx = W / 2 + lado * 44
        circulo(d, cx, 46, 8, color=PLATA)
        circulo(d, cx + lado * 4, 44, 7.5, color=FONDO)
        circulo(d, W / 2 + lado * 24, 46, 1.6, color=PLATA)
    # el círculo del dibujo
    circulo(d, W / 2, 200, 86, borde=PLATA_OSCURA, ancho=1.2)
    circulo(d, W / 2, 200, 80, borde=mezcla(PLATA_OSCURA, color, 0.5), ancho=2.0)
    # puntitos de estrellas sueltos
    for (x, y, r) in [(40, 96, 1.6), (214, 110, 1.4), (50, 300, 1.3), (206, 296, 1.7), (64, 132, 1.0), (192, 140, 1.1),
                      (36, 250, 1.0), (222, 236, 1.2)]:
        poligono(d, estrella(x, y, r * 3.2), color=PLATA)


def nombre(d, texto, color):
    # cinta con el nombre, abajo
    y = 360
    poligono(d, [(30, y - 20), (W - 30, y - 20), (W - 20, y), (W - 30, y + 20), (30, y + 20), (20, y)], color=FONDO_CLARO,
             borde=PLATA, ancho=1.6)
    tam = 22 if len(texto) <= 9 else (17 if len(texto) <= 11 else 13)
    f = ImageFont.truetype(FUENTE, tam * K)
    caja = d.textbbox((0, 0), texto, font=f)
    d.text(((W * K - (caja[2] - caja[0])) / 2 - caja[0], y * K - (caja[3] - caja[1]) / 2 - caja[1]), texto, font=f, fill=PLATA)
    # adorno debajo: una línea con un rombo del color
    linea(d, [(60, 404), (W / 2 - 10, 404)], PLATA_OSCURA, 1.2)
    linea(d, [(W / 2 + 10, 404), (W - 60, 404)], PLATA_OSCURA, 1.2)
    poligono(d, [(W / 2, 398), (W / 2 + 6, 404), (W / 2, 410), (W / 2 - 6, 404)], color=color)


# --- los dibujos (centrados en 128, 200) -----------------------------------------------------------------------------

def platano(d, c):
    # una cáscara de plátano abierta en cuatro, en el suelo, con unas rayitas de "resbala"
    cx, cy = W / 2, 212
    oscuro = mezcla(c, (120, 80, 10), 0.45)
    # la pulpa
    poligono(d, [(cx - 10, cy - 46), (cx + 10, cy - 46), (cx + 12, cy - 8), (cx - 12, cy - 8)], color=(250, 244, 214))
    circulo(d, cx, cy - 47, 10, color=(250, 244, 214))
    # las cuatro tiras de la cáscara
    tiras = [
        [(cx - 14, cy - 10), (cx - 36, cy + 4), (cx - 58, cy + 26), (cx - 50, cy + 30), (cx - 26, cy + 16), (cx - 4, cy + 6)],
        [(cx + 14, cy - 10), (cx + 36, cy + 4), (cx + 58, cy + 26), (cx + 50, cy + 30), (cx + 26, cy + 16), (cx + 4, cy + 6)],
        [(cx - 8, cy), (cx - 20, cy + 22), (cx - 26, cy + 46), (cx - 16, cy + 46), (cx - 6, cy + 24), (cx + 2, cy + 6)],
        [(cx + 8, cy), (cx + 20, cy + 22), (cx + 26, cy + 46), (cx + 16, cy + 46), (cx + 6, cy + 24), (cx - 2, cy + 6)],
    ]
    for t in tiras:
        poligono(d, t, color=c, borde=oscuro, ancho=1.6)
    # la base de la cáscara y el rabito
    poligono(d, [(cx - 16, cy - 14), (cx + 16, cy - 14), (cx + 10, cy + 8), (cx - 10, cy + 8)], color=c, borde=oscuro, ancho=1.6)
    poligono(d, [(cx - 4, cy - 58), (cx + 4, cy - 58), (cx + 3, cy - 70), (cx - 3, cy - 70)], color=oscuro)
    # el suelo y el resbalón: unas líneas de velocidad
    linea(d, [(cx - 70, cy + 52), (cx + 70, cy + 52)], PLATA_OSCURA, 1.6)
    for i, y in enumerate([cy - 30, cy - 18, cy - 6]):
        linea(d, [(cx + 52 + i * 4, y), (cx + 72 + i * 4, y - 8)], PLATA, 2.0)
        linea(d, [(cx - 52 - i * 4, y), (cx - 72 - i * 4, y - 8)], PLATA, 2.0)


def danio(d, c):
    # una daga hacia abajo con una gota
    cx, cy = W / 2, 194
    oscuro = mezcla(c, (60, 0, 0), 0.5)
    # hoja
    poligono(d, [(cx - 11, cy - 30), (cx + 11, cy - 30), (cx + 9, cy + 30), (cx, cy + 56), (cx - 9, cy + 30)], color=PLATA,
             borde=PLATA_OSCURA, ancho=1.4)
    linea(d, [(cx, cy - 28), (cx, cy + 48)], PLATA_OSCURA, 1.4)
    # guarda y empuñadura
    poligono(d, [(cx - 34, cy - 40), (cx + 34, cy - 40), (cx + 28, cy - 30), (cx - 28, cy - 30)], color=c, borde=oscuro, ancho=1.4)
    poligono(d, [(cx - 7, cy - 72), (cx + 7, cy - 72), (cx + 6, cy - 40), (cx - 6, cy - 40)], color=mezcla(FONDO_CLARO, c, 0.35),
             borde=PLATA, ancho=1.2)
    for y in (cy - 64, cy - 56, cy - 48):
        linea(d, [(cx - 6, y), (cx + 6, y + 3)], PLATA_OSCURA, 1.2)
    circulo(d, cx, cy - 78, 7, color=c, borde=PLATA, ancho=1.2)
    # la gota
    gx, gy = cx, cy + 72
    poligono(d, [(gx, gy - 12), (gx + 7, gy), (gx - 7, gy)], color=c)
    circulo(d, gx, gy + 2, 7.2, color=c)
    # las chispas del golpe
    for a in (-0.9, -0.4, 0.4, 0.9):
        x0, y0 = cx + math.sin(a) * 52, cy + 40 - math.cos(a) * 20
        linea(d, [(x0, y0), (x0 + math.sin(a) * 16, y0 + 8)], c, 2.4)


def aturdir(d, c):
    # una cabeza en silueta con estrellas dando vueltas encima
    cx, cy = W / 2, 220
    circulo(d, cx, cy, 34, color=mezcla(FONDO_CLARO, PLATA_OSCURA, 0.35), borde=PLATA, ancho=1.6)
    poligono(d, [(cx - 30, cy + 26), (cx + 30, cy + 26), (cx + 50, cy + 62), (cx - 50, cy + 62)],
             color=mezcla(FONDO_CLARO, PLATA_OSCURA, 0.35), borde=PLATA, ancho=1.6)
    circulo(d, cx, cy + 30, 34, color=mezcla(FONDO_CLARO, PLATA_OSCURA, 0.35))
    # ojos en espiral
    for lado in (-1, 1):
        ox, oy = cx + lado * 13, cy - 2
        pts = [(ox + math.cos(t) * t * 1.1, oy + math.sin(t) * t * 1.1) for t in [i * 0.3 for i in range(0, 26)]]
        linea(d, pts, PLATA, 1.6)
    # la órbita y las estrellas
    d.ellipse([p(cx - 66, cy - 66), p(cx + 66, cy - 34)], outline=mezcla(PLATA_OSCURA, c, 0.4), width=round(1.4 * K))
    for i, a in enumerate([0.3, 2.0, 3.6, 5.1]):
        x, y = cx + math.cos(a) * 66, cy - 50 + math.sin(a) * 16
        poligono(d, estrella(x, y, 13 if i % 2 == 0 else 10, 5, 0.45, a), color=c, borde=PLATA, ancho=1.0)


def revelar(d, c):
    # un ojo abierto con rayos, y dentro del iris la silueta de una cabeza de lobo
    cx, cy = W / 2, 200
    for i in range(16):
        a = i * math.tau / 16
        r0, r1 = (64, 78) if i % 2 == 0 else (66, 72)
        linea(d, [(cx + math.cos(a) * r0, cy + math.sin(a) * r0 * 0.8), (cx + math.cos(a) * r1, cy + math.sin(a) * r1 * 0.8)],
              PLATA, 1.8)
    # el contorno del ojo (almendra)
    arriba = [(cx + x, cy - 34 * math.cos(x / 58 * math.pi / 2)) for x in range(-58, 59, 4)]
    abajo = [(cx + x, cy + 34 * math.cos(x / 58 * math.pi / 2)) for x in range(58, -59, -4)]
    poligono(d, arriba + abajo, color=(230, 236, 250), borde=PLATA, ancho=2.0)
    circulo(d, cx, cy, 27, color=c, borde=mezcla(c, (40, 0, 80), 0.5), ancho=1.6)
    circulo(d, cx, cy, 16, color=FONDO)
    # una orejita de lobo en la pupila
    poligono(d, [(cx - 9, cy + 6), (cx - 6, cy - 10), (cx - 1, cy - 2), (cx + 1, cy - 2), (cx + 6, cy - 10), (cx + 9, cy + 6),
                 (cx, cy + 12)], color=c)
    circulo(d, cx - 8, cy - 9, 4, color=(255, 255, 255))
    # pestañas
    for x in (-40, -20, 0, 20, 40):
        y = cy - 34 * math.cos(x / 58 * math.pi / 2)
        linea(d, [(cx + x, y), (cx + x * 1.15, y - 10)], PLATA, 1.8)


def teleporte(d, c):
    # dos portales en espiral unidos por una flecha
    for (cx, cy, s) in [(W / 2 - 34, 228, 1.0), (W / 2 + 34, 170, 0.85)]:
        for k in range(3):
            r = (34 - k * 9) * s
            d.ellipse([p(cx - r, cy - r * 0.42), p(cx + r, cy + r * 0.42)], outline=mezcla(c, PLATA, k * 0.3),
                      width=round((2.4 - k * 0.5) * K))
        circulo(d, cx, cy, 4 * s, color=PLATA)
    # la flecha de un portal al otro, en arco
    pts = [(W / 2 - 34 + 68 * t, 222 - 58 * t - 34 * math.sin(t * math.pi)) for t in [i / 20 for i in range(21)]]
    linea(d, pts[1:-3], PLATA, 2.6)
    fx, fy = pts[-2]
    poligono(d, [(fx + 6, fy + 2), (fx - 8, fy - 6), (fx - 3, fy + 10)], color=PLATA)
    # chispitas
    for (x, y, r) in [(80, 140, 5), (180, 250, 6), (100, 270, 4), (170, 120, 4)]:
        poligono(d, estrella(x, y, r * 1.6, 4, 0.3), color=c)


DIBUJOS = {"resbalo": platano, "danio": danio, "aturdir": aturdir, "revelar": revelar, "teleporte": teleporte}


def carta(tipo):
    t = TIPOS[tipo]
    im = Image.new("RGB", (W * K, H * K), FONDO)
    d = ImageDraw.Draw(im)
    base(d, t["color"])
    DIBUJOS[tipo](d, t["color"])
    nombre(d, t["nombre"], t["color"])
    return im.resize((W, H), Image.LANCZOS)


if __name__ == "__main__":
    for tipo in TIPOS:
        carta(tipo).save(os.path.join(AQUI, tipo + ".png"))
        print(tipo + ".png")
