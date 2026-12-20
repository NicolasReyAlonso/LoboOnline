#!/usr/bin/env python3
"""Dibuja las tres pociones de la bruja (diseños preliminares) para la interfaz, y saca el modelo de la verde.

Solo la botella, con el fondo transparente y lo que hace cada una dibujado dentro. En SVG: no hace falta instalar nada y
Godot los importa igual que un PNG.

    python3 personajes/bruja/pociones/hacer_pociones.py            # <tipo>.svg (160 x 220) junto a este archivo
    python3 personajes/bruja/pociones/hacer_pociones.py --modelo   # y modelo/pocion_verde.glb, recoloreando la azul
"""
import json
import math
import os
import struct
import sys

AQUI = os.path.dirname(os.path.abspath(__file__))
MODELO = os.path.join(AQUI, "..", "modelo")
W, H = 160, 220
CX, CY = 80, 144                        # centro de la panza de la botella
R = 66
FONDO, FONDO_CLARO = (13, 17, 37), (24, 30, 62)
PLATA = (204, 228, 245)
VERDE_MODELO = [0.03, 0.42, 0.01, 1]    # del líquido (lineal)

TIPOS = {"roja": (232, 48, 56), "azul": (64, 140, 255), "verde": (104, 214, 52)}


def mezcla(a, b, t):
    return tuple(round(a[i] + (b[i] - a[i]) * t) for i in range(3))


def c(rgb):
    return "#%02x%02x%02x" % tuple(rgb)


def circulo(x, y, r, relleno="none", borde=None, ancho=1.0, mas=""):
    b = f' stroke="{c(borde)}" stroke-width="{ancho}"' if borde else ""
    return f'<circle cx="{x:.2f}" cy="{y:.2f}" r="{r:.2f}" fill="{relleno}"{b} {mas}/>'


def camino(d, relleno="none", borde=None, ancho=1.0, mas=""):
    b = f' stroke="{c(borde)}" stroke-width="{ancho}" stroke-linejoin="round" stroke-linecap="round"' if borde else ""
    return f'<path d="{d}" fill="{relleno}"{b} {mas}/>'


def poligono(puntos, **k):
    return camino("M" + " L".join(f"{x:.2f} {y:.2f}" for x, y in puntos) + " Z", **k)


