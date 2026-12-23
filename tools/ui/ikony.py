"""Ikony aplikacji na komputerze (assets/ui/ikony/<id>.svg) w stylu kursora: gruby ciemny obrys, krem i pomarańcz, płaskie cienie.
python tools/ui/ikony.py
"""
import math
import os
import re

OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/ikony")
INK, CREAM, SHADE, ORANGE, DARK, GOLD = "#2b1a10", "#fff6e2", "#ecd3a6", "#f5a83a", "#c9721a", "#ffcb45"


def p(d, fill, w=5.0):
    return f'<path d="{d}" fill="{fill}" stroke="{INK}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def f(d, fill):
    return f'<path d="{d}" fill="{fill}"/>'


def line(d, color=INK, w=5.0):
    return f'<path d="{d}" fill="none" stroke="{color}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def circle(x, y, r, fill, w=5.0):
    s = f' stroke="{INK}" stroke-width="{w}"' if w else ""
    return f'<circle cx="{x}" cy="{y}" r="{r}" fill="{fill}"{s}/>'


def star(x, y, r, k=0.5):
    return "M" + " L".join(f"{x + math.sin(i * math.pi / 5) * r * (1 if i % 2 == 0 else k):.2f} {y - math.cos(i * math.pi / 5) * r * (1 if i % 2 == 0 else k):.2f}" for i in range(10)) + " Z"


def shine(d, w=3.5, a=0.75):
    """Biały połysk: kreska przy krawędzi."""
    return f'<path d="{d}" fill="none" stroke="#fff" stroke-opacity="{a}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"/>'


def spark(x, y, r, c="#fffdf5"):
    k = r * 0.24
    return f'<path d="M{x} {y - r} L{x + k} {y - k} L{x + r} {y} L{x + k} {y + k} L{x} {y + r} L{x - k} {y + k} L{x - r} {y} L{x - k} {y - k} Z" fill="{c}"/>'


def group(body, move):
    return f'<g transform="{move}">{body}</g>'


def sprite(name, box, body):
    """Sam rysunek bez kafelka (np. dostawczak na pasku wczytywania). box = x, y, szerokość, wysokość."""
    x, y, w, h = box
    with open(f"{OUT}/{name}.svg", "w") as fh:
        fh.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="{w * 3}" height="{h * 3}" viewBox="{x} {y} {w} {h}">\n{body}\n</svg>')


def save(name, tile, low, light, body, extra=""):
    """Kafelek z promieniami, kropkami i połyskiem, na nim rysunek z cieniem przesuniętym jak przy kursorze.
    `extra` = błyski i drobiazgi bez cienia."""
    shadow = re.sub(r'(fill|stroke)="#[0-9a-f]+"', r'\1="#000"', re.sub(r'<path[^>]*stroke-opacity[^>]*/>', "", body))
    top = "M10 35 a27 27 0 0 1 27-27 h54 a27 27 0 0 1 27 27 v44 a27 27 0 0 1-27 27 h-54 a27 27 0 0 1-27-27 Z"
    rays = "".join(f'<path d="M64 60 L{64 + 110 * math.cos(q):.1f} {60 + 110 * math.sin(q):.1f} L{64 + 110 * math.cos(q + 0.26):.1f} {60 + 110 * math.sin(q + 0.26):.1f} Z"/>'
                   for q in (i * math.pi / 6 + 0.12 for i in range(12)))
    dots = "".join(f'<circle cx="{x + (6 if (y // 9) % 2 else 0)}" cy="{y}" r="{(y - 66) / 17:.2f}"/>' for y in range(75, 107, 9) for x in range(4, 126, 12))
    svg = f'''<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128">
<defs><clipPath id="t"><path d="{top}"/></clipPath></defs>
<rect x="7" y="10" width="114" height="112" rx="30" fill="#000" opacity=".28" stroke="#000" stroke-width="6"/>
<rect x="7" y="5" width="114" height="112" rx="30" fill="{low}" stroke="{INK}" stroke-width="6"/>
<path d="{top}" fill="{tile}"/>
<g clip-path="url(#t)"><g fill="{light}" opacity=".5">{rays}</g><g fill="{low}" opacity=".5">{dots}</g></g>
<path d="M14.500 47 v-11 a23 23 0 0 1 23-23 h20 M66 13 h5" fill="none" stroke="#fff" stroke-opacity=".6" stroke-width="3.500" stroke-linecap="round"/>
<g opacity=".28" transform="translate(3 5)">{shadow}</g>
{body}{extra}
</svg>'''
    with open(f"{OUT}/{name}.svg", "w") as fh:
        fh.write(svg)


