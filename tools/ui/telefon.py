"""Portrety dzwoniących i ikony telefonu służbowego (płaskie, gruby obrys). python tools/ui/telefon.py -> assets/ui/telefon/*.svg"""
import os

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


OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "ui", "telefon")


def c(x, y, r, fill, w=5):
    return p(f"M{x-r} {y} a{r} {r} 0 1 0 {2*r} 0 a{r} {r} 0 1 0 {-2*r} 0 Z", fill, w)


def eyes(y=62, dx=13, r=3.6):
    return c(64 - dx, y, r, INK, 0) + c(64 + dx, y, r, INK, 0) + c(64 - dx + 1.3, y - 1.4, 1.2, "#fff", 0) + c(64 + dx + 1.3, y - 1.4, 1.2, "#fff", 0)


def head(d="M38 54 c0-20 11-30 26-30 s26 10 26 30 v14 c0 17-12 27-26 27 s-26-10-26-27 Z", skin=SKIN, dark=SKIN2):
    ears = p("M39 58 c-9-4-13 3-10 9 c2 5 7 6 11 4 Z M89 58 c9-4 13 3 10 9 c-2 5-7 6-11 4 Z", skin)
    return ears + p(d, skin) + p("M87.500 56 v12 c0 15-10 24-22 24.500 c14-4 17-18 16-37 Z", dark, 0)


def body(fill, dark, extra=""):
    return p("M16 130 c0-22 14-32 34-35 h28 c20 3 34 13 34 35 Z", fill) + p("M92 103 c10 5 16 13 17 27 h-14 c0-10-1-19-3-27 Z", dark, 0) + extra


def nose(y=68):
    return p(f"M59 {y} q5 7 10 0", SKIN2, 4)


