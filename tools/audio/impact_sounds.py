"""Dźwięki uderzeń przedmiotów (ItemSounds): rodziny brzmień z ElevenLabs, po 3 wersje każda.

    python tools/audio/impact_sounds.py gen KATALOG [rodzina ...]     surowe nagrania (pomija te, które już są)
    python tools/audio/impact_sounds.py cut KATALOG [rodzina ...]     wybór 3 najlepszych -> assets/audio/uderzenia

Klucz API: ELEVENLABS_API_KEY. Każda rodzina ma TAKES prób; `cut` odrzuca puste, z długim dudnieniem i z kilkoma
równie mocnymi uderzeniami, przycina ciszę przed uderzeniem i wyrównuje głośność słyszaną (LUFS w oknie 100 ms).
Który przedmiot należy do której rodziny: scripts/items/item_sounds.gd. Test: tools/preview/impact_check.tscn.
"""
import os
import sys
from concurrent.futures import ThreadPoolExecutor

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import elevenlabs_sfx  # noqa: E402
from process_sfx import load  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "audio", "uderzenia")
TAKES, KEEP = 4, 3
SR = 32000
LOUD_DB = -14.0
STYLE = ("One single impact: %s. Close-up foley recording, dry, punchy, natural, starts immediately, "
         "no reverb, no echo, no music, no voices, no footsteps")