# Zlecenia: karton z taśmą i nadrukami, a z niego wystają lampa, kwiatek i poduszka.
save("jobs", "#f08c2e", "#c4601a", "#ffb257",
     p("M29 55 L64 41 L99 55 L64 69 Z", "#6b3f1d")
     + line("M47 52 V28", INK, 7) + line("M47 52 V28", GOLD, 2.6) + p("M38 14 H56 L62 30 H32 Z", "#fff0b8", 4.5) + f("M50 16.300 h4.500 l4.500 11.500 h-6.500 Z", GOLD)
     + p("M82 55 C80 44 80 38 83 30", "none", 4) + p("M83 34 c-9 1-14-4-15-12 c9-1 14 4 15 12 Z", "#6fbf4a", 4) + p("M83 32 c1-10 7-15 16-14 c1 10-6 15-16 14 Z", "#6fbf4a", 4)
     + p("M82 45 c8 1 13-2 15-10 c-9-2-14 2-15 10 Z", "#3f9444", 4) + line("M73 26 l6 5 M95 21 l-8 7", "#3f9444", 2)
     + p("M55 44 c4 2 14 2 18 0 c3 4 3 14 0 18 h-18 c-3-4-3-14 0-18 Z", "#e2574c", 4) + f("M69.500 46 c2.500 4 2.500 11 0 14 h-6 c5-3 7-8 6-14 Z", "#b03a3a") + shine("M57 48 q-1 4 0 8", 2.5)
     + p("M29 55 L64 69 V105 L29 90 Z", "#dba465") + p("M99 55 L64 69 V105 L99 90 Z", "#f2c88c")
     + f("M31.500 82 L61.500 95 V101 L31.500 88.500 Z", "#c0844a") + f("M96.500 82 L66.500 95 V101 L96.500 88.500 Z", "#dba465")
     + p("M43 60.500 L51 64 V79 l-4-3.500 -4 .5 Z", "#8fd0f0", 3.5) + line("M35 71 v5 M39 73 v5 M35 80 l4 1.500", "#9a6530", 2.5)
     + group(p("M77 88 l12-5 v-15 l-12 5 Z", CREAM, 3.5) + line("M80.500 82 v-5.500 m-1.800 2 l1.800-2.500 1.800 1 M85.500 80 v-5.500 m-1.800 2 l1.800-2.500 1.800 1", "#e2574c", 2), "translate(0 8.500)")
     + p("M29 55 L64 69 L51 81 L15 66 Z", "#f7d9a6") + p("M99 55 L64 69 L77 81 L113 66 Z", "#ffe8bf")
     + line("M22 65.500 l27 11 M106 65.500 l-27 11", "#d9a866", 2.2) + shine("M30 60 l29 11.500", 2.5) + shine("M98 60 l-14 5.500", 2.5),
     spark(108, 45, 6) + spark(20, 42, 4.5))


# Bank: banknot, stosik monet z karbami i moneta przodem ze znakiem złotówki.
def stack(x, y, n):
    out = ""
    for i in range(n):
        yy, dx = y - i * 10.5, (0, 1.5, -1, 1, 0)[i % 5]
        xx = x + dx
        out += p(f"M{xx - 21} {yy - 10.5} v10.500 a21 8.500 0 0 0 42 0 v-10.500 Z", ORANGE, 4.5)
        out += f(f"M{xx + 6} {yy + 5.6} a21 8.500 0 0 0 12.700-5.800 v-7 a21 8.500 0 0 1-12.700 6 Z", DARK)
        out += line("".join(f"M{xx + k} {yy + 1.5 - abs(k) * 0.12:.1f} v4 " for k in (-14, -8.5, -3)), "#a85a12", 2)
        out += f'<ellipse cx="{xx}" cy="{yy - 10.5}" rx="21" ry="8.500" fill="{GOLD}" stroke="{INK}" stroke-width="4.500"/>'
    return out + f'<ellipse cx="{x}" cy="{y - n * 10.5}" rx="12.500" ry="4" fill="none" stroke="{DARK}" stroke-width="2.200"/>' + shine(f"M{x - 15} {y - n * 10.5 - 1} q3-4 10-4.800", 2.5, 0.9)


note = p("M0 0 h54 v30 h-54 Z", "#8fd08a", 4.5) + line("M5 5 h44 v20 h-44 Z", "#3f9444", 2) + circle(27, 15, 7.5, "#d8f2c8", 0) + line("M24.500 12.500 h5 l-5 5 h5", "#3f9444", 2.2) + line("M10 10 v10 M44 10 v10", "#3f9444", 2.2)
save("bank", "#35b89c", "#1c8270", "#6fdcc0",
     group(note, "translate(56 21) rotate(14)") + group(note, "translate(50 28) rotate(-7)")
     + stack(39, 92, 5) + circle(82, 76, 27, ORANGE) + f("M82 51.500 a24.500 24.500 0 0 1 0 49 a30 30 0 0 0 0-49 Z", DARK)
     + line("M82 53 v4 M98 60 l-2.500 2.500 M66 60 l2.500 2.500 M59 76 h4 M66 92 l2.500-2.500 M82 99 v-4", "#a85a12", 2.4)
     + circle(80.5, 76, 18.5, GOLD, 0) + f'<circle cx="80.500" cy="76" r="18.500" fill="none" stroke="{DARK}" stroke-width="2.400"/>'
     + line("M72 70 h11 l-11 13.500 h11 M90.500 65 v18.500 M86.500 77.500 l8-5", INK, 4.4) + shine("M66 69 q3.500-8 11-9.500", 3, 0.95),
     spark(107, 57, 7) + spark(21, 27, 5) + spark(63, 99, 4))