PEOPLE = {
    # szef: łysy, wąs, cygaro, garnitur
    "szef": ("#f5a83a", "#ffc46b", body("#4a4e69", "#353850", p("M52 95 L64 112 L76 95 L64 90 Z", "#fff6e2", 4) + p("M60 104 h8 l4 26 h-16 Z", "#e2574c", 4))
             + head() + p("M38 58 c-3-8-2-14 2-19 c2 6 2 12 2 19 Z M90 58 c3-8 2-14-2-19 c-2 6-2 12-2 19 Z", "#6b4a34", 4)
             + p("M44 52 l14 4 M84 52 l-14 4", w=5) + eyes() + p("M40 78 c6-10 18-10 24-4 c6-6 18-6 24 4 c-8 6-17 6-24 1 c-7 5-16 5-24-1 Z", "#6b4a34", 4.5)
             + p("M72 86 l22 5 -2 8 -21-6 Z", "#a5673a", 4) + p("M94 91 l5 1.500 -2 8 -5-1.500 Z", "#ff5a3c", 3.5)
             + p("M101 88 c6-6-2-10 4-17", w=4, stroke="#fff6e2") + shine("M50 34 q6-5 13-5")),
    # szwagier: czapka z daszkiem, zarost, podkoszulek, łańcuch
    "szwagier": ("#6fbf4a", "#93d771", body(SKIN, SKIN2, p("M36 99 c2 14 6 22 10 31 h36 c4-9 8-17 10-31 l-9-3 c-1 13-9 19-19 19 s-18-6-19-19 Z", "#fffdf5", 4.5)
                 + p("M46 101 c4 16 32 16 36 0", w=8) + p("M46 101 c4 16 32 16 36 0", w=3.5, stroke="#ffcb45"))
                 + head() + p("M41 70 c0 18 11 25 23 25 s23-7 23-25 c-3 6-8 7-12 6 c-6-4-16-4-22 0 c-4 1-9 0-12-6 Z", "#c98f68", 0)
                 + p("M38 54 c0-20 11-30 26-30 s26 10 26 30 v14 c0 17-12 27-26 27 s-26-10-26-27 Z")
                 + eyes() + nose() + p("M53 82 q11 9 22-1", "#fffdf5", 4.5)
                 + p("M34 48 c0-22 13-32 31-32 s30 11 30 31 Z", "#e2574c") + p("M80 19 c10 5 14 15 14 27 h-13 c1-10 1-19-1-27 Z", "#b03a3a", 0)
                 + p("M30 48 c16-7 46-8 82 2 c-5 8-14 8-22 6 c-22-5-40-4-56-1 c-6 0-7-4-4-7 Z", "#e2574c") + star(64, 34, 8) + shine("M42 36 q3-8 9-12")),
    # pani Halinka: siwy kok, okulary, korale
    "halinka": ("#f59ac0", "#ffbdd8", body("#9a6cc4", "#7a4fa3", "".join(c(x, y, 5, "#fff6e2", 3.5) for x, y in ((46, 98), (54, 104), (64, 106), (74, 104), (82, 98))))
                + c(64, 17, 12, "#e4e0ea") + p("M30 62 c-6-26 10-44 34-44 s40 18 34 44 c-2 10-12 12-13 2 c0-14-8-22-21-22 s-21 8-21 22 c-1 10-11 8-13-2 Z", "#e4e0ea")
                + head("M41 60 c0-14 10-22 23-22 s23 8 23 22 v8 c0 17-11 27-23 27 s-23-10-23-27 Z")
                + p("M41 56 c4-15 13-19 23-19 s19 4 23 19 c-8-8-14-10-23-10 s-15 2-23 10 Z", "#e4e0ea", 4.5) + eyes(65, 12)
                + p("M42 65 a10 10 0 1 0 20 0 a10 10 0 1 0-20 0 M66 65 a10 10 0 1 0 20 0 a10 10 0 1 0-20 0 M62 64 q2-2 4 0", w=4, stroke="#c0392b")
                + p("M54 82 q10 8 20 0", w=4.5) + c(47, 79, 4, "#ff9d8a", 0) + c(81, 79, 4, "#ff9d8a", 0) + shine("M44 27 q8-6 16-6")),
    # konkurencja: ulizany, brew w górze, niebieski kombinezon
    "rywal": ("#5fa8ff", "#8dc4ff", body("#2b5fb8", "#1f478c", p("M50 95 L64 108 L78 95", "none", 5) + p("M80 112 h18 v10 h-18 Z", "#fff6e2", 3.5) + p("M84 117 h10", w=3))
              + head() + p("M36 56 c-5-26 10-38 28-38 s36 10 28 38 c-4-9-6-14-8-17 c-14 4-28 2-38-3 c-5 5-8 11-10 20 Z", "#2f2a3a") + shine("M50 27 q12-4 24 0", 3.5, .5)
              + p("M44 55 h13 M71 50 q8-6 14 0", w=5) + eyes(63) + nose(69) + p("M52 82 q14 6 24-5", w=5) + p("M76 77 l3-2", w=4)),
    # Zenek: spanikowany, rozwiany włos, kropla potu
    "zenek": ("#ffd23f", "#ffe483", body("#3f9d8f", "#2e776c", p("M50 94 L64 104 L78 94 L74 90 H54 Z", "#fffdf5", 4))
               + head() + p("M37 54 c-7-10-2-16 2-17 c-3-9 6-13 10-11 c2-9 13-9 16-4 c6-6 15-2 15 4 c8 0 11 8 8 12 c5 4 5 10 1 16 c-3-7-5-10-9-12 c-12 3-22 2-32-2 c-6 3-9 8-11 14 Z", "#a5673a")
               + p("M45 52 q6-5 12-1 M71 51 q6-4 12 1", w=4.5) + c(51, 63, 7.5, "#fff", 4) + c(77, 63, 7.5, "#fff", 4) + c(52, 64, 3, INK, 0) + c(76, 64, 3, INK, 0)
               + p("M54 84 c2-9 18-9 20 0 c-3 5-17 5-20 0 Z", "#8a2f2f", 4.5) + p("M101 38 c7 9 7 15 0 16 c-7-1-7-7 0-16 Z", "#7fd4ff", 4)),
    # influencerka: różowe włosy, wielkie okulary
    "gwiazda": ("#a77bea", "#c6a4fa", p("M28 112 c-6-34-4-94 36-94 s42 60 36 94 Z", "#ff7ac8") + p("M88 34 c12 20 13 50 10 77 h-13 c4-30 6-55 3-77 Z", "#d94f9e", 0)
                + body("#ffcb45", "#e09a2a", p("M44 96 c6 12 34 12 40 0 l-6-3 h-28 Z", SKIN, 4)) + head("M41 56 c0-18 10-27 23-27 s23 9 23 27 v12 c0 17-11 27-23 27 s-23-10-23-27 Z")
                + p("M39 58 c0-20 10-32 25-32 s25 12 25 32 c-7-6-11-12-13-18 c-10 8-24 12-37 18 Z", "#ff7ac8", 4.5)
                + p("M39 58 h50 l-3 11 c-2 6-15 7-18 0 l-2-5 h-4 l-2 5 c-3 7-16 6-18 0 Z", "#2b1a10", 4) + p("M45 62 l7 7 M71 62 l7 7", w=3, stroke="#ff9ad8")
                + p("M55 81 c5-4 13-4 18 0 c-4 6-14 6-18 0 Z", "#e2374c", 4) + shine("M46 36 q6-9 14-10") + star(106, 26, 8)),
}