def botella(color, dibujo):
    claro, oscuro = mezcla(color, (255, 255, 255), 0.45), mezcla(color, (0, 0, 0), 0.55)
    vidrio = (f"M{CX - 17} {CY - 108} V{CY - 64} C{CX - 48} {CY - 54} {CX - R} {CY - 28} {CX - R} {CY} "
              f"A{R} {R} 0 0 0 {CX + R} {CY} C{CX + R} {CY - 28} {CX + 48} {CY - 54} {CX + 17} {CY - 64} V{CY - 108} Z")
    r = R - 7
    dx, nivel = math.sqrt(r * r - 26 * 26), CY - 26
    tapon = f"M{CX - 14} {CY - 130} Q{CX} {CY - 136} {CX + 14} {CY - 130} L{CX + 12} {CY - 106} H{CX - 12} Z"
    # un borde oscuro por fuera de todo, para que se distinga sobre la nieve
    s = [camino(tapon, borde=FONDO, ancho=8), camino(vidrio, borde=FONDO, ancho=9),
         camino(f"M{CX - 18} {CY - 107.5} H{CX + 18}", borde=FONDO, ancho=16)]
    s.append(camino(vidrio, relleno=c(mezcla(FONDO_CLARO, PLATA, 0.28)), mas='fill-opacity="0.85"'))
    # el líquido, con una ola arriba
    s.append(camino(f"M{CX - dx:.2f} {nivel} C{CX - 30} {nivel - 11} {CX - 14} {nivel + 9} {CX + 6} {nivel} S{CX + 36} {nivel - 8} "
                    f"{CX + dx:.2f} {nivel} A{r} {r} 0 1 1 {CX - dx:.2f} {nivel} Z", relleno="url(#liquido)", borde=oscuro, ancho=1.2))
    s += dibujo(claro, oscuro)
    for x, y, q in [(-38, 2, 4.5), (39, 8, 3.6), (-27, 37, 3.2), (30, 36, 4.2), (44, -9, 2.4)]:
        s.append(circulo(CX + x, CY + y, q, c(claro), mas='fill-opacity="0.55"'))
    s.append(camino(vidrio, borde=PLATA, ancho=3.2))
    # reflejos del vidrio
    s.append(camino(f"M{CX - 53} {CY + 12} A54 54 0 0 1 {CX - 33} {CY - 42}", borde=(255, 255, 255), ancho=5, mas='stroke-opacity="0.75"'))
    s.append(camino(f"M{CX - 9} {CY - 80} V{CY - 68}", borde=(255, 255, 255), ancho=3.4, mas='stroke-opacity="0.6"'))
    # el corcho, el borde del cuello y el cordel
    s.append(camino(tapon, relleno="#a8733f", borde=(82, 50, 24), ancho=2))
    for x, y in [(-6, -122), (4, -116), (7, -125)]:
        s.append(circulo(CX + x, CY + y, 1.5, "#6e4522"))
    s.append(f'<rect x="{CX - 22}" y="{CY - 112}" width="44" height="9" rx="4.5" fill="{c(mezcla(FONDO_CLARO, PLATA, 0.55))}" '
             f'stroke="{c(PLATA)}" stroke-width="2"/>')
    for y in (-92, -87):
        s.append(camino(f"M{CX - 18} {CY + y} Q{CX} {CY + y + 5} {CX + 18} {CY + y}", borde=(196, 154, 92), ancho=3.2))
    s.append(camino(f"M{CX + 16} {CY - 87} q13 7 9 22 M{CX + 16} {CY - 87} q20 0 22 13", borde=(196, 154, 92), ancho=2.6))
    return s


# --- lo que hace cada una, dentro del líquido -----------------------------------------------------------------------

def llama(claro, oscuro):
    x, y = CX, CY + 12
    return [camino(f"M{x} {y - 34} C{x + 5} {y - 18} {x + 25} {y - 8} {x + 23} {y + 13} C{x + 22} {y + 28} {x + 11} {y + 35} {x} {y + 35} "
                   f"C{x - 13} {y + 35} {x - 23} {y + 27} {x - 23} {y + 12} C{x - 23} {y + 1} {x - 15} {y - 5} {x - 13} {y - 15} "
                   f"C{x - 7} {y - 11} {x - 5} {y - 7} {x - 5} {y - 3} C{x + 2} {y - 11} {x + 3} {y - 22} {x} {y - 34} Z",
                   relleno="#ffd35a", borde=oscuro, ancho=2.4),
            camino(f"M{x + 1} {y + 3} C{x + 4} {y + 11} {x + 12} {y + 14} {x + 10} {y + 23} C{x + 9} {y + 30} {x - 9} {y + 30} {x - 10} {y + 22} "
                   f"C{x - 11} {y + 14} {x - 2} {y + 12} {x + 1} {y + 3} Z", relleno="#fff6d8")]


def corazon(claro, oscuro):
    x, y = CX, CY + 14
    return [camino(f"M{x} {y + 30} C{x - 14} {y + 18} {x - 33} {y + 7} {x - 33} {y - 10} C{x - 33} {y - 30} {x - 8} {y - 32} {x} {y - 14} "
                   f"C{x + 8} {y - 32} {x + 33} {y - 30} {x + 33} {y - 10} C{x + 33} {y + 7} {x + 14} {y + 18} {x} {y + 30} Z",
                   relleno="#f4f9ff", borde=oscuro, ancho=2.4),
            camino(f"M{x - 4.5} {y - 13} h9 v9.5 h9.5 v9 h-9.5 v9.5 h-9 v-9.5 h-9.5 v-9 h9.5 Z", relleno=c(TIPOS["azul"]))]