# Opinie: dwa dymki, gwiazda z połyskiem, mniejsze gwiazdki i linijki tekstu.
save("reviews", "#ea5f55", "#ae3438", "#ff968a",
     p("M66 18 h34 a12 12 0 0 1 12 12 v22 a12 12 0 0 1-12 12 h-34 a12 12 0 0 1-12-12 v-22 a12 12 0 0 1 12-12 Z", GOLD) + f("M97 20.500 h3 a9.500 9.500 0 0 1 9.500 9.500 v22 a9.500 9.500 0 0 1-9.500 9.500 h-3 Z", ORANGE)
     + p("M31 30 h55 a14 14 0 0 1 14 14 v35 a14 14 0 0 1-14 14 h-27 l-19 16 v-16 h-9 a14 14 0 0 1-14-14 v-35 a14 14 0 0 1 14-14 Z", CREAM)
     + f("M19.500 74 v5 a11.500 11.500 0 0 0 11.500 11.500 h11.500 v13 l15.500-13 h28 a11.500 11.500 0 0 0 11.500-11.500 v-5 a11.500 11.500 0 0 1-11.500 8 h-55 a11.500 11.500 0 0 1-11.500-8 Z", SHADE)
     + p(star(58, 55, 21, 0.53), GOLD, 4.8) + f("M58 55 L65 67.500 L69.300 70.500 L58 64.300 L46.700 70.500 L48 64 Z", ORANGE) + f("M58 38.500 L62.800 48.800 L74 50.500 L58 55 Z", "#ffe08a") + shine("M48.500 51 l5.500-1 l2-4.500", 2.4, 0.95)
     + p(star(31.5, 62, 8.5, 0.52), GOLD, 3.6) + p(star(84.5, 62, 8.5, 0.52), GOLD, 3.6)
     + line("M31 79 h33 M71 79 h14", "#b98f58", 3.6) + shine("M23.500 46 v-2 a8 8 0 0 1 8-8 h12", 3, 1)
     + p("M103 80 c-3-6-12-4-12 3 c0 6 8 10 12 14 c4-4 12-8 12-14 c0-7-9-9-12-3 Z", "#ff7a90", 4) + shine("M95.500 82 q.5-3 3-3", 2.4, 0.95),
     spark(27, 21, 5.5) + spark(45, 19, 3))

# Ranking: puchar z gwiazdą i tabliczką, wieniec, konfetti.
leaves = ""
for i, (x, y, q) in enumerate([(27, 91, 62), (19.5, 79, 38), (17.5, 65, 12), (20, 51, -10)]):
    leaves += group(p("M0 0 c-8-3-10-10-8-17 c7 2 11 8 8 17 Z", "#6fbf4a" if i % 2 else "#58a83c", 3.6), f"translate({x} {y}) rotate({-q})")
save("ranking", "#4f86e0", "#2c55a6", "#86b4ff",
     group(leaves, "translate(13 9) scale(.88)") + f'<g transform="translate(115 9) scale(-.88 .88)">{leaves}</g>'
     + line("M42 33 H29 c0 16 6 25 19 27 M86 33 h13 c0 16-6 25-19 27", INK, 13) + line("M42 33 H29 c0 16 6 25 19 27 M86 33 h13 c0 16-6 25-19 27", GOLD, 4.5) + line("M86 36 h10 M84 59 q7-2 10-9", ORANGE, 2.4)
     + p("M58 70 h12 l3 18 h-18 Z", ORANGE) + p("M54 75 h20 a3 3 0 0 1 0 6 h-20 a3 3 0 0 1 0-6 Z", GOLD, 3.6)
     + p("M40 26 H88 c0 27-5 46-24 48 c-19-2-24-21-24-48 Z", GOLD) + f("M77 29 h8.500 c-.5 23-6 40.500-21.500 42.500 c-3 0-5-.5-7-1.500 c14-3 19-17 20-41 Z", ORANGE)
     + p("M36 19 h56 a4 4 0 0 1 4 4 v2 a4 4 0 0 1-4 4 h-56 a4 4 0 0 1-4-4 v-2 a4 4 0 0 1 4-4 Z", "#ffdc78", 4.5) + shine("M37.500 23.500 h20", 2.4, 0.95)
     + p(star(63, 47, 13.5, 0.52), CREAM, 4) + f("M63 47 L67.500 55.500 L70.500 57 L63 53 L55.500 57 L56.300 53 Z", SHADE) + shine("M45.500 35 q.5 12 4.500 21", 3.2, 0.9)
     + p("M43 86 h42 a4 4 0 0 1 4 4 v15 h-50 v-15 a4 4 0 0 1 4-4 Z", "#8a5429") + f("M41.500 98.500 h45 v4 h-45 Z", "#653a1a") + p("M50 89 h28 v12.500 h-28 Z", GOLD, 3) + line("M62 93.500 l2.800-1.500 v6.500", INK, 2.8),
     '<g stroke="#2b1a10" stroke-width="1.600"><rect x="22" y="19" width="6" height="4.500" rx="1" fill="#ff7a90" transform="rotate(24 25 21)"/><rect x="101" y="17" width="6" height="4.500" rx="1" fill="#8ff0c0" transform="rotate(-30 104 19)"/></g>'
     + spark(108, 33, 5) + spark(19, 37, 4))