# rodzina: (długość pliku w grze [s], opis uderzenia)
FAMILIES = {
    # miękkie
    "sofa": (.7, "a big upholstered couch dropped on a wooden floor, deep soft cushioned whump with a dull wooden frame thud"),
    "armchair": (.6, "an upholstered armchair dropped on the floor, soft padded thump with short wooden legs knock"),
    "bed": (.9, "a wooden bed with a mattress dropped on the floor, heavy wooden thud with muffled mattress springs"),
    "beanbag": (.6, "a beanbag chair dropped on the floor, soft dull flop with rustling foam beads"),
    "heavy_bag": (.6, "a heavy sandbag dropped on the floor, dense dull low thud, fabric, no ring"),
    "rug": (.6, "a thick rolled-up carpet dropped on the floor, muffled heavy fabric thump"),
    "cloth": (.4, "a stuffed teddy bear lands on a wooden floor once, one immediate soft low muffled pat"),
    "clothes_rack": (.9, "a metal clothing rack full of clothes bumped, soft fabric thump with clothes hangers rattling"),
    "bubble_wrap": (.6, "a roll of bubble wrap dropped on the floor, light plastic crinkle with two tiny pops"),
    # papier i karton
    "box": (.5, "a full taped cardboard moving box dropped on the floor, dull hollow cardboard thump"),
    "box_light": (.4, "an empty cardboard box dropped on the floor, light papery hollow tap"),
    "box_glass": (.8, "a cardboard box full of wrapped glassware dropped, cardboard thump with glasses clinking inside, nothing breaks"),
    "books": (.7, "a tall wooden bookcase full of books bumped hard, deep wooden thud with books sliding and thumping"),
    "book": (.4, "a thick heavy book dropped flat on a table, solid papery slap"),
    "papers": (.5, "a heavy tied stack of newspapers dropped on the floor, dense flat papery thump"),
    "cash": (.3, "a thin wad of banknotes dropped on a table, tiny light papery slap"),
    # drewno
    "wood_big": (.8, "a large wooden wardrobe dropped on the floor, deep heavy hollow wooden boom, solid boards"),
    "wood_drawers": (.8, "a wooden dresser dropped on the floor, solid wooden thud with drawers rattling once"),
    "wood_table": (.6, "a wooden table dropped on the floor, solid mid wooden knock of four legs landing together"),
    "wood_chair": (.5, "a light wooden chair dropped on the floor, short dry wooden clack"),
    "wood_crate": (.7, "a heavy wooden shipping crate dropped on concrete, thick plank thud, hollow and solid"),
    "pallet": (.7, "a wooden pallet dropped on concrete, loud flat clatter of loose planks"),
    "coffin": (.9, "a polished empty wooden coffin dropped, deep hollow wooden boom with brass handles rattling"),
    "frame": (.5, "a wooden picture frame lands on a wooden floor once, one immediate dull wooden knock"),
    "cat_tree": (.6, "a carpet-covered cat tree bumped, muffled padded wooden thump with a tiny bell jingle"),
    "wicker": (.6, "a rattan armchair hits the floor once, one short dull wooden thump with a brief dry creak"),
    "pool_table": (1.0, "a heavy pool table bumped, massive deep wooden slate thud with billiard balls clacking inside"),
    "foosball": (.9, "a foosball table dropped, wooden thud with metal rods and small plastic players rattling"),
    # szkło i ceramika
    "glass_table": (.7, "a wooden coffee table with a glass top hits the floor once, short wooden knock and a brief glass pane rattle, glass stays whole"),
    "mirror": (.7, "a large framed mirror bumped on the floor, wooden frame knock with a glass pane shivering, does not break"),
    "tv": (.6, "a big flat television lands on a wooden floor once, one immediate dull hollow plastic thud"),
    "crt": (.7, "an old heavy tube television dropped, dense plastic and wood thud with a faint glass and spring hum"),
    "china_cabinet": (1.1, "a wooden china cabinet bumped hard, wooden thud with many porcelain plates and glasses rattling inside"),
    "jars": (.8, "a wooden crate of full glass jars set down hard once, one wooden knock with a brief glass clink, glass stays whole"),
    "vase": (.5, "a hollow porcelain vase knocked on the floor, short ringing ceramic clonk, does not break"),
    "mug": (.4, "a ceramic coffee mug knocked on a table, small ceramic clink"),
    "porcelain": (.6, "a heavy porcelain toilet dropped on tiles, dense dull ceramic clunk, does not break"),
    "aquarium": (1.0, "a big glass fish tank full of water bumped, thick glass thunk with water sloshing inside"),
    "fishbowl": (.8, "a small round glass fishbowl with water bumped, glass clink with a small water slosh"),
    "lamp": (.6, "a metal floor lamp base hits the floor once, one immediate dull metal knock with a brief thin rattle"),
    "glass_art": (.9, "a heavy base with glass ornaments hits the floor once, one immediate thud with a brief soft crystal chime"),
    "bottle": (.5, "a full thick glass whiskey bottle knocked on wood, solid glass clunk"),
    # metal
    "appliance": (.9, "a refrigerator dropped on the floor, deep booming sheet metal thud, heavy, slightly hollow"),
    "washer": (.9, "a washing machine dropped, heavy sheet metal bang with the steel drum clonking inside"),
    "small_appliance": (.6, "a microwave oven dropped on the floor, boxy thin metal clunk with a small inner rattle"),
    "locker": (.8, "a metal filing cabinet dropped on the floor, loud sheet metal bang with metal drawers rattling"),
    "safe": (1.0, "a massive steel safe dropped on concrete, extremely heavy deep solid metal thud, very low, almost no ring"),
    "tools": (.9, "a metal tool cart bumped hard, metal clang with wrenches and tools rattling"),
    "machine": (.9, "a heavy iron lathe hits a concrete floor once, one immediate deep dense iron thud, very short"),
    "ladder": (.7, "an aluminum step ladder hits the floor once, one immediate light metal clack with a brief rattle"),
    "folding_chair": (.5, "a metal folding chair dropped, thin metal clack with a hinge squeak"),
    "metal_shelf": (.8, "a metal storage shelf bumped, thin steel frame rattle and clang"),
    "bicycle": (.8, "a bicycle hits the ground once, one immediate metal frame clunk with a brief chain rattle"),
    "gym_machine": (.9, "a heavy gym machine dropped, thick steel frame clank with weight plates knocking"),
    "barrel_metal": (.9, "an empty steel oil drum dropped on concrete, deep hollow metallic boom"),
    "keg": (.7, "a full steel beer keg dropped on concrete, heavy round metallic clonk with liquid inside"),
    "barrel_soup": (.9, "a heavy barrel full of thick liquid dropped, dull drum thud with sloshing inside"),
    "dumbbell": (.6, "a very heavy iron dumbbell hits a rubber gym floor once and stays, one deep dense iron thud, very short"),
    "barbell": (1.0, "a loaded barbell dropped in a gym, heavy iron weight plates clang together and thud"),
    "tank": (.7, "a fire extinguisher dropped on concrete, solid round pressurized steel tank clonk"),
    "trophy": (.5, "a small metal trophy knocked on a table, light hollow metal ting on a stone base"),
    "keys": (.4, "a key ring lands on a wooden table once and stays, one single tiny dull metal clink"),
    "tool_small": (.5, "a steel crowbar dropped on concrete, short bright iron clang"),
    "cauldron": (1.0, "a cast iron cauldron dropped on stone, deep dull iron bong, short decay"),
    "armor": (1.0, "a medieval suit of armor falling, steel plates clattering together"),
    "grill": (.7, "a kettle barbecue grill dropped, thin metal lid and grate rattling"),
    "cage": (.7, "a small wire pet cage bumped, thin wire bars rattling"),
    "sign": (.8, "a street sign pole falling on asphalt, long metal pole clang with a thin plate wobble"),
    "trash_can": (.7, "a metal trash can knocked over, hollow tinny metal bang with a lid rattle"),
    "vending": (1.0, "a big vending machine dropped, deep metal boom with cans and coins rattling inside"),
    "cart": (.8, "a steel hand truck hits the floor once, one immediate metal frame clunk with a brief wheel rattle"),
    "steel_sculpture": (.7, "a hollow polished steel sculpture dropped, short round metallic bonk"),
    "mobile": (.7, "a wire sculpture with thin metal plates bumped, light tin plates tinkling together"),
    # elektronika i zabawki
    "gadget": (.4, "a plastic remote control lands on a wooden table once, one immediate dull plastic knock"),
    "computer": (.6, "an old desktop computer with keyboard dropped, plastic casing clunk with keys rattling"),
    "typewriter": (.7, "an old iron typewriter lands on a wooden desk once, one immediate heavy dull metal clunk with a brief bell hum"),
    "speaker": (.6, "a loudspeaker cabinet dropped, dense hollow wooden box thump with a low cone thud"),
    "pinball": (1.1, "a pinball machine bumped hard, wooden thud with a steel ball rattling and small bells ringing"),
    "printer": (.9, "a big office copier dropped, heavy plastic crunch with trays and gears rattling"),
    "server": (.9, "a server rack bumped, heavy metal frame bang with loose panels and cables rattling"),
    # instrumenty
    "piano": (1.4, "an upright piano dropped, huge wooden boom with all strings resonating in a low dissonant rumble"),
    "guitar": (1.0, "an acoustic guitar knocked over, hollow wooden body thump with open strings ringing"),
    "cello": (1.1, "a cello knocked over, deep hollow wooden body knock with low strings humming"),
    "accordion": (.8, "an accordion dropped, wooden clunk with bellows wheezing a short sour chord"),
    "organ": (1.2, "a reed pump organ bumped, heavy wooden thud with a short wheezy low chord"),
    "record_player": (.7, "a vintage record player dropped, wooden box clunk with a short needle scratch"),
    "clock": (1.2, "a grandfather clock bumped once, one immediate wooden thud with a brief deep chime hum"),
    # kamień, ziemia, lód
    "stone": (.7, "a heavy marble statue dropped on the floor, very dense low stone thud with a gritty edge"),
    "gnome": (.5, "a painted ceramic garden gnome knocked on concrete, hollow earthenware clonk, does not break"),
    "plant": (.6, "a potted plant dropped on the floor, terracotta pot thunk with leaves rustling and soil"),
    "ice": (.8, "a big block of ice dropped on the floor, heavy glassy ice knock with small cracking"),
    "fish_ice": (.7, "a crate of fish on crushed ice dropped, wet thud with crushed ice rattling"),
    "cake": (.5, "a big creamy layered cake dropped on a table, soft wet splat with a small thud"),
    "meat_cart": (.8, "a metal butcher cart with hanging hams bumped, meaty slaps and metal hooks rattling"),
    # plastik i guma
    "plastic_bin": (.6, "an empty plastic crate dropped on the floor, light hollow plastic knock"),
    "plastic_barrel": (.7, "an empty plastic barrel dropped, deep hollow plastic bonk"),
    "bucket": (.5, "a full plastic tub with a lid dropped, dull heavy plastic thump"),
    "cone": (.4, "a rubber traffic cone dropped on asphalt, dull rubbery flop"),
    "inflatable": (.5, "an inflatable pool toy bumped, light airy rubber boing"),
    "ball": (.5, "a basketball bouncing once on a hard floor, round rubber bounce"),
    "duck": (.4, "a small hollow rubber toy lands on the floor once, one immediate tiny soft rubber tap"),
    "tire": (.6, "a car tire dropped on concrete, heavy dull rubber thump with a small bounce"),
    "cooler": (.8, "a big chest freezer hits the floor once, one immediate deep hollow thud with a brief chain clink"),
    "paint_can": (.5, "a full paint can dropped on the floor, solid tin clonk with a wire handle rattle"),
    "suitcase": (.6, "a packed hard suitcase dropped on the floor, solid leather and wood thump with metal latches"),
    "umbrellas": (.6, "a stand with umbrellas knocked over, wooden handles clattering in a metal tube"),
    "office_chair": (.7, "an office chair dropped, padded thump with plastic casters rattling"),
    "mannequin": (.6, "a hollow mannequin torso on a wooden stand knocked over, light hollow knock"),
    "trash_bags": (.6, "full plastic garbage bags dropped, crinkly plastic flop with muffled junk inside"),
    "chomp_chest": (.8, "an old wooden treasure chest dropped, wooden thud with the lid snapping shut and iron hinges"),
}

