"""Odznaki bez numeru (assets/ui/odznaki): tarcze rang 1-10, tarcza jeszcze niezdobytej rangi i medale za miejsce w rankingu firm.
Styl ikon z ikony.py: gruby ciemny obrys, płaskie cienie. Numer dopisuje gra (ui/rank_badge.gd).
python tools/ui/odznaki.py
"""
import math
import os

OUT = os.path.join(os.path.dirname(__file__), "../../assets/ui/odznaki")
INK = "#2b1a10"
# metal: jasny, zwykły, cień; pole tarczy: jasne, ciemne
METALS = {"braz": ("#f0b27a", "#c97b3f", "#8f4f22"), "srebro": ("#f4f7fb", "#b9c4d2", "#7f8da0"), "zloto": ("#ffe58a", "#f5b52e", "#b87410"), "krol": ("#ffe58a", "#f5b52e", "#b87410")}
FIELDS = {"braz": ("#8d5a35", "#6b3f20"), "srebro": ("#4f7196", "#34506f"), "zloto": ("#cf4f2c", "#9c3216"), "krol": ("#7b4bb3", "#50297f")}


def shield(k=1.0, dy=0.0):
    """Tarcza przeskalowana wokół środka."""
    q = lambda x, y: f"{64 + (x - 64) * k:.1f} {62 + dy + (y - 62) * k:.1f}"
    return f"M{q(64, 6)} C{q(80, 17)} {q(97, 21)} {q(113, 20)} L{q(113, 62)} C{q(113, 92)} {q(90, 111)} {q(64, 122)} C{q(38, 111)} {q(15, 92)} {q(15, 62)} L{q(15, 20)} C{q(31, 21)} {q(48, 17)} {q(64, 6)} Z"


def star(x, y, r):
    return "M" + " L".join(f"{x + math.sin(i * math.pi / 5) * r * (1 if i % 2 == 0 else .48):.2f} {y - math.cos(i * math.pi / 5) * r * (1 if i % 2 == 0 else .48):.2f}" for i in range(10)) + " Z"


def svg(name, body, defs=""):
    os.makedirs(OUT, exist_ok=True)
    with open(f"{OUT}/{name}.svg", "w", encoding="utf-8", newline="\n") as f:
        f.write(f'<svg xmlns="http://www.w3.org/2000/svg" width="256" height="256" viewBox="0 0 128 128">\n{defs}{body}\n</svg>\n')


def grad(i, a, b):
    return f'<linearGradient id="{i}" x1="0" y1="0" x2="0" y2="1"><stop offset="0" stop-color="{a}"/><stop offset="1" stop-color="{b}"/></linearGradient>'


def rank(no):
    kind = "krol" if no == 10 else ("braz", "srebro", "zloto")[(no - 1) // 3]
    light, mid, dark = METALS[kind]
    f0, f1 = FIELDS[kind]
    out = [f'<path d="{shield()}" fill="url(#m)" stroke="{INK}" stroke-width="7" stroke-linejoin="round"/>',
           f'<path d="{shield(.9)}" fill="none" stroke="{light}" stroke-width="3.5" stroke-linejoin="round" opacity=".9"/>',
           f'<path d="{shield(.77)}" fill="url(#f)" stroke="{dark}" stroke-width="4" stroke-linejoin="round"/>',
           f'<clipPath id="c"><path d="{shield(.74)}"/></clipPath><path d="M10 0 H64 V128 H10 Z" fill="#fff" opacity=".09" clip-path="url(#c)"/>']
    if no == 10:                         # legenda: korona zamiast gwiazdek
        out.append(f'<path d="M42 104 L38 82 L51 91 L64 76 L77 91 L90 82 L86 104 Z" fill="url(#m)" stroke="{INK}" stroke-width="5" stroke-linejoin="round"/>')
    else:                                # jedna, dwie, trzy gwiazdki w swoim metalu
        n = (no - 1) % 3 + 1
        for i in range(n):
            x = 64 + (i - (n - 1) / 2) * 22
            out.append(f'<path d="{star(x, 95 - (3 if n == 3 and i != 1 else 0), 11.5)}" fill="{light}" stroke="{INK}" stroke-width="4.5" stroke-linejoin="round"/>')
    svg(f"ranga_{no}", "\n".join(out), f"<defs>{grad('m', light, mid)}{grad('f', f0, f1)}</defs>\n")


def locked():
    svg("ranga_potem", f'<path d="{shield()}" fill="#e3d6bf" stroke="#b7a689" stroke-width="6" stroke-linejoin="round"/>\n<path d="{shield(.8)}" fill="#efe6d4" stroke="#d2c3a7" stroke-width="4" stroke-linejoin="round"/>')


def medal(no):
    light, mid, dark = METALS[("zloto", "srebro", "braz")[no - 1]]
    r0, r1 = (("#d9402f", "#a82a1d"), ("#3f74c4", "#2a5292"), ("#3f9a57", "#2a713d"))[no - 1]
    wave = " ".join(f"{'M' if i == 0 else 'L'}{64 + math.sin(i * math.pi / 14) * (47 if i % 2 else 42):.1f} {78 - math.cos(i * math.pi / 14) * (47 if i % 2 else 42):.1f}" for i in range(28)) + " Z"
    out = [f'<path d="M22 5 H50 L70 48 L46 58 Z" fill="{r0}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>',
           f'<path d="M106 5 H78 L58 48 L82 58 Z" fill="{r1}" stroke="{INK}" stroke-width="6" stroke-linejoin="round"/>',
           '<path d="M36 8 L57 52 M92 8 L71 52" stroke="#fff" stroke-width="5" opacity=".55"/>',
           f'<path d="{wave}" fill="url(#m)" stroke="{INK}" stroke-width="6.5" stroke-linejoin="round"/>',
           f'<circle cx="64" cy="78" r="33" fill="{mid}" stroke="{dark}" stroke-width="4"/>',
           f'<path d="M40 63 A29 29 0 0 1 64 49" fill="none" stroke="#fff" stroke-width="5" stroke-linecap="round" opacity=".7"/>']
    svg(f"medal_{no}", "\n".join(out), f"<defs>{grad('m', light, mid)}</defs>\n")


def plain():
    """Dalsze miejsca: papierowa plakietka na nitce."""
    svg("medal_dalej", '<path d="M50 6 L64 34 L78 6" fill="none" stroke="#b7a689" stroke-width="6" stroke-linecap="round" stroke-linejoin="round"/>\n'
        '<circle cx="64" cy="78" r="42" fill="#efe6d4" stroke="#b7a689" stroke-width="6"/>\n<circle cx="64" cy="78" r="32" fill="none" stroke="#cdbd9f" stroke-width="3.5" stroke-dasharray="7 6"/>\n'
        '<circle cx="64" cy="40" r="4.5" fill="#b7a689"/>')


if __name__ == "__main__":
    for i in range(1, 11):
        rank(i)
    locked()
    for i in (1, 2, 3):
        medal(i)
    plain()