# Tapeta: obrazek w ramie z kanapą na wzgórzu, pędzel i świeża farba.
save("wallpaper", "#a386e0", "#6547a3", "#cbb4ff",
     p("M28 21 h62 a8 8 0 0 1 8 8 v52 a8 8 0 0 1-8 8 h-62 a8 8 0 0 1-8-8 v-52 a8 8 0 0 1 8-8 Z", "#d98b3a") + f("M22.500 78 v3 a5.500 5.500 0 0 0 5.500 5.500 h62 a5.500 5.500 0 0 0 5.500-5.500 v-3 Z", "#a85f20") + shine("M25 32 v-2 a4 4 0 0 1 4-4 h20", 2.6, 0.8)
     + p("M30 31 h58 v48 h-58 Z", "#7cc7ee", 4.2) + f("M32 33 h54 v10 h-54 Z", "#5fb0e2")
     + circle(76, 42, 6.5, GOLD, 3.6) + f("M37 47 a4 4 0 0 1 4-5 a6 6 0 0 1 11 0 a4 4 0 0 1 2 5 Z", "#fff") + f("M60 53 a3 3 0 0 1 3-3 a4.500 4.500 0 0 1 8 0 a3 3 0 0 1 1 3 Z", "#fff")
     + p("M54 79 c5-12 12-17 19-17 c6 0 11 3 15 8 v9 Z", "#3f9444", 3.8) + p("M30 79 v-9 c5-6 10-8 16-8 c10 0 18 6 23 17 Z", "#6fbf4a", 3.8) + line("M36 72 l1.500-3 M44 75 l1.500-3 M53 74 l1.500-3 M76 72 l1.500-3", "#2c7a34", 2)
     + p("M39 53 h14 v6 h3 v7 h-20 v-7 h3 Z", "#e2574c", 3.2) + line("M46 54 v5 M40 60.500 h12", INK, 2)
     + p("M58 104 c-2-9 5-16 13-15 l5 5 c1 9-5 13-18 10 Z", "#ff7a90", 4.2) + shine("M64 98 q1-4 5-5", 2.4, 0.95)
     + p("M71 89 l7-7 l8 8 l-7 7 Z", "#dfe6ee", 4.2) + p("M78 82 L104 50 a5.500 5.500 0 0 1 9 7 L86 90 Z", GOLD, 4.4) + f("M83.500 87 L110 55.500 a3 3 0 0 0 .5-3 L82 85.500 Z", ORANGE) + circle(107, 56, 1.6, INK, 0)
     + p("M24 102 c0-5 7-7 14-5 c6-3 11 1 9 5 c-3 5-23 5-23 0 Z", "#ff7a90", 3.8) + shine("M30 101 q3-2 6-1", 2.2, 0.95),
     spark(108, 28, 6) + spark(106, 96, 4))

# Wolna jazda: dostawczak z kanapą na boku, bagażem na dachu, spalinami i drogą.
VAN = (p("M24 27 h27 a5 5 0 0 1 0 10 h-27 a5 5 0 0 1 0-10 Z", "#e2574c", 4) + circle(24, 32, 5, "#ff9a8a", 3.4) + line("M34 28.500 v7 M44 28.500 v7", CREAM, 2.6)
     + p("M57 26 h13 v11 h-13 Z", "#dba465", 4) + line("M63.500 28 v7", CREAM, 2.8)
     + p("M17 37 h57 v50 h-57 Z", ORANGE) + f("M19.500 76 h52 v8.500 h-52 Z", DARK) + line("M22 43 h46", "#ffd08a", 2.6) + line("M19.500 72.500 h52", CREAM, 3.4)
     + p("M74 47 h15 c4 0 7 2 9 5 l9 15 c3 1 5 4 5 7 v13 h-38 Z", CREAM) + f("M76.500 77 h33 v7.500 h-33 Z", SHADE)
     + p("M81 54 h8 c2 0 3 1 4 2 l7 12 h-19 Z", "#8fd0f0", 4) + shine("M86 57.500 l-2 7 M91 58 l-1.500 6", 2.4, 0.95) + line("M79 70.500 v13 M84 74 h5", INK, 2.6)
     + p("M108 73 h4 v6 h-4 Z", GOLD, 3) + p("M98 85 h16 v4 h-16 Z", "#c9d2da", 3)
     + p("M35 54 v-3 a4 4 0 0 1 4-4 h14 a4 4 0 0 1 4 4 v3 a4 4 0 0 1 7 2 v11 h-36 v-11 a4 4 0 0 1 7-2 Z", CREAM, 3.6) + line("M46 49 v8 M34 58 h24 M34 58 v6 M58 58 v6", INK, 2.4)
     + "".join(circle(x, 90, 12, INK, 0) + circle(x, 90, 7, "#c9d2da", 0) + circle(x, 90, 2.6, INK, 0) + line(f"M{x} 84.500 v2 M{x} 93.500 v2 M{x - 5.5} 90 h2 M{x + 3.5} 90 h2", INK, 1.8) for x in (37, 92))
     + circle(13, 82, 4.5, "#ffffff", 3) + circle(9, 74, 3, "#ffffff", 2.6))