# Rzeczy, które nie mają prawa syczeć: środek widma [Hz], powyżej którego próba przegrywa z ciemniejszą.
DARK = {"cloth": 3000, "frame": 2500, "tv": 3000, "gadget": 5000, "typewriter": 6000, "cooler": 3000, "bicycle": 6000, "ladder": 6000}


def gen(raw, names):
    os.makedirs(raw, exist_ok=True)
    takes = int(os.environ.get("PROBY", TAKES))     # PROBY=8: cztery następne próby dla słabych rodzin
    jobs = [(n, k) for n in names for k in range(takes) if not os.path.exists("%s/%s_%d.wav" % (raw, n, k))]

    def one(job):
        n, k = job
        text = STYLE % FAMILIES[n][1]
        assert len(text) <= 450, n
        for tries in range(4):
            try:
                elevenlabs_sfx.generate("%s/%s_%d.wav" % (raw, n, k), max(1.0, FAMILIES[n][0] + .4), text, .55)
                return None
            except (SystemExit, OSError) as e:
                err = str(e)
                if "429" not in err and "HTTP 4" in err:
                    break
                __import__("time").sleep(3 * (tries + 1))
        return "%s_%d: %s" % (n, k, err)

    with ThreadPoolExecutor(4) as pool:
        bad = [r for r in pool.map(one, jobs) if r]
    print("nagrań %d, błędów %d" % (len(jobs), len(bad)), *bad, sep="\n")


