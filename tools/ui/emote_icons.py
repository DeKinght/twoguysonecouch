"""Ikony emotek w stylu menu (płaskie, gruby obrys, cień, błysk). python tools/ui/emote_icons.py -> assets/ui/emotki/*.svg"""
import os
import re

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ui", "emotki")
INK = "#2b1a10"
SKIN, SKIN2 = "#ffc49a", "#f09a6c"


def p(d, fill="none", w=5, stroke=INK, extra=""):
    line = f'stroke="{stroke}" stroke-width="{w}" stroke-linejoin="round" stroke-linecap="round"' if w else ""
    return f'<path d="{d}" fill="{fill}" {line} {extra}/>'


def shine(d, w=4, o=.9):
    return p(d, w=w, stroke="#fff", extra=f'opacity="{o}"')


def star(x, y, r, c="#fffdf5"):
    k = r * .24
    return p(f"M{x} {y-r} L{x+k} {y-k} L{x+r} {y} L{x+k} {y+k} L{x} {y+r} L{x-k} {y+k} L{x-r} {y} L{x-k} {y-k} Z", c, 0)


ICONS = {
    # papieros w ukosie z dymem
    "smoke": p("M88 50 c-9-9 6-15-3-25 c-4-5-1-10 4-13", w=13) + p("M88 50 c-9-9 6-15-3-25 c-4-5-1-10 4-13", w=6, stroke="#fff6e2")
        + p("M104 54 c-5-7 5-11 0-19", w=11) + p("M104 54 c-5-7 5-11 0-19", w=5, stroke="#d9d3e0")
        + '<g transform="rotate(-28 64 80)">' + p("M12 70 h98 v20 h-98 Z", "#fff6e2") + p("M12 82 h98 v8 h-98 Z", "#dccdb4", 0) + p("M12 70 h34 v20 h-34 Z", "#f5a83a")
        + p("M16 83 h27 v4.500 h-27 Z", "#cf7d22", 0) + p("M22 75 h2 M30 78 h2 M37 75 h2", w=3, stroke="#cf7d22") + p("M96 70 h14 q7 10 0 20 h-14 Z", "#ff5a3c") + p("M101 75 h6 v7 h-6 Z", "#ffcb45", 0)
        + p("M12 70 h98 q7 10 0 20 h-98 Z") + shine("M52 75 h30") + "</g>",
    # kufel z pianą
    "beer": p("M82 52 h14 a14 14 0 0 1 14 14 v16 a14 14 0 0 1-14 14 h-14", w=17) + p("M82 52 h14 a14 14 0 0 1 14 14 v16 a14 14 0 0 1-14 14 h-14", w=7, stroke="#dfe9f5")
        + p("M26 40 h58 v66 a8 8 0 0 1-8 8 h-42 a8 8 0 0 1-8-8 Z", "#ffcb45") + p("M68 42 h13.500 v64 a6 6 0 0 1-6 6 h-9 c3-20 3-45 1.500-70 Z", "#f5a83a", 0)
        + p("M42 62 v36 M57 62 v36", w=6, stroke="#fff0b8") + p("M22 50 c-10-6-6-20 6-20 c2-12 18-15 25-7 c8-9 24-5 25 7 c13 0 17 15 6 21 c-4 3-9 2-12-1 v10 a5 5 0 0 1-10 0 v-8 c-10 5-20 5-28 0 c-4 3-9 2-12-2 Z", "#fffdf5")
        + p("M30 47 c6 3 12 2 16-1 c8 4 18 4 26 0 c5 3 10 2 13-1", w=3.5, stroke="#e3d6bd") + star(107, 30, 8),
    # machająca dłoń
    "wave": p("M20 48 q-7 12 0 25 M8 42 q-10 18 0 38", w=5) + p("M108 48 q7 12 0 25 M120 42 q10 18 0 38", w=5)
        + p("M44 112 c-12-10-17-26-17-42 c0-8 11-9 13-1 l3 9 l-2-42 c0-9 12-9 13 0 l2 24 l1-34 c0-9 13-9 13 0 l1 34 l5-28 c2-8 13-6 12 2 l-4 34 l5-12 c4-8 14-3 11 5 c-5 18-8 38-20 51 Z", SKIN)
        + p("M50 109.500 h27.500 c10-12 14-29 18-44 c-9 14-18 30-45 36 Z", SKIN2, 0) + shine("M47.500 38 v14 M63 27 v14") + p("M50 88 q10-10 22-8", w=3.5),
    # kula dyskotekowa i nutka
    "dance": p("M56 4 v18", w=5) + '<circle cx="56" cy="70" r="46" fill="#b48cff" stroke="%s" stroke-width="5"/>' % INK
        + p("M84 36 a43 43 0 0 1-50 71 c30 0 55-30 50-71 Z", "#7d55d6", 0) + p("M12 58 q44 14 88 0 M12 82 q44 14 88 0 M24 38 q32 10 64 0 M26 104 q30 8 60 0", w=3.5)
        + p("M56 25 v90 M40 27 q-18 43 0 86 M72 27 q18 43 0 86", w=3.5) + p("M40 48 l14 2 v14 l-18-2 Z", "#ffe58a", 3) + p("M62 72 l15-2 v14 l-15 2 Z", "#ff8fb5", 3) + p("M22 66 l10 2 v14 l-9-2 Z", "#8ff0ff", 3)
        + p("M96 92 v-44 l24-7 v42", w=6) + p("M96 48 l24-7 v11 l-24 7 Z", "#ffcb45") + '<ellipse cx="88" cy="94" rx="11" ry="8.500" fill="#ffcb45" stroke="%s" stroke-width="5"/><ellipse cx="112" cy="85" rx="11" ry="8.500" fill="#ffcb45" stroke="%s" stroke-width="5"/>' % (INK, INK)
        + shine("M26 48 q8-14 20-17"),
    # gwizdek
    "boss": p("M22 40 l-10-9 M34 28 l-5-13 M12 54 l-12-3", w=5.5) + p("M44 42 h70 a5 5 0 0 1 5 5 v17 a5 5 0 0 1-5 5 h-26 a35 35 0 1 1-44-27 Z", "#e2574c")
        + p("M88 69 a35 35 0 0 1-63 19 c22 12 45 2 49-19 Z", "#b53a34", 0) + p("M66 44 h19 v14 h-14 Z", INK, 3) + '<circle cx="54" cy="77" r="17" fill="#fff6e2" stroke="%s" stroke-width="5"/><circle cx="58" cy="81" r="8" fill="#f5a83a" stroke="%s" stroke-width="3.5"/>' % (INK, INK)
        + p("M116 69 v8 a10 10 0 0 1-20 0", w=5) + shine("M28 70 q3-15 14-20 M94 50 h15"),
    # plik banknotów
    "cash": '<g transform="rotate(-9 64 70)">' + p("M20 46 h90 v50 h-90 Z", "#4c9a50") + p("M14 38 h90 v50 h-90 Z", "#6cc26f") + p("M8 30 h90 v50 h-90 Z", "#9be08f")
        + p("M12 69 h82 v7 h-82 Z", "#74c978", 0) + p("M16 38 h74 v34 h-74 Z", w=3, stroke="#4c9a50") + '<circle cx="53" cy="55" r="16" fill="#fff6e2" stroke="%s" stroke-width="4.5"/>' % INK
        + p("M44 50 h9 l-9 12 h10 M61 46 v16 M57.500 56 l7-4", w=3.5) + shine("M14 35 h18", 3.5) + "</g>" + star(112, 26, 10) + star(18, 112, 7),
    # poduszka z Zzz
    "nap": p("M14 74 c-6-12 4-18 14-12 c22-6 48-6 70 0 c10-6 20 0 14 12 c4 10 4 20 0 30 c6 12-4 18-14 12 c-22 5-48 5-70 0 c-10 6-20 0-14-12 c-4-10-4-20 0-30 Z", "#8fc0ff")
        + p("M17 100 c25 10 68 10 93 0 c1 2 0 3-1 5 c4 9-3 11-11 7 c-22 5-48 5-70 0 c-8 4-15 2-11-7 Z", "#5d93e0", 0) + p("M36 84 q27 11 54 0", w=4) + shine("M26 70 q8-3 18-4")
        + p("M60 26 h30 l-26 26 h30", w=15) + p("M60 26 h30 l-26 26 h30", w=7, stroke="#fff6e2") + p("M98 8 h18 l-15 16 h18", w=12) + p("M98 8 h18 l-15 16 h18", w=5, stroke="#ffcb45") + p("M34 32 h13 l-11 12 h13", w=11) + p("M34 32 h13 l-11 12 h13", w=4.5, stroke="#8ff0ff"),
    # kropla i kałuża
    "pee": '<ellipse cx="64" cy="106" rx="52" ry="14" fill="#f5b52e" stroke="%s" stroke-width="5"/>' % INK + p("M28 103 q36-10 72 0", w=4, stroke="#fff0b8")
        + p("M64 8 c12 22 30 36 30 57 a30 30 0 0 1-60 0 c0-21 18-35 30-57 Z", "#ffd93b") + p("M66 13 c12 20 26 33 25.500 52 a27.500 27.500 0 0 1-44 22 c22 0 30-30 18.500-74 Z", "#f0a92a", 0) + shine("M45 66 q0-12 8-20", 6)
        + p("M18 74 c5 8 9 12 9 17 a8 8 0 0 1-16 0 c0-5 4-10 7-17 Z M108 66 c5 8 9 12 9 17 a8 8 0 0 1-16 0 c0-5 4-10 7-17 Z", "#ffd93b", 4.5),
    # zielona chmura
    "fart": p("M34 96 c-22 0-28-28-8-34 c-6-22 24-32 34-14 c12-18 42-8 36 14 c20 4 18 34-6 34 c-8 14-26 14-32 4 c-6 6-18 6-24-4 Z", "#a6d84f")
        + p("M36 93.500 c30 2 58-6 62-31 c14 6 11 31-10 31 c-8 12-23 12-29 2 c-7 7-17 6-23-2 Z", "#6fa52c", 0) + p("M44 70 q6-9 12 0 M68 70 q6-9 12 0", w=5) + p("M50 82 q12-7 24 0", w=5) + shine("M30 66 q0-10 10-13")
        + p("M34 32 c-8-7 6-10-1-18 M64 26 c-8-7 6-10-1-18 M94 32 c-8-7 6-10-1-18", w=5.5),
    # nos z palcem
    "nose": p("M24 24 q14-12 28-3 M104 24 q-14-12-28-3", w=9) + p("M53 34 c0 16-5 22-12 28 c-17-3-29 7-27 20 c2 12 17 16 29 9 c9 10 33 10 42 0 c12 7 27 3 29-9 c2-13-10-23-27-20 c-7-6-12-12-12-28 c-7-4-15-4-22 0 Z", "#ff9d85")
        + p("M14.500 84 c3 9 17 12 28 4.500 c10 10 33 10 43 0 c11 7.500 25 4.500 28-4.500 c1-5 0-9-2-12 c-3 11-17 13-27 6 c-10 9-31 9-41 0 c-10 7-24 5-28-5 c-2 3-2 7-1 11 Z", "#e8705c", 0)
        + '<ellipse cx="42" cy="84" rx="8" ry="5" fill="%s"/><ellipse cx="86" cy="84" rx="9" ry="6" fill="%s"/>' % (INK, INK) + shine("M57 60 q-4 8-11 11", 5)
        + p("M77 122 v-35 a9 9 0 0 1 18 0 v35", SKIN) + p("M88 92 h5 v30 h-5 Z", SKIN2, 0) + p("M80 104 h10", w=3.5)
        + '<circle cx="36" cy="110" r="9" fill="#a6d84f" stroke="%s" stroke-width="4.500"/>' % INK,
}


def main():
    os.makedirs(OUT, exist_ok=True)
    for name, body in ICONS.items():
        shadow = re.sub(r'fill="#[0-9a-f]+"', 'fill="#000"', re.sub(r'stroke="#[0-9a-f]+"', 'stroke="#000"', body))
        shadow = re.sub(r' opacity="[.0-9]+"', "", shadow)
        svg = (f'<svg xmlns="http://www.w3.org/2000/svg" width="192" height="192" viewBox="-6 -4 144 144">\n'
               f'<g opacity=".25" transform="translate(4 6)">{shadow}</g>\n{body}\n</svg>\n')
        open(os.path.join(OUT, name + ".svg"), "w").write(svg)


if __name__ == "__main__":
    main()