save("free_roam", "#5cb8e0", "#2f7ca3", "#a2e0fa",
     f("M10 91 h108 v4 c0 7-5 11-11 11 h-86 c-6 0-11-4-11-11 Z", "#4a4f5c") + line("M24 101 h12 M50 101 h12 M76 101 h12 M100 101 h6", "#ffe9a8", 3) + VAN,
     spark(100, 26, 6) + spark(113, 40, 3.5))

# --- Garderoba (ui/outfit_screen.gd): zakładki z częściami postaci ---
OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/garderoba")
PEACH, BLUSH, HAIR, HAIR2 = "#ffc39c", "#f28f74", "#5a3324", "#7d4a33"
STACHE = "M64 {0} c-5-9-17-10-24-2 c-5 6-11 8-18 5 c1 13 12 19 24 17 c9-1 15-5 18-11 c3 6 9 10 18 11 c12 2 23-4 24-17 c-7 3-13 1-18-5 c-7-8-19-7-24 2 Z"

# Skóra: łysa głowa z uszami, nosem i rumieńcami.
save("skora", "#5fc0a8", "#2f8a76", "#9be6d2",
     circle(29, 66, 10, PEACH) + circle(99, 66, 10, PEACH) + line("M29 62 q-4 4 0 8 M99 62 q4 4 0 8", "#d98a62", 2.6)
     + p("M64 22 c22 0 35 17 35 40 c0 24-14 40-35 40 c-21 0-35-16-35-40 c0-23 13-40 35-40 Z", PEACH) + f("M64 99.500 c-19 0-31-14-32-34 c5 17 17 25 32 25 c15 0 27-8 32-25 c-1 20-13 34-32 34 Z", "#eda37a")
     + circle(43, 74, 7, BLUSH, 0) + circle(85, 74, 7, BLUSH, 0) + circle(51, 57, 4.6, INK, 0) + circle(77, 57, 4.6, INK, 0) + circle(52.5, 55.5, 1.5, "#ffffff", 0) + circle(78.5, 55.5, 1.5, "#ffffff", 0)
     + line("M43 46 q7-5 13-1 M85 46 q-7-5-13-1", INK, 4) + p("M64 60 c8 0 12 5 12 10 c0 6-5 9-12 9 c-7 0-12-3-12-9 c0-5 4-10 12-10 Z", BLUSH, 4.2) + line("M53 88 q11 7 22 0", INK, 4)
     + shine("M41 41 q6-10 17-12", 4, 0.9),
     spark(105, 30, 6) + spark(22, 34, 4.5))

# Wąs: sumiasty, z nosem i grzebykiem.
save("was", "#f0a63a", "#c06f1b", "#ffcf7d",
     p("M64 25 c14 0 22 8 22 18 c0 11-9 17-22 17 c-13 0-22-6-22-17 c0-10 8-18 22-18 Z", BLUSH) + shine("M51 39 q3-7 11-8", 3.6, 0.9)
     + p(STACHE.format(62), HAIR) + f("M25.500 69.500 c4 8 12 11.500 21 10 c7-1 13-4 17-11 c4 7 10 10 17 11 c9 1.500 17-2 21-10 c-3 9-11 13.500-21 12 c-8-1-14-5-17-11 c-3 6-9 10-17 11 c-10 1.500-18-3-21-12 Z", "#41241a")
     + line("M36 66 q8-7 17-3 M75 63 q9-3 17 3 M44 73 q8-1 12-5 M84 73 q-8-1-12-5", HAIR2, 3)
     + p("M34 90 h60 v8 h-60 Z", "#7cc7ee", 4) + p("M36 98 h5 v9 h-5 Z M46 98 h5 v9 h-5 Z M56 98 h5 v9 h-5 Z M66 98 h5 v9 h-5 Z M76 98 h5 v9 h-5 Z M86 98 h5 v9 h-5 Z", "#7cc7ee", 3),
     spark(103, 40, 6) + spark(24, 45, 5))