def db(v):
    return 20 * np.log10(max(float(v), 1e-9))


def kweight(x, sr):
    """Przybliżone ważenie K: dół poniżej 60 Hz odpada, góra od 1,7 kHz o 4 dB mocniej."""
    f = np.fft.rfftfreq(len(x), 1 / sr)
    w = (f ** 2 / (f ** 2 + 60.0 ** 2)) * np.sqrt(1 + 1.5 * f ** 2 / (f ** 2 + 1700.0 ** 2))
    return np.fft.irfft(np.fft.rfft(x) * w, len(x))


def loud(x, sr):
    n = min(len(x), int(sr * .1))
    e = np.convolve(kweight(x, sr) ** 2, np.ones(n) / n, "full")
    return db(np.sqrt(e.max()))


def resample(x, sr):
    n = int(len(x) * SR / sr)
    s = np.fft.rfft(x)[:n // 2 + 1]
    return np.fft.irfft(s, n) * n / len(x)


def cut_one(path, length):
    """Jedno uderzenie od pierwszej mocnej chwili. Zwraca (dźwięk, ocena - mniej = lepiej, uwagi)."""
    a, sr = load(path)
    a = a.astype(float) - a.mean()
    peak = np.abs(a).max()
    if peak < .01:
        return None, 99.0, "cisza"
    hop = int(sr * .005)
    env = np.array([np.sqrt(np.mean(a[i:i + 2 * hop] ** 2)) for i in range(0, max(len(a) - 2 * hop, 1), hop)])
    env /= env.max()
    on = int(np.argmax(env > .3))
    while on > 0 and env[on - 1] > .06 and env[on - 1] < env[on]:
        on -= 1
    start = max(0, on * hop - int(sr * .002))
    b = a[start:start + int(sr * length)]
    left = len(b) / sr / length
    e = env[on:on + int(length / .005)]
    top = int(np.argmax(e))
    # drugie, równie mocne uderzenie po przerwie = nie jedno uderzenie
    again = 0.0
    for i in range(top + 24, len(e)):
        if e[top:i].min() < e[i] * .3:
            again = max(again, float(e[i]))
    score = 3 * max(0, again - .45) + 2 * (top * .005 > .12) * (top * .005) * 5 + 4 * (1 - min(left, 1)) * (left < .6) + on * .005 * .3
    score += 1.5 * float(e[-10:].mean()) if len(e) > 10 else 0
    b = resample(b, sr)
    fi, fo = int(SR * .001), int(len(b) * .35)
    b[:fi] *= np.linspace(0, 1, fi)
    b[-fo:] *= np.cos(np.linspace(0, np.pi / 2, fo)) ** 1.5
    b *= 10 ** ((LOUD_DB - loud(b, SR)) / 20)
    b = np.tanh(b / .92) * .92 if np.abs(b).max() > .75 else b
    return b, score, "szczyt %.0f ms, powtórka %.2f" % (top * 5, again)


def centre(x):
    f = np.abs(np.fft.rfft(x)) ** 2
    return float((np.fft.rfftfreq(len(x), 1 / SR) * f).sum() / f.sum())


def cut(raw, names):
    import wave
    os.makedirs(OUT, exist_ok=True)
    weak = []
    for n in names:
        takes = [cut_one("%s/%s_%d.wav" % (raw, n, k), FAMILIES[n][0]) + (k,) for k in range(12) if os.path.exists("%s/%s_%d.wav" % (raw, n, k))]
        takes = [(x, score + (.9 if centre(x) > DARK.get(n, 1e9) else 0), note, k) if x is not None else (x, score, note, k) for x, score, note, k in takes]
        takes = sorted((t for t in takes if t[0] is not None), key=lambda t: t[1])[:KEEP]
        if len(takes) < KEEP or takes[-1][1] > 1.0:
            weak.append(n)
        for i, (x, score, note, k) in enumerate(takes):
            with wave.open(os.path.join(OUT, "%s_%d.wav" % (n, i + 1)), "wb") as w:
                w.setnchannels(1)
                w.setsampwidth(2)
                w.setframerate(SR)
                w.writeframes((np.clip(x, -1, 1) * 32767).astype("<i2").tobytes())
            print("%-16s %d (próba %d) ocena %.2f  %.2f s  LUFS %.1f  środek %4.0f Hz  %s" % (n, i + 1, k, score, len(x) / SR, loud(x, SR), centre(x), note))
    print("do powtórki:", " ".join(weak) or "nic")


if __name__ == "__main__":
    if len(sys.argv) < 3 or sys.argv[1] not in ("gen", "cut"):
        sys.exit(__doc__)
    {"gen": gen, "cut": cut}[sys.argv[1]](sys.argv[2], sys.argv[3:] or list(FAMILIES))