def handset(tile, dark):
    d = "M12 56 c0-24 22-38 52-38 s52 14 52 38 v10 a8 8 0 0 1-8 8 h-19 a8 8 0 0 1-8-8 v-11 c-10-5-24-5-34 0 v11 a8 8 0 0 1-8 8 h-19 a8 8 0 0 1-8-8 Z"
    return ('<g transform="rotate(-135 64 64) translate(0 14)">' + p(d, tile)
            + p("M14.500 58 c12-20 87-20 99 0 v8 a5.500 5.500 0 0 1-5.500 5.500 h-19 a5.500 5.500 0 0 1-5.500-5.500 v-12.500 c-12-6-27-6-39 0 v12.500 a5.500 5.500 0 0 1-5.500 5.500 h-19 a5.500 5.500 0 0 1-5.500-5.500 Z", dark, 0)
            + p(d) + "</g>")


def main():
    os.makedirs(OUT, exist_ok=True)
    svg = '<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128">{}</svg>'
    for name, (tile, light, art) in PEOPLE.items():
        rays = "".join(p(f"M64 70 L{x0} {y0} L{x1} {y1} Z", light, 0) for x0, y0, x1, y1 in
                       ((0, 0, 30, 0), (60, 0, 92, 0), (128, 6, 128, 40), (128, 72, 128, 104), (0, 40, 0, 72), (0, 104, 0, 128)))
        frame = "M4 28 a24 24 0 0 1 24-24 h72 a24 24 0 0 1 24 24 v72 a24 24 0 0 1-24 24 h-72 a24 24 0 0 1-24-24 Z"
        with open(f"{OUT}/{name}.svg", "w") as fh:
            fh.write(svg.format(f'<defs><clipPath id="k"><path d="{frame}"/></clipPath></defs><g clip-path="url(#k)">{p(frame, tile, 0)}{rays}{art}</g>{p(frame, w=6)}'))
    with open(f"{OUT}/odbierz.svg", "w") as fh:
        fh.write(svg.format(handset("#fffdf5", "#d9d3e0")))
    waves = p("M78 20 q24 6 30 30 M80 36 q10 4 13 14", w=12) + p("M78 20 q24 6 30 30 M80 36 q10 4 13 14", w=5, stroke="#fffdf5")
    with open(f"{OUT}/cel.svg", "w") as fh:
        fh.write(svg.format(c(64, 67, 56, INK, 0) + c(64, 62, 54, "#ff7ac8", 6) + p("M112 45 a53 53 0 0 1-90 48 a54 54 0 0 0 90-48 Z", "#d94f9e", 0)
                            + f'<g transform="translate(14 14) scale(.78)">{handset("#fffdf5", "#d9d3e0")}{waves}</g>'))


if __name__ == "__main__":
    main()