# Kask: z grzebieniem i czołówką.
save("kask", "#4f8fe0", "#2a5ba8", "#8fc0ff",
     p("M28 80 c0-29 15-49 36-49 c21 0 36 20 36 49 Z", GOLD) + f("M84 40 c9 9 13.500 22 13.500 37.500 h-17 c1-14-1-28-6-41 c3 .5 6.500 1.500 9.500 3.500 Z", ORANGE)
     + p("M54 80 c-2-22 0-40 3-51 c1-4 13-4 14 0 c3 11 5 29 3 51 Z", "#ffdc78") + f("M67 29 c3 11 5.500 28 4.500 48.500 h-6 c1-20 0-36-2-49.500 Z", GOLD)
     + p("M22 77 h84 a6 6 0 0 1 6 6 c0 6-4 9-10 10 c-24 5-52 5-76 0 c-6-1-10-4-10-10 a6 6 0 0 1 6-6 Z", GOLD) + f("M18.500 85 c1 3 4 5 8 5.500 c24 4.500 51 4.500 75 0 c4-.5 7-2.500 8-5.500 c-28 6-63 6-91 0 Z", ORANGE)
     + p("M55 56 h18 a3 3 0 0 1 3 3 v9 a3 3 0 0 1-3 3 h-18 a3 3 0 0 1-3-3 v-9 a3 3 0 0 1 3-3 Z", "#8a93a3", 4) + circle(64, 63.5, 5, CREAM, 3) + shine("M36 66 q2-17 13-26", 4, 0.95) + shine("M24 82 h22", 2.6, 0.9),
     spark(106, 34, 6.5) + spark(23, 41, 4.5) + spark(100, 104, 4))

# Koszula w kratę.
check = "".join(f'<path d="{d}" fill="none" stroke="{c}" stroke-width="{w}"/>' for d, c, w in (("M48 33 V101 M80 33 V101", "#ff9a94", 9), ("M40 58 H88 M40 82 H88", "#ff9a94", 9), ("M48 33 V101 M80 33 V101 M40 58 H88 M40 82 H88", "#ffd2cc", 2.4)))
save("koszula", "#7b68d8", "#4c3ca0", "#b3a5ff",
     p("M46 27 L20 42 L14 68 L32 73 L38 60 V102 H90 V60 L96 73 L114 68 L108 42 L82 27 Z", "#db4240") + check + line("M20 60 l15 4 M108 60 l-15 4", "#ff9a94", 6)
     + line("M46 27 L20 42 L14 68 L32 73 L38 60 V102 H90 V60 L96 73 L114 68 L108 42 L82 27")
     + p("M46 27 c8 7 28 7 36 0 l3 12 l-13 10 l-8-10 l-8 10 l-13-10 Z", CREAM) + line("M64 41 V101", "#8f2525", 3.4) + "".join(circle(64, y, 3, CREAM, 2.4) for y in (56, 70, 84, 96))
     + p("M72 62 h13 v12 l-6.500 4 l-6.500-4 Z", "#db4240", 3.4) + shine("M25 46 l16-9", 3.2, 0.8),
     spark(104, 26, 6) + spark(22, 28, 4.5) + spark(104, 96, 5))

# Spodnie: ogrodniczki.
save("spodnie", "#f3c24a", "#c78a1c", "#ffe08e",
     line("M46 24 L48 46 M82 24 L80 46", INK, 14) + line("M46 24 L48 46 M82 24 L80 46", "#3f77b3", 5)
     + p("M44 44 h40 l3 22 h6 l3 38 h-24 l-8-24 l-8 24 h-24 l3-38 h6 Z", "#3f77b3") + f("M84 68 h6.500 l2.600 33.500 h-9 Z M53 101.500 l8-23 l-1-8 h-4 l-9 31 Z", "#285a8c")
     + line("M37 95 h19 M72 95 h19", "#a9cbee", 5) + p("M39 64 h50 v8 h-50 Z", "#8a5429", 4) + p("M58 62 h12 v12 h-12 Z", "#dfe6ee", 3.4)
     + p("M54 49 h20 v7 q-10 7-20 0 Z", "#5a92cd", 3) + circle(48, 47, 4.4, GOLD, 3) + circle(80, 47, 4.4, GOLD, 3) + line("M44 80 l-1 9 M84 80 l1 9", "#a9cbee", 2.2) + shine("M45 57 l-1.500 4", 3, 0.7),
     spark(105, 36, 6) + spark(23, 44, 5))

# Buty: robocze, z grubą podeszwą.
save("buty", "#e2705a", "#a83c33", "#ffab95",
     p("M39 26 h32 l1 28 c8 8 24 8 32 17 c5 5 5 12 5 18 h-72 c-2-22 0-42 2-63 Z", "#a87343") + f("M106 80 v6.500 h-66.500 c-.5-5-.5-9 0-13 c20 8 45 10 66.500 6.500 Z", "#7a5430")
     + p("M83 60 c12 4 24 9 26 21 v5 h-16 c1-12-3-20-10-26 Z", "#c99058", 3.6)
     + p("M36 25 h38 v11 h-38 Z", "#c99058", 4) + p("M33 87 h78 v13 h-14 v-4 h-10 v4 h-12 v-4 h-10 v4 h-12 v-4 h-8 v4 h-12 Z", "#4a3a34")
     + line("M60 45 l13-3 M60 54 l14-4 M64 63 l14-6", INK, 6.5) + line("M60 45 l13-3 M60 54 l14-4 M64 63 l14-6", CREAM, 3) + shine("M43 44 q-1 12-1 22", 3.6, 0.8) + shine("M94 72 q7 3 9 8", 2.8, 0.9),
     spark(101, 38, 6.5) + spark(23, 50, 4.5))

