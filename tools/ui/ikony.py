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

# Kronika: księga firmy z gwiazdą i zakładką.
save("chronicle", "#a36bbd", "#5c3370", "#d3a2ea",
     p("M34 26 h54 a8 8 0 0 1 8 8 v64 h-56 a9 9 0 0 1-9-9 v-60 Z", "#8a5429") + f("M36 28.500 h7 v59 h-9.500 v-56 Z", "#6b3d1b")
     + p("M40 98 a7.500 7.500 0 0 1 0-15 h56 v15 Z", CREAM, 4) + line("M44 88.500 h50 M44 93 h50", SHADE, 2)
     + p(star(69, 54, 20, 0.52), GOLD, 4.5) + p("M78 80 h11 v25 l-5.500-5 l-5.500 5 Z", "#db4240", 3.6) + shine("M50 34 h32", 3.2, 0.7),
     spark(106, 30, 6) + spark(22, 34, 4.5) + spark(107, 82, 4.5))