def calavera(claro, oscuro):
    x, y = CX, CY + 10
    s = []
    for lado in (-1, 1):                 # las dos tibias, detrás
        s.append(camino(f"M{x - 33 * lado} {y + 15} L{x + 33 * lado} {y + 37}", borde=oscuro, ancho=11))
    for lado in (-1, 1):
        s.append(camino(f"M{x - 33 * lado} {y + 15} L{x + 33 * lado} {y + 37}", borde=(240, 248, 226), ancho=6.5))
    s.append(camino(f"M{x - 27} {y - 7} C{x - 27} {y - 42} {x + 27} {y - 42} {x + 27} {y - 7} C{x + 27} {y + 5} {x + 21} {y + 10} {x + 15} {y + 13} "
                    f"V{y + 22} Q{x + 15} {y + 26} {x + 11} {y + 26} H{x - 11} Q{x - 15} {y + 26} {x - 15} {y + 22} V{y + 13} "
                    f"C{x - 21} {y + 10} {x - 27} {y + 5} {x - 27} {y - 7} Z", relleno="#f3fae4", borde=oscuro, ancho=2.4))
    for lado in (-1, 1):
        s.append(f'<ellipse cx="{x + 11 * lado}" cy="{y - 4}" rx="7.6" ry="8.4" fill="{c(oscuro)}"/>')
        s.append(circulo(x + 12.5 * lado, y - 5, 2.2, c(claro)))
    s.append(poligono([(x, y + 5), (x + 4, y + 12), (x - 4, y + 12)], relleno=c(oscuro)))
    s.append(camino(f"M{x - 5} {y + 18} V{y + 25} M{x + 5} {y + 18} V{y + 25}", borde=oscuro, ancho=2.2))
    return s


DIBUJOS = {"roja": llama, "azul": corazon, "verde": calavera}


def icono(tipo):
    color = TIPOS[tipo]
    s = [f'<svg xmlns="http://www.w3.org/2000/svg" width="{W}" height="{H}" viewBox="0 0 {W} {H}">', "<defs>",
         f'<linearGradient id="liquido" gradientUnits="userSpaceOnUse" x1="{CX}" y1="{CY - 30}" x2="{CX}" y2="{CY + R}">'
         f'<stop offset="0" stop-color="{c(mezcla(color, (255, 255, 255), 0.18))}"/>'
         f'<stop offset="1" stop-color="{c(mezcla(color, (0, 0, 0), 0.42))}"/></linearGradient>', "</defs>"]
    return "\n".join(s + botella(color, DIBUJOS[tipo]) + ["</svg>", ""])


def modelo_verde():
    """La botella azul con el líquido verde: en el .glb solo cambian nombres y color."""
    b = open(os.path.join(MODELO, "pocion_azul.glb"), "rb").read()
    largo = struct.unpack("<I", b[12:16])[0]
    j = json.loads(b[20:20 + largo].decode().replace("Azul", "Verde"))
    for m in j["materials"]:
        if m["name"].endswith("Liquido"):
            m["pbrMetallicRoughness"]["baseColorFactor"] = VERDE_MODELO
    t = json.dumps(j, separators=(",", ":")).encode()
    t += b" " * (-len(t) % 4)
    resto = b[20 + largo:]
    with open(os.path.join(MODELO, "pocion_verde.glb"), "wb") as f:
        f.write(b[:8] + struct.pack("<I", 20 + len(t) + len(resto)) + struct.pack("<I", len(t)) + b"JSON" + t + resto)


if __name__ == "__main__":
    for tipo in TIPOS:
        with open(os.path.join(AQUI, tipo + ".svg"), "w", encoding="utf-8", newline="\n") as f:
            f.write(icono(tipo))
        print(tipo + ".svg")
    if "--modelo" in sys.argv:
        modelo_verde()
        print("pocion_verde.glb")