# --- Menu główne (ui/main_menu.gd) ---
OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/menu")

sprite("dostawczak", (0, 20, 120, 86), VAN)
sprite("dom", (10, 14, 108, 100), p("M26 58 h76 v50 h-76 Z", CREAM) + f("M28.500 96 h71 v9.500 h-71 Z", SHADE) + p("M16 60 L64 20 L112 60 Z", "#e2574c") + f("M30 57.500 h75 L64 24 l-6 5 L92 57.500 Z", "#b03a3a")
       + p("M55 74 h18 v34 h-18 Z", "#8a5429", 4) + circle(68.5, 92, 1.8, GOLD, 0) + p("M34 70 h14 v14 h-14 Z M80 70 h14 v14 h-14 Z", "#8fd0f0", 4) + line("M41 70 v14 M87 70 v14", INK, 2.6))

# Dołącz: słuchawka z falami.
save("dolacz", "#58b368", "#2f7d43", "#9be0a4",
     p("M34 27 c5-5 11-5 15 0 l8 10 c3 4 3 9 0 13 l-5 5 c4 9 11 16 20 21 l5-5 c4-4 9-4 13-1 l10 8 c5 4 5 10 0 15 c-7 8-17 10-28 6 c-20-7-37-24-44-44 c-4-11-2-21 6-28 Z", "#e2574c")
     + f("M28.500 52 c7 20 23 37 44 45 c10 4 19 2 25.500-4.500 l-9-7.500 c-6 4-14 3-21-1 c-14-8-25-19-31-33 c-2-5-2-10 1-14 l-4-5 c-6 5-8 12-5.500 20 Z", "#b03a3a")
     + shine("M37 32 q4-4 7 0 l5 6", 3.4, 0.9) + line("M70 43 q13 2 15 15 M73 27 q26 3 29 31", INK, 11) + line("M70 43 q13 2 15 15 M73 27 q26 3 29 31", CREAM, 4.6),
     spark(26, 96, 5) + spark(108, 104, 4))

# Ustawienia: zębatka i klucz.
teeth = "".join(f'<g transform="rotate({a} 58 62)">{p("M50 24 h16 l3 14 h-22 Z", "#c9d2da")}</g>' for a in range(0, 360, 45))
save("ustawienia", "#8a93a8", "#5a6178", "#b9c1d4",
     teeth + circle(58, 62, 28, "#c9d2da") + f("M58 87.500 a25.500 25.500 0 0 0 25.500-25.500 c-5 11-14 17-25.500 17 c-11 0-20.500-6-25.500-17 a25.500 25.500 0 0 0 25.500 25.500 Z", "#98a4b1") + circle(58, 62, 11.5, "#5a6178") + shine("M38 58 q3-14 16-16", 3.6, 0.95)
     + group(p("M-6-30 v-12 c-9 3-14 11-12 20 c1 6 5 10 10 12 v44 a8 8 0 0 0 16 0 v-44 c5-2 9-6 10-12 c2-9-3-17-12-20 v12 l-6 5 Z", ORANGE) + f("M2.500-8 v45 a5.500 5.500 0 0 0 3-3 v-43 Z", DARK) + shine("M-3 0 v28", 2.8, 0.8), "translate(89 80) rotate(38) scale(.86)"),
     spark(100, 29, 6) + spark(23, 101, 4.5))

# Wyjdź: uchylone drzwi i strzałka.
save("wyjdz", "#e0634f", "#a83c33", "#ff9d8b",
     p("M30 23 h50 v82 h-50 Z", "#3a2b44") + p("M30 23 L63 32 V113 L30 105 Z", "#a87343") + f("M57 33 l3.500 1 v75.500 l-3.500-1 Z", "#7a5430") + p("M37 36 l16 4 v24 l-16-3 Z M37 70 l16 3 v23 l-16-4 Z", "#c99058", 3) + circle(56.5, 72, 3.4, GOLD, 2.8)
     + p("M70 57 h17 v-12 l23 20 l-23 20 v-12 h-17 Z", GOLD) + f("M72.500 66 h17 v-1 h17 l-17 14 v-8.500 h-17 Z", ORANGE) + shine("M75 61.500 h13", 2.8, 0.95),
     spark(99, 29, 6) + spark(98, 101, 4.5))

# Kosz (kasowanie zapisu).
save("kosz", "#e0634f", "#a83c33", "#ff9d8b",
     p("M37 46 h54 l-5 56 a5 5 0 0 1-5 4 h-34 a5 5 0 0 1-5-4 Z", "#c9d2da") + f("M77 48.500 h11 l-4.500 52 a3 3 0 0 1-3 3 h-7 Z", "#98a4b1") + line("M52 58 l2 36 M64 58 v36 M76 58 l-2 36", INK, 4.6)
     + p("M31 34 h66 a4 4 0 0 1 4 4 v4 a4 4 0 0 1-4 4 h-66 a4 4 0 0 1-4-4 v-4 a4 4 0 0 1 4-4 Z", "#dfe6ee") + p("M52 34 v-6 a5 5 0 0 1 5-5 h14 a5 5 0 0 1 5 5 v6", "none") + shine("M34 40 h18", 2.8, 0.95))


# --- Ikona gry: głowa robotnika (assets/ui/ikona.svg; icon.png i icon.ico robi tools/ui/ikona_gry.py) ---
OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui")
inside = lambda body: f'<g clip-path="url(#k)">{body}</g>'
save("ikona", "#6a52c4", "#432f92", "#9c84f0",
     '<clipPath id="k"><rect x="10" y="-10" width="108" height="124" rx="27"/></clipPath>'
     # koszula w kratę i szelki
     + inside(p("M12 124 c2-17 14-23 32-24 h40 c18 1 30 7 32 24 Z", "#db4240") + line("M25 103 v14 M103 103 v14 M14 111 h22 M92 111 h22", "#ff9a94", 5) + line("M34 100 l6 18 M94 100 l-6 18", INK, 15) + line("M34 100 l6 18 M94 100 l-6 18", "#3f77b3", 6))
     # uszy, głowa, bokobrody
     + circle(25, 71, 9.5, PEACH) + circle(103, 71, 9.5, PEACH) + line("M24 67 q-4 4 0 8 M104 67 q4 4 0 8", "#d98a62", 3)
     + p("M29 55 h70 c4 32-9 55-35 55 c-26 0-39-23-35-55 Z", PEACH) + f("M64 107.500 c-20 0-31-15-32.500-36 c6 17 17 26 32.500 26 c15.500 0 26.500-9 32.500-26 c-1.500 21-12.500 36-32.500 36 Z", "#eda37a")
     + f("M31.500 56 h8 v15 q-4 4-8 1 Z M96.500 56 h-8 v15 q4 4 8 1 Z", HAIR) + circle(42, 73, 6.5, BLUSH, 0) + circle(86, 73, 6.5, BLUSH, 0)
     # wąs i nos
     + group(p("M64 80 c-6-9-20-10-28-2 c-6 6-12 7-19 4 c1 14 13 21 27 19 c10-1 16-5 20-12 c4 7 10 11 20 12 c14 2 26-5 27-19 c-7 3-13 2-19-4 c-8-8-22-7-28 2 Z", HAIR, 6) + f("M20.500 87 c4 8 13 11 23 9.500 c9-1 16-5 20.500-12.500 c4.500 7.500 11.500 11.500 20.500 12.500 c10 1.500 19-1.500 23-9.500 c-3 9-12 13-23 11.500 c-9-1-16-5-20.500-12 c-4.500 7-11.500 11-20.500 12 c-11 1.500-20-2.500-23-11.500 Z", "#3d2118")
     + line("M31 85 q9-6 18-3 M79 82 q9-3 18 3 M42 92 q9 0 14-6 M86 92 q-9 0-14-6", HAIR2, 3.4), "translate(11.500 16) scale(.82)")
     + p("M64 58 c12 0 17 7 17 14.500 c0 9-7 13.500-17 13.500 c-10 0-17-4.500-17-13.500 c0-7.500 5-14.500 17-14.500 Z", BLUSH) + f("M64 83.500 c-9 0-14-4-14.500-10 c4 4 8.500 5.500 14.500 5.500 c6 0 10.500-1.500 14.500-5.500 c-.5 6-5.500 10-14.500 10 Z", "#d96f55") + shine("M53.500 70 q2-5 7-6", 3.6, 0.95)
     # kask
     + p("M24 52 c0-26 15-42 40-42 c25 0 40 16 40 42 Z", GOLD) + f("M84 16 c12 7 17.500 19 17.500 33.500 h-17 c1-13-1-25-6-36 c2 .5 4 1.500 5.500 2.500 Z", ORANGE)
     + p("M53 52 c-3-18 0-34 3-43 c2-5 14-5 16 0 c3 9 6 25 3 43 Z", "#ffdc78") + f("M67.500 8 c4 10 6 25 4.500 41.500 h-6.500 c1-16 0-31-2.500-42.500 c2-.3 3.500 0 4.500 1 Z", GOLD)
     + p("M20 47 h88 a6.500 6.500 0 0 1 6.500 6.500 c0 6-4 9-10 10 c-26 5-55 5-81 0 c-6-1-10-4-10-10 a6.500 6.500 0 0 1 6.500-6.500 Z", GOLD) + f("M16.500 55.500 c1 3.500 4 5 8 5.700 c25 4.500 54 4.500 79 0 c4-.7 7-2.200 8-5.700 c-29 6.500-66 6.500-95 0 Z", ORANGE) + shine("M32 39 q3-14 15-21", 4.6, 0.95) + shine("M22 52.500 h26", 3, 0.95),
     spark(108, 24, 6.5) + spark(19, 27, 5))
