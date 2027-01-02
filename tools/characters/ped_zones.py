"""Maski stref (skóra, włosy, ubrania) na teksturach przechodniów - do losowych kolorów (scripts/traffic/ped_look.gd).

    python tools/characters/ped_zones.py [postać ...] [--podglad katalog]

Wejście: assets/characters/<postać>/<postać>.glb i <postać>_Image_0.png (kolor), bez zmian.
Wyjście: assets/characters/looks/<postać>_a.png i _b.png - po cztery maski w kanałach RGBA.
Kolejność stref: a = skóra, włosy, góra, dół; b = czapka, buty, dodatek 1, dodatek 2 (co to jest u której
postaci - ZONES niżej). Na koniec wypisuje kolor bazowy każdej strefy (sRGB) - te same liczby są w PedLook.BASE.

Każdy piksel dostaje strefę po najbliższym kolorze wzorcowym i miejscu na ciele. Czego nie ma na liście stref
(oczy, złoto, białe koszulki, aparat), zostaje takie, jak namalowane.
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy.ndimage import binary_dilation, binary_opening, distance_transform_edt, label, uniform_filter

sys.dont_write_bytecode = True
from janusz_fix import DIAL, GOLD, LINK, WHITE  # noqa: E402
from worker_parts import accessor, bake, read_glb  # noqa: E402

ROOT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "assets", "characters")
WORK = 2048
SIZE = 1024
SKIN, HAIR, TOP, BOTTOM, HAT, SHOES, EXTRA1, EXTRA2 = range(8)
KEEP = 8  # nie ruszać

BACK = True   # piąte pole: tylko za osią głowy (rondo z tyłu opada niżej niż z przodu, gdzie na tej wysokości są oczy)

# postać: lista (strefa, kolor wzorcowy, od wysokości, do wysokości [ułamek wzrostu], ewentualnie BACK)
ZONES = {
    "ziomek": [
        (SKIN, (142, 86, 56), 0, 1), (SKIN, (178, 110, 74), 0, 1), (SKIN, (95, 52, 32), 0, 1),
        (TOP, (117, 57, 181), .25, .75), (TOP, (90, 40, 140), .25, .75),
        (BOTTOM, (137, 151, 171), .04, .38), (BOTTOM, (118, 132, 152), .04, .38), (BOTTOM, (165, 178, 195), .04, .38),
        (HAT, (16, 16, 16), .82, 1), (HAT, (40, 40, 40), .82, 1), (HAT, (16, 16, 16), .797, .82, BACK), (HAT, (40, 40, 40), .797, .82, BACK),
        (KEEP, (16, 16, 16), 0, .82),
        (SHOES, (188, 36, 33), 0, .14), (SHOES, (119, 24, 24), 0, .14),
        (KEEP, (251, 238, 108), 0, 1), (KEEP, (200, 180, 60), 0, 1), (KEEP, (250, 252, 249), 0, 1)],
    "kark": [
        (SKIN, (210, 131, 94), 0, 1), (SKIN, (202, 127, 91), 0, 1), (SKIN, (165, 95, 65), 0, 1), (SKIN, (228, 160, 120), 0, 1),
        (TOP, (246, 246, 246), .36, .78), (TOP, (215, 215, 215), .36, .78),
        (BOTTOM, (45, 51, 57), .05, .42), (BOTTOM, (62, 70, 78), .05, .42), (BOTTOM, (30, 34, 40), .05, .42),
        (SHOES, (26, 20, 16), 0, .09),
        (KEEP, (9, 5, 4), .42, 1), (KEEP, (26, 20, 16), .42, 1), (KEEP, (248, 221, 92), 0, 1), (KEEP, (205, 175, 60), 0, 1),
        (KEEP, (238, 227, 207), 0, .12), (KEEP, (214, 203, 190), 0, .12), (KEEP, (246, 246, 246), .78, 1)],
    "babcia": [
        (SKIN, (231, 178, 151), 0, 1), (SKIN, (240, 195, 168), 0, 1), (SKIN, (205, 145, 120), 0, 1),
        (HAIR, (165, 161, 156), .70, 1), (HAIR, (130, 126, 122), .70, 1), (HAIR, (195, 192, 188), .70, 1),
        (TOP, (103, 43, 47), .28, .75), (TOP, (80, 32, 36), .28, .75), (TOP, (125, 55, 60), .28, .75),
        (BOTTOM, (26, 31, 37), .13, .42), (BOTTOM, (40, 47, 56), .13, .42),
        (SHOES, (22, 23, 20), 0, .12), (SHOES, (45, 46, 42), 0, .12),
        (KEEP, (169, 145, 123), 0, .2), (KEEP, (146, 123, 110), 0, 1), (KEEP, (253, 245, 229), 0, 1), (KEEP, (60, 45, 38), .6, 1)],
    "grubas": [
        (SKIN, (205, 147, 118), .08, 1), (SKIN, (214, 162, 134), .08, 1), (SKIN, (174, 135, 113), .7, 1), (SKIN, (165, 110, 85), .08, 1),
        (HAIR, (28, 19, 8), .68, 1), (HAIR, (48, 27, 13), .68, 1), (HAIR, (80, 55, 40), .68, 1),
        (TOP, (205, 193, 177), .30, .76), (TOP, (185, 170, 145), .30, .76), (TOP, (222, 212, 198), .30, .76),
        (BOTTOM, (60, 61, 63), .07, .38), (BOTTOM, (45, 46, 47), .07, .38), (BOTTOM, (78, 80, 82), .07, .38),
        (SHOES, (14, 32, 50), 0, .09), (SHOES, (25, 50, 75), 0, .09),
        (KEEP, (205, 193, 177), 0, .12), (KEEP, (225, 220, 210), 0, .12), (KEEP, (240, 235, 230), .7, 1)],
    "nerd": [
        (SKIN, (222, 168, 143), 0, 1), (SKIN, (232, 185, 160), 0, 1), (SKIN, (205, 140, 118), 0, 1),
        (HAIR, (45, 30, 18), .70, 1), (HAIR, (62, 42, 26), .70, 1), (HAIR, (30, 20, 12), .86, 1),
        (TOP, (177, 129, 68), .30, .68), (TOP, (188, 140, 78), .30, .68), (TOP, (155, 110, 55), .30, .68),
        (EXTRA1, (122, 76, 36), .38, .62), (EXTRA1, (105, 62, 30), .38, .62),
        (BOTTOM, (91, 59, 32), .06, .36), (BOTTOM, (113, 77, 46), .06, .36), (BOTTOM, (70, 44, 24), .06, .36),
        (KEEP, (19, 16, 12), .3, .86), (KEEP, (199, 190, 178), 0, .12), (KEEP, (240, 235, 228), 0, 1), (KEEP, (121, 108, 97), 0, .12)],
    "czarnababa": [
        (SKIN, (122, 78, 56), 0, 1), (SKIN, (142, 94, 70), 0, 1), (SKIN, (98, 60, 42), 0, 1),
        (HAIR, (36, 24, 14), .66, 1), (HAIR, (52, 36, 24), .66, 1),
        (TOP, (117, 73, 132), .28, .70), (TOP, (98, 58, 112), .28, .70), (TOP, (140, 96, 155), .28, .70),
        (BOTTOM, (23, 23, 22), .07, .36), (BOTTOM, (38, 38, 37), .07, .36),
        (HAT, (243, 193, 95), .66, .92), (HAT, (225, 170, 75), .66, .92),
        (EXTRA1, (214, 90, 65), .66, .92),
        (KEEP, (230, 227, 224), 0, 1), (KEEP, (225, 187, 137), .3, .68), (KEEP, (170, 60, 90), .2, .4), (KEEP, (196, 182, 196), .3, .68)],
    "czarnygruby": [
        (SKIN, (119, 77, 56), .24, 1), (SKIN, (140, 92, 68), .24, 1), (SKIN, (95, 60, 42), .24, 1),
        (TOP, (212, 164, 94), .47, .76), (TOP, (190, 145, 80), .47, .76),
        (EXTRA1, (170, 59, 56), .40, .66), (EXTRA1, (140, 45, 45), .40, .66),
        (EXTRA2, (59, 108, 105), .36, .60), (EXTRA2, (45, 88, 86), .36, .60),
        (HAIR, (30, 40, 65), .315, .55), (HAIR, (40, 52, 82), .315, .55),
        (BOTTOM, (20, 27, 43), .09, .335), (BOTTOM, (24, 30, 47), .09, .335), (BOTTOM, (35, 44, 66), .09, .335),
        (HAT, (14, 14, 12), .865, 1), (HAT, (32, 32, 30), .865, 1), (KEEP, (14, 14, 12), .6, .865),
        (SHOES, (194, 146, 88), 0, .19), (SHOES, (170, 122, 70), 0, .19),
        (KEEP, (245, 212, 135), 0, 1), (KEEP, (255, 235, 180), 0, 1), (KEEP, (50, 33, 24), 0, .2), (KEEP, (119, 77, 56), 0, .2)],
    "meksykanin": [
        (SKIN, (183, 117, 83), 0, .84), (SKIN, (200, 135, 100), 0, .84), (SKIN, (157, 113, 85), .7, .84), (SKIN, (155, 92, 62), 0, .84),
        (HAIR, (26, 21, 15), .62, .835), (HAIR, (45, 38, 30), .62, .835),
        (BOTTOM, (24, 45, 65), .12, .37), (BOTTOM, (36, 62, 88), .12, .37), (BOTTOM, (16, 32, 48), .12, .37),
        (HAT, (237, 217, 183), .80, 1), (HAT, (215, 192, 155), .80, 1), (HAT, (170, 135, 105), .84, 1),
        (HAT, (237, 217, 183), .73, .80, BACK), (HAT, (215, 192, 155), .73, .80, BACK),
        (SHOES, (83, 47, 23), 0, .22), (SHOES, (67, 38, 20), 0, .22), (SHOES, (105, 62, 32), 0, .22),
        (SHOES, (83, 47, 23), .30, .40), (SHOES, (67, 38, 20), .30, .40),
        (SHOES, (72, 40, 18), .845, .95), (SHOES, (55, 32, 17), .845, .95), (SHOES, (72, 40, 18), .80, .845, BACK), (SHOES, (55, 32, 17), .80, .845, BACK),
        (KEEP, (26, 21, 15), 0, .6), (KEEP, (150, 150, 150), .28, .42), (KEEP, (250, 248, 245), .6, .70)],
    "chinczyk": [
        (SKIN, (214, 159, 123), .10, 1), (SKIN, (226, 176, 142), .10, 1), (SKIN, (179, 122, 92), .10, 1),
        (HAIR, (25, 24, 20), .70, .90), (HAIR, (48, 45, 40), .70, .90),
        (TOP, (177, 68, 50), .38, .72), (TOP, (150, 52, 38), .38, .72), (TOP, (200, 88, 68), .38, .72),
        (HAT, (195, 175, 145), .828, 1), (HAT, (170, 150, 120), .828, 1), (HAT, (195, 175, 145), .75, .828, BACK), (HAT, (170, 150, 120), .75, .828, BACK),
        (EXTRA1, (153, 133, 98), .335, .72), (EXTRA1, (179, 158, 127), .335, .72), (EXTRA1, (130, 112, 82), .335, .72),
        (BOTTOM, (179, 158, 127), .17, .335), (BOTTOM, (160, 140, 108), .17, .335), (BOTTOM, (195, 175, 145), .17, .335),
        (EXTRA2, (40, 50, 34), .30, .44), (EXTRA2, (55, 66, 46), .30, .44),
        (KEEP, (25, 24, 20), 0, .70), (KEEP, (57, 57, 57), 0, .70), (KEEP, (237, 231, 218), 0, .2), (KEEP, (240, 238, 235), .3, 1), (KEEP, (120, 120, 120), .3, .9)],
    # Ważniak i Janusz (ten sam model): marynarka i spodnie są namalowane jednym kolorem - dzieli je dopiero dolny brzeg marynarki (trousers).
    # Dodatek 1 to krawat, dodatek 2 - koszula z mankietami, "nakrycie" (HAT) - poszetka. Siwe skronie i zegarek bez zmian.
    "wazniak": [
        (SKIN, (234, 176, 148), .14, 1), (SKIN, (222, 160, 134), .14, 1), (SKIN, (200, 135, 110), .14, 1), (SKIN, (165, 105, 85), .6, 1),
        (HAIR, (56, 43, 36), .722, 1), (HAIR, (74, 60, 54), .722, 1), (HAIR, (38, 28, 24), .722, 1),
        (TOP, (72, 48, 25), .03, .72), (TOP, (58, 38, 20), .03, .72), (TOP, (90, 64, 38), .03, .72),
        (EXTRA1, (8, 58, 32), .46, .70), (EXTRA1, (6, 40, 22), .46, .70),
        (EXTRA2, (250, 245, 238), .28, .72), (EXTRA2, (205, 198, 190), .28, .72), (EXTRA2, (160, 152, 146), .55, .72),
        (SHOES, (10, 9, 9), 0, .12), (SHOES, (26, 25, 25), 0, .12),
        (KEEP, (10, 9, 9), .3, 1), (KEEP, (120, 120, 120), .74, 1), (KEEP, (95, 92, 90), .74, 1), (KEEP, (240, 215, 140), .3, .48),
        (HAT, (246, 234, 162), .48, .66), (HAT, (225, 210, 140), .48, .66), (HAT, (240, 215, 140), .48, .66), (KEEP, (240, 215, 140), .66, .7),
        (KEEP, (248, 245, 240), .72, 1), (KEEP, (70, 84, 104), .7, .9)],
    # Influ: futerko, spódnica i szpilki. "Nakrycie" (HAT) to gumka do włosów, dodatek 1 - rajstopy, dodatek 2 - oprawki okularów na głowie.
    "influ": [
        (SKIN, (204, 141, 100), .20, 1), (SKIN, (190, 125, 86), .20, 1), (SKIN, (222, 165, 125), .20, 1), (SKIN, (172, 108, 74), .20, 1),
        (HAIR, (226, 201, 161), .66, 1), (HAIR, (205, 178, 136), .66, 1), (HAIR, (238, 216, 180), .66, 1),
        (TOP, (218, 96, 136), .325, .715), (TOP, (200, 80, 118), .325, .715), (TOP, (230, 118, 155), .325, .715),
        (BOTTOM, (247, 236, 225), .22, .46), (BOTTOM, (222, 210, 198), .22, .46),
        (SHOES, (187, 76, 109), 0, .14), (SHOES, (160, 60, 88), 0, .14),
        (HAT, (209, 97, 130), .82, 1), (HAT, (185, 78, 110), .82, 1),
        (EXTRA1, (50, 37, 30), .04, .34), (EXTRA1, (64, 48, 40), .04, .34),
        (EXTRA2, (250, 243, 235), .80, 1), (EXTRA2, (228, 220, 210), .80, 1),
        (KEEP, (198, 91, 113), .20, .325), (KEEP, (200, 88, 119), .66, .82), (KEEP, (170, 70, 95), .66, .82), (KEEP, (55, 38, 30), .34, 1), (KEEP, (30, 20, 15), .34, 1),
        (KEEP, (97, 129, 145), .66, .88), (KEEP, (120, 160, 185), .66, .88), (KEEP, (246, 239, 226), .66, .80), (KEEP, (248, 208, 150), .22, .74)],
    # Mafiozo: dodatek 1 to krawat i szelki, dodatek 2 - jasne wstawki dwukolorowych butów. Kapelusz jest osobną siatką
    # (scripts/traffic/fedora.gd): filc bierze kolor strefy HAT, wstążka - dodatku 1, na teksturze ich nie ma.
    "mafiozo": [
        (SKIN, (224, 163, 133), .22, 1), (SKIN, (205, 145, 116), .22, 1), (SKIN, (234, 184, 152), .22, 1), (SKIN, (185, 125, 98), .62, 1),
        (HAIR, (15, 15, 14), .693, 1), (HAIR, (40, 34, 30), .693, 1),
        (TOP, (15, 15, 15), .345, .693), (TOP, (30, 30, 29), .345, .693),
        (BOTTOM, (57, 57, 57), .045, .39), (BOTTOM, (80, 80, 81), .045, .39), (BOTTOM, (44, 44, 44), .045, .39), (BOTTOM, (105, 105, 106), .045, .34),
        (SHOES, (16, 16, 15), 0, .085), (SHOES, (28, 28, 27), 0, .085),
        (EXTRA1, (243, 231, 211), .345, .69), (EXTRA1, (205, 198, 184), .345, .69),
        (EXTRA2, (243, 231, 211), 0, .085), (EXTRA2, (200, 194, 180), 0, .085),
        (KEEP, (184, 183, 182), .30, .69), (KEEP, (120, 119, 118), .30, .69), (KEEP, (232, 186, 84), .2, .3), (KEEP, (92, 58, 20), .2, .3),
        (KEEP, (243, 240, 236), .74, .9), (KEEP, (128, 72, 42), .7, .8)],
    # Pimp: góra to koszula z mankietami, dół - cały garnitur w panterkę, buty to fioletowe podeszwy. Złoto i białe klapy zostają.
    "pimp": [
        (SKIN, (140, 92, 68), .22, 1), (SKIN, (160, 98, 76), .22, 1), (SKIN, (118, 74, 54), .22, 1), (SKIN, (136, 84, 64), .6, 1),
        (HAIR, (20, 18, 16), .60, 1), (HAIR, (36, 22, 14), .60, 1),
        (TOP, (92, 38, 98), .3, .70), (TOP, (70, 28, 76), .3, .70), (TOP, (110, 54, 116), .3, .70),
        (BOTTOM, (196, 158, 86), .05, .66), (BOTTOM, (182, 142, 80), .05, .66), (BOTTOM, (86, 46, 10), .05, .66), (BOTTOM, (150, 105, 60), .05, .66),
        (BOTTOM, (120, 74, 32), .05, .66),
        (SHOES, (92, 38, 98), 0, .07), (SHOES, (70, 28, 76), 0, .07), (SHOES, (110, 54, 116), 0, .07),
        (KEEP, (255, 246, 228), 0, .7), (KEEP, (255, 224, 184), .3, .7), (KEEP, (230, 205, 180), 0, .7), (KEEP, (240, 184, 70), .22, .7),
        (KEEP, (250, 235, 222), .74, .84), (KEEP, (30, 8, 2), .76, .83), (KEEP, (104, 38, 150), .25, .30), (KEEP, (70, 24, 104), .25, .30), (KEEP, (190, 130, 230), .25, .30)],
    # Dziadek: czapka to jarmułka, dodatek 1 to kamizelka, dodatek 2 - koszula. Okulary, pejsy i frędzle są osobnymi siatkami.
    "dziadek": [
        (SKIN, (250, 180, 158), .15, 1), (SKIN, (250, 158, 136), .6, .9), (SKIN, (228, 160, 142), .15, 1),
        (HAIR, (184, 184, 183), .5, 1), (HAIR, (160, 160, 160), .5, 1), (HAIR, (200, 200, 200), .5, .95),
        (TOP, (34, 35, 37), .24, .62), (TOP, (22, 22, 24), .24, .62), (TOP, (39, 40, 42), .24, .62),
        (BOTTOM, (54, 54, 55), .07, .30), (BOTTOM, (47, 47, 48), .07, .30), (BOTTOM, (40, 40, 41), .07, .24),
        (HAT, (27, 27, 30), .80, 1), (HAT, (17, 17, 20), .80, 1), (SHOES, (18, 18, 18), 0, .085), (SHOES, (30, 30, 30), 0, .085),
        (EXTRA1, (78, 78, 79), .29, .55), (EXTRA1, (66, 66, 67), .29, .55), (EXTRA2, (252, 252, 252), .31, .64), (EXTRA2, (225, 225, 225), .31, .60),
        (KEEP, (252, 252, 252), 0, .16), (KEEP, (225, 225, 225), 0, .16), (KEEP, (253, 252, 250), .74, .82), (KEEP, (98, 78, 48), .74, .82),
        (KEEP, (20, 18, 16), .74, .815)],
    # Diler: góra to bluza z kapturem, dodatek 1 - nerka z paskiem przez pierś. Zostają złoto, tatuaże, oczy i białe podeszwy.
    "diler": [
        (SKIN, (249, 192, 170), .20, 1), (SKIN, (235, 170, 148), .20, 1), (SKIN, (214, 150, 130), .20, 1), (SKIN, (190, 128, 110), .20, 1),
        (HAIR, (165, 140, 115), .64, .80), (HAIR, (140, 115, 92), .64, .80), (HAIR, (110, 88, 70), .64, .80),
        (TOP, (48, 52, 66), .27, 1), (TOP, (36, 39, 52), .27, 1), (TOP, (62, 67, 84), .27, 1),
        (BOTTOM, (76, 76, 78), .05, .37), (BOTTOM, (60, 60, 62), .05, .37), (BOTTOM, (95, 95, 97), .05, .37),
        (SHOES, (45, 45, 48), 0, .12), (SHOES, (30, 30, 32), 0, .12),
        (EXTRA1, (45, 46, 47), .33, .70), (EXTRA1, (34, 34, 34), .33, .70), (EXTRA1, (60, 60, 60), .33, .70),
        (KEEP, (250, 196, 84), 0, 1), (KEEP, (190, 135, 45), 0, 1), (KEEP, (118, 74, 16), 0, 1), (KEEP, (66, 50, 50), .25, .55),
        (KEEP, (230, 228, 224), 0, .10), (KEEP, (190, 188, 185), 0, .10)],
    # Żul: góra to płaszcz (plamy ciemnieją razem z nim), dodatek 1 - rękawiczki bez palców, dodatek 2 - podkoszulek. Buty nie do pary,
    # sznurek w pasie, łaty, czerwony nos i podbite oko zostają bez zmian.
    "zul": [
        (SKIN, (247, 169, 156), .18, 1), (SKIN, (241, 176, 161), .18, 1), (SKIN, (239, 174, 161), .5, 1), (SKIN, (248, 197, 181), .5, 1), (SKIN, (200, 141, 125), .18, 1),
        (HAIR, (111, 103, 96), .56, .82), (HAIR, (106, 97, 89), .56, .82), (HAIR, (90, 84, 78), .56, .82), (HAIR, (125, 117, 110), .56, .82),
        (TOP, (101, 99, 92), .16, .62), (TOP, (110, 108, 102), .16, .62), (TOP, (78, 72, 63), .16, .62), (TOP, (90, 87, 79), .16, .62),
        (BOTTOM, (49, 41, 35), .045, .24), (BOTTOM, (38, 31, 26), .045, .30), (BOTTOM, (60, 49, 40), .045, .24),
        (HAT, (117, 86, 74), .68, 1), (HAT, (106, 74, 63), .70, 1), (HAT, (128, 91, 79), .70, 1), (HAT, (92, 66, 56), .70, 1),
        (EXTRA1, (80, 55, 37), .23, .42), (EXTRA1, (62, 42, 27), .23, .42), (EXTRA2, (178, 157, 134), .43, .62), (EXTRA2, (158, 138, 115), .43, .62),
        (KEEP, (31, 32, 32), 0, .10), (KEEP, (48, 47, 46), 0, .10), (KEEP, (73, 50, 36), 0, .10), (KEEP, (237, 164, 151), 0, .06),
        (KEEP, (195, 171, 143), .20, .43), (KEEP, (225, 205, 175), .20, .43), (KEEP, (130, 112, 62), .22, .36), (KEEP, (33, 24, 18), .42, .48),
        (KEEP, (121, 118, 98), .84, 1), (KEEP, (246, 100, 95), .66, .80), (KEEP, (242, 238, 236), .70, .82), (KEEP, (20, 18, 16), .70, .82),
        (KEEP, (162, 124, 130), .70, .82)],
    # Robotnik: góra to koszulka, dodatek 1 - kamizelka odblaskowa (taśmy i lamówka bez zmian). Brwi idą za włosami. Pasek zostaje.
    "robotnik": [
        (SKIN, (228, 150, 130), .30, 1), (SKIN, (205, 125, 112), .30, 1), (SKIN, (235, 175, 150), .30, 1), (SKIN, (190, 140, 112), .60, .84), (SKIN, (170, 100, 88), .30, 1),
        (HAIR, (168, 84, 36), .665, .93), (HAIR, (140, 62, 24), .665, .93), (HAIR, (110, 48, 20), .665, .93), (HAIR, (190, 100, 48), .665, .93),
        (TOP, (70, 84, 102), .33, .68), (TOP, (52, 64, 80), .33, .68), (TOP, (86, 98, 112), .33, .68), (TOP, (74, 82, 80), .33, .68), (TOP, (88, 90, 82), .33, .68), (TOP, (64, 72, 70), .33, .68),
        (BOTTOM, (60, 58, 53), .05, .325), (BOTTOM, (44, 42, 38), .05, .325), (BOTTOM, (80, 76, 66), .05, .325), (BOTTOM, (72, 58, 46), .09, .31),
        (HAT, (240, 236, 232), .78, 1), (HAT, (205, 200, 195), .80, 1), (HAT, (170, 165, 160), .83, 1),
        (SHOES, (112, 86, 50), 0, .125), (SHOES, (84, 62, 36), 0, .125), (SHOES, (135, 106, 66), 0, .125), (SHOES, (60, 44, 26), 0, .10),
        (EXTRA1, (216, 116, 56), .32, .66), (EXTRA1, (190, 96, 44), .32, .66), (EXTRA1, (232, 140, 78), .32, .66), (EXTRA1, (150, 84, 50), .32, .66),
        (KEEP, (165, 167, 170), .05, .66), (KEEP, (200, 200, 200), .05, .66), (KEEP, (130, 130, 130), .05, .66), (KEEP, (50, 42, 42), .33, .66), (KEEP, (66, 54, 52), .34, .66),
        (KEEP, (84, 48, 36), .30, .36), (KEEP, (60, 34, 26), .30, .36), (KEEP, (30, 20, 16), .74, .84)],
    # Brygadzista: góra to koszula, dodatek 1 - kamizelka odblaskowa (taśmy i lamówka bez zmian). Wąs i brwi idą za włosami, zarost za skórą.
    "brygadzista": [
        (SKIN, (219, 147, 124), .10, 1), (SKIN, (199, 115, 96), .10, 1), (SKIN, (234, 176, 149), .10, 1), (SKIN, (172, 125, 103), .60, .90), (SKIN, (167, 135, 109), .59, .76), (SKIN, (150, 118, 94), .59, .70),
        (HAIR, (113, 103, 94), .66, .88), (HAIR, (94, 82, 72), .66, .88), (HAIR, (67, 60, 54), .66, .86), (HAIR, (90, 73, 62), .77, .88), (HAIR, (130, 118, 108), .66, .88),
        (TOP, (184, 163, 132), .28, .67), (TOP, (173, 156, 122), .28, .67), (TOP, (209, 189, 152), .28, .67), (TOP, (150, 132, 104), .28, .58), (TOP, (128, 112, 84), .28, .58),
        (BOTTOM, (23, 31, 38), .05, .34), (BOTTOM, (30, 33, 38), .05, .34), (BOTTOM, (40, 41, 43), .05, .34), (BOTTOM, (56, 52, 46), .09, .33), (BOTTOM, (78, 70, 58), .15, .31),
        (HAT, (17, 39, 62), .76, 1), (HAT, (30, 48, 70), .76, 1), (HAT, (48, 64, 84), .78, 1), (HAT, (12, 28, 46), .76, 1),
        (SHOES, (71, 52, 33), 0, .115), (SHOES, (86, 64, 42), 0, .115), (SHOES, (55, 39, 26), 0, .115), (SHOES, (42, 32, 24), 0, .08),
        (EXTRA1, (174, 186, 73), .28, .68), (EXTRA1, (179, 183, 109), .28, .68), (EXTRA1, (143, 148, 62), .28, .68), (EXTRA1, (110, 114, 52), .28, .68), (EXTRA1, (205, 210, 130), .28, .70),
        (KEEP, (148, 142, 128), .05, .68), (KEEP, (128, 124, 112), .05, .68), (KEEP, (168, 163, 150), .05, .68), (KEEP, (51, 48, 21), .28, .70), (KEEP, (40, 37, 18), .28, .70), (KEEP, (72, 68, 42), .28, .66),
        (KEEP, (52, 35, 25), .28, .34), (KEEP, (70, 46, 32), .28, .34), (KEEP, (157, 139, 121), .28, .33), (KEEP, (226, 214, 204), .28, .68), (KEEP, (20, 10, 8), .74, .82)],
    # Moherowa: góra to płaszcz, czapka - beret, buty z kożuszkiem bez zmian (tak jak kołnierz, perły, guziki, broszka i pieprzyk).
    "moherowa": [
        (SKIN, (242, 185, 155), .22, 1), (SKIN, (240, 160, 135), .60, .90), (SKIN, (215, 150, 125), .22, 1), (SKIN, (250, 205, 180), .22, 1),
        (HAIR, (158, 150, 155), .62, .95), (HAIR, (135, 128, 135), .62, .95), (HAIR, (180, 173, 178), .62, .95), (HAIR, (110, 104, 112), .70, .92),
        (TOP, (40, 82, 64), .17, .68), (TOP, (28, 62, 48), .17, .68), (TOP, (55, 100, 80), .17, .68), (TOP, (18, 42, 32), .17, .68),
        (BOTTOM, (136, 113, 97), .08, .24), (BOTTOM, (110, 90, 77), .08, .24), (BOTTOM, (160, 135, 118), .08, .24),
        (HAT, (154, 56, 79), .78, 1), (HAT, (120, 42, 60), .78, 1), (HAT, (195, 84, 110), .78, 1), (HAT, (95, 32, 48), .78, 1),
        (SHOES, (78, 50, 36), 0, .10), (SHOES, (60, 38, 28), 0, .10), (SHOES, (48, 34, 26), 0, .10),
        (KEEP, (214, 200, 178), .04, .16), (KEEP, (185, 170, 148), .04, .16), (KEEP, (236, 222, 205), .55, .80), (KEEP, (205, 192, 175), .55, .74),
        (KEEP, (70, 42, 32), .24, .68), (KEEP, (50, 30, 22), .24, .68), (KEEP, (210, 172, 105), .45, .60), (KEEP, (176, 62, 88), .66, .74), (KEEP, (66, 36, 26), .60, .74),
        (KEEP, (240, 232, 225), .74, .84), (KEEP, (60, 60, 62), .74, .81), (KEEP, (20, 18, 18), .74, .84)],
    # Profesor: góra to sweter, dodatek 1 - krawat, dodatek 2 - koszula (kołnierzyk, gors i mankiety), "nakrycie" (HAT) - oprawki okularów.
    # Brwi idą za włosami. Zegarek z paskiem zostaje.
    "profesor": [
        (SKIN, (225, 169, 146), .08, 1), (SKIN, (226, 161, 140), .30, 1), (SKIN, (222, 175, 154), .30, 1), (SKIN, (200, 130, 112), .30, 1), (SKIN, (165, 105, 90), .66, .76),
        (HAIR, (138, 136, 133), .66, 1), (HAIR, (160, 156, 152), .66, 1), (HAIR, (115, 112, 110), .66, 1), (HAIR, (168, 148, 138), .84, 1),
        (TOP, (23, 43, 68), .28, .70), (TOP, (14, 30, 52), .28, .70), (TOP, (36, 58, 86), .28, .70),
        (BOTTOM, (157, 142, 119), .03, .40), (BOTTOM, (130, 116, 96), .03, .40), (BOTTOM, (175, 160, 138), .03, .40),
        (HAT, (75, 38, 19), .74, .88), (HAT, (56, 26, 12), .74, .88), (HAT, (100, 54, 30), .74, .88),
        (SHOES, (77, 41, 22), 0, .10), (SHOES, (49, 32, 20), 0, .10), (SHOES, (98, 58, 34), 0, .10),
        (EXTRA1, (89, 33, 46), .42, .68), (EXTRA1, (70, 24, 36), .42, .68), (EXTRA1, (112, 48, 62), .42, .68),
        (EXTRA2, (174, 192, 210), .28, .70), (EXTRA2, (150, 168, 188), .28, .70), (EXTRA2, (200, 212, 224), .28, .70),
        (KEEP, (73, 42, 26), .30, .42), (KEEP, (224, 180, 84), .30, .42), (KEEP, (232, 224, 206), .30, .42), (KEEP, (50, 28, 18), .30, .42),
        (KEEP, (236, 228, 222), .76, .86), (KEEP, (22, 11, 4), .76, .86), (KEEP, (110, 90, 76), .78, .86)],
    # Listonosz: mundur, czapka i torba są służbowe, więc wszyscy mają takie same - zmienia się tylko skóra i włosy (z brwiami i bakami).
    "listonosz": [
        (SKIN, (232, 171, 145), .25, .86), (SKIN, (222, 160, 134), .25, .86), (SKIN, (244, 204, 184), .25, .86), (SKIN, (200, 130, 112), .25, .86), (SKIN, (165, 105, 90), .60, .86),
        (HAIR, (66, 47, 37), .68, .88), (HAIR, (48, 32, 25), .68, .88), (HAIR, (84, 60, 47), .68, .88),
        (KEEP, (25, 48, 73), 0, 1), (KEEP, (168, 46, 42), 0, 1), (KEEP, (110, 40, 44), 0, 1), (KEEP, (22, 24, 25), 0, 1), (KEEP, (247, 241, 233), 0, 1), (KEEP, (219, 176, 119), 0, 1),
        (KEEP, (122, 74, 40), .25, .68), (KEEP, (76, 46, 25), .25, .68), (KEEP, (210, 205, 198), .74, .84), (KEEP, (70, 76, 66), .74, .84)],
    # Gliniarz: mundur jest jeden (koszula i spodnie są strefami po to, żeby czapka miała kolor koszuli), zmienia się skóra i włosy z wąsami.
    "gliniarz": [
        (SKIN, (168, 108, 85), .25, .97), (SKIN, (155, 97, 76), .25, .97), (SKIN, (182, 122, 98), .25, .97), (SKIN, (140, 84, 66), .25, .97), (SKIN, (190, 110, 92), .70, .85), (SKIN, (120, 72, 56), .62, .90),
        (HAIR, (42, 38, 32), .66, 1), (HAIR, (30, 26, 22), .66, 1),
        (TOP, (27, 30, 39), .34, .70), (TOP, (20, 22, 30), .34, .70), (TOP, (36, 40, 52), .34, .70),
        (BOTTOM, (52, 53, 52), .03, .38), (BOTTOM, (40, 41, 40), .05, .38), (BOTTOM, (64, 66, 65), .05, .38),
        (SHOES, (25, 26, 22), 0, .09),
        (KEEP, (24, 24, 21), .30, .66), (KEEP, (16, 16, 15), .30, .66), (KEEP, (205, 205, 205), .30, .42), (KEEP, (150, 150, 150), .30, .42), (KEEP, (214, 168, 74), 0, .66), (KEEP, (140, 98, 38), 0, .66),
        (KEEP, (244, 212, 132), 0, .66), (KEEP, (34, 42, 72), .34, .66), (KEEP, (150, 44, 40), .50, .66), (KEEP, (225, 218, 210), .76, .87), (KEEP, (60, 36, 26), .79, .85)],
}

# Twarz: źrenice, oprawki okularów i brwi pod czapką mają kolor włosów albo czapki, ale zostają bez zmian.
# (od wysokości, do wysokości [ułamek wzrostu], najdalej w bok, od jakiego przodu [m])
FACE = {
    "grubas": [(.80, .843, .13, .15)],
    "nerd": [(.76, .853, .17, .12)],
    "czarnababa": [(.73, .766, .14, .17)],
    "czarnygruby": [(.80, .882, .30, .04), (.80, .892, .15, .14)],
    "meksykanin": [(.74, .780, .12, .16)],
    "chinczyk": [(.78, .833, .12, .13)],
    "wazniak": [(.785, .832, .16, .10)],
    "influ": [(.685, .862, .165, .06), (.645, .72, .085, .10)],
    "mafiozo": [(.775, .846, .19, .10)],
    "pimp": [(.770, .825, .17, .08)],
    "dziadek": [(.752, .806, .19, .12)],
    "zul": [(.72, .768, .17, .08)],
    "robotnik": [(.765, .826, .17, .10)],
    "brygadzista": [(.765, .804, .16, .10)],
    "moherowa": [(.750, .806, .17, .10)],
    "listonosz": [(.755, .806, .15, .08)],
    "gliniarz": [(.795, .838, .165, .10)],
}

# Tkaniny z kilku kolorów, które przechodzą jeden w drugi.
SOFT = {"czarnygruby": [TOP, EXTRA1, EXTRA2, HAIR], "nerd": [TOP, EXTRA1], "czarnababa": [HAT, EXTRA1]}
VIVID = {"robotnik": (202, 116, 67), "brygadzista": (176, 187, 76)}  # kamizelki


def lab(rgb):
    c = np.asarray(rgb, np.float32) / 255.0
    c = np.where(c > 0.04045, ((c + 0.055) / 1.055) ** 2.4, c / 12.92)
    xyz = c @ np.array([[0.4124, 0.2126, 0.0193], [0.3576, 0.7152, 0.1192], [0.1805, 0.0722, 0.9505]], np.float32)
    f = np.cbrt(xyz / np.array([0.9505, 1.0, 1.089], np.float32))
    return np.stack([116 * f[..., 1] - 16, 500 * (f[..., 0] - f[..., 1]), 200 * (f[..., 1] - f[..., 2])], -1)


def zones(name):
    gltf, blob = read_glb(os.path.join(ROOT, name, name + ".glb"))
    prim = gltf["meshes"][0]["primitives"][0]
    get = lambda i: accessor(gltf, blob, i)  # noqa: E731
    pos = get(prim["attributes"]["POSITION"]).astype(np.float64)
    pos, face = bake(get(prim["attributes"]["TEXCOORD_0"]).astype(np.float64), get(prim["indices"]).reshape(-1, 3), pos, WORK)
    used = face >= 0
    tex = Image.open(os.path.join(ROOT, name, name + "_Image_0.png")).convert("RGB")
    if tex.width != WORK:
        tex = tex.resize((WORK, WORK), Image.BOX)
    tex = np.asarray(tex)
    y = pos[..., 1]
    height = (y - y[used].min()) / (y[used].max() - y[used].min())
    paint = lab(tex) * np.array([0.6, 1.0, 1.0], np.float32)  # cienie mniej ważne niż barwa
    best = np.full(used.shape, np.inf, np.float32)
    zone = np.full(used.shape, KEEP, np.uint8)
    behind = pos[..., 2] < np.median(pos[..., 2][used & (height > 0.9)])
    for z, ref, lo, hi, *back in ZONES[name]:
        d = ((paint - lab(ref) * np.array([0.6, 1.0, 1.0], np.float32)) ** 2).sum(-1)
        hit = used & (d < best) & (height >= lo) & (height <= hi)
        if back:
            hit &= behind
        best[hit] = d[hit]
        zone[hit] = z
    # Pojedyncze piksele idą za otoczeniem.
    votes = np.stack([uniform_filter((used & (zone == i)).astype(np.float32), 5) for i in range(9)])
    zone = np.where(used, votes.argmax(0), KEEP).astype(np.uint8)
    for lo, hi, side, front in FACE.get(name, []):
        eyes = (height > lo) & (height < hi) & (np.abs(pos[..., 0]) < side) & (pos[..., 2] > front)
        zone[eyes & np.isin(zone, (HAIR, HAT, TOP, EXTRA2) if name == "influ" else (HAIR, HAT))] = KEEP
    if name == "profesor":      # brązowe tęczówki (oprawki są bliżej przodu, więc się nie łapią)
        for x in (-.078, .078):
            zone[(np.hypot(pos[..., 0] - x, pos[..., 1] - 1.392) < .047) & (np.abs(pos[..., 2] - .10) < .09) & np.isin(zone, (HAIR, HAT, SHOES))] = KEEP
    if name == "diler":
        hooded(zone, used, face, height, pos)
    if name == "zul":
        zone[(zone == HAIR) & (height < .645) & (pos[..., 2] < np.where(height > .618, -.03, .04))] = TOP  # kołnierz z tyłu ma kolor brody
        zone[(zone == EXTRA1) & (np.abs(pos[..., 0]) < .30)] = KEEP  # guzik i brud na łacie
    if name == "robotnik":
        vest(tex, zone, used, height, pos)
    if name == "brygadzista":
        belly_vest(tex, zone, used, height, pos)
    if name == "gliniarz":
        uniform(tex, zone, used, pos)
    near = distance_transform_edt(~used, return_distances=False, return_indices=True)
    zone = zone[near[0], near[1]]
    if name == "wazniak":
        zone[(zone == TOP) & trousers(pos, get(prim["attributes"]["POSITION"]).astype(np.float64), get(prim["indices"]).reshape(-1, 3))[near[0], near[1]]] = BOTTOM
        for (x, y, half), what in ((DIAL, KEEP), (LINK, KEEP), (GOLD, KEEP), (WHITE, EXTRA2)):
            zone[y - half:y + half, x - half:x + half] = what
    return tex, zone, used, height


def hooded(zone, used, face, height, pos):
    """Diler: brwi, powieki i źrenice mają kolor bluzy - zostają bez zmian, jeśli leżą na trójkącie twarzy (kaptur wisi tuż przed nią).
    Ciemne zagięcia bluzy mają kolor nerki, ale są cienkie - idą za bluzą."""
    near = used & (height > .76) & (height < .85) & (np.abs(pos[..., 0]) < .18) & (pos[..., 2] > .09)
    n = int(face.max()) + 1
    skin = np.bincount(face[near & np.isin(zone, (SKIN, KEEP))], minlength=n)
    every = np.bincount(face[used], minlength=n)
    zone[near & (skin[face] > .08 * every[face]) & np.isin(zone, (TOP, HAIR, EXTRA1))] = KEEP
    bag = (zone == EXTRA1) & used
    core = binary_opening(bag, np.ones((19, 19), bool))
    zone[bag & ~binary_dilation(core, np.ones((25, 25), bool))] = TOP


def vest(tex, zone, used, height, pos):
    """Robotnik: jasne obwódki taśm mają kolor skóry, ale są cienkie - idą za kamizelką. Brud na taśmach i lamówka mają kolor koszulki,
    ale to małe plamki - zostają bez zmian."""
    thin = (zone == SKIN) & used & (height > .375) & (height < .63) & (np.abs(pos[..., 0]) < .26)
    zone[thin & ~binary_dilation(binary_opening(thin, np.ones((15, 15), bool)), np.ones((9, 9), bool))] = EXTRA1
    shirt = (zone == TOP) & used
    zone[shirt & ~binary_dilation(binary_opening(shirt, np.ones((41, 41), bool)), np.ones((45, 45), bool))] = KEEP
    spots, n = label((zone == EXTRA1) & used & (height > .6))      # opalona szyja tuż nad kołnierzem jest prawie pomarańczowa
    for i in range(1, n + 1):
        spot = spots == i
        if spot.sum() < 1000 and tex[spot][:, 2].mean() > .5 * tex[spot][:, 0].mean():
            zone[spot] = SKIN


def belly_vest(tex, zone, used, height, pos):
    """Brygadzista: żółtawe obwódki taśm (kolor koszuli) idą za kamizelką, brud na taśmach zostaje bez zmian, a białka oczu są różowawe."""
    c = tex.astype(np.float32)
    x = np.abs(pos[..., 0])
    body = used & (height > .28) & (height < .68)
    lime = (c[..., 1] >= c[..., 0] - 8) & (c[..., 1] - c[..., 2] > 38)
    for size in (41, 81, 81):
        share = uniform_filter((used & np.isin(zone, (KEEP, EXTRA1))).astype(np.float32), size) / np.maximum(uniform_filter(used.astype(np.float32), size), .01)
        lost = body & np.isin(zone, (TOP, SKIN)) & (share > .6) & ~((x < .15) & (height > .58) & (pos[..., 2] > 0))
        zone[lost] = np.where(lime, EXTRA1, KEEP)[lost]
    zone[body & (zone == KEEP) & lime & (c[..., 0] > 120)] = EXTRA1
    top, low = c.max(-1), c.min(-1)
    zone[used & (height > .765) & (height < .802) & (x > .045) & (x < .155) & (pos[..., 2] > .1) & (top > 125) & ((top - low) < .28 * top)] = KEEP


def uniform(tex, zone, used, pos):
    """Gliniarz: cienie i resztki po starej naszywce są czarne jak krawat, ale leżą na koszuli - idą za nią (odznaka i naszywka mają na teksturze
    własne miejsce i zostają). Tak samo zabrudzone brzegi rękawów."""
    c, x, y = tex.astype(np.float32), np.abs(pos[..., 0]), pos[..., 1]
    own = np.zeros(used.shape, bool)
    for cx, cy, half in ((1125, 52, 49), (1228, 52, 49)):
        own[cy - half:cy + half, cx - half:cx + half] = True
    red = c[..., 0] - c[..., 2]
    body = used & ~own & (y > .76) & (y < 1.24) & ((x > .125) | (pos[..., 2] < 0)) & (x < .46)
    zone[body & (zone != SKIN) & (zone != HAIR) & (red < 24)] = TOP
    rim = body & (x > .26) & (y < 1.02) & (c.max(-1) < 92) & (zone != TOP)
    zone[rim & binary_dilation(body & (zone == TOP), iterations=14)] = TOP
    zone[(x > .5) & np.isin(zone, (TOP, BOTTOM))] = KEEP              # tarcza zegarka jest granatowa


def trousers(at, pos, tri):
    """Ważniak i Janusz: co jest niżej niż dolny brzeg marynarki (jej spód patrzy w dół), to spodnie."""
    top = pos[:, 1].max()
    mid = pos[tri].mean(1)
    n = np.cross(pos[tri[:, 1]] - pos[tri[:, 0]], pos[tri[:, 2]] - pos[tri[:, 0]])
    down = (n[:, 1] < -0.6 * np.linalg.norm(n, axis=1)) & (mid[:, 1] > .222 * top) & (mid[:, 1] < .30 * top) & (np.abs(mid[:, 0]) < .40)
    ang = np.arctan2(mid[down, 0], mid[down, 2])
    steps = np.linspace(-np.pi, np.pi, 73)
    hem = np.array([np.percentile(mid[down, 1][np.abs((ang - a + np.pi) % (2 * np.pi) - np.pi) < .16], 60) for a in steps])
    return (at[..., 1] < np.interp(np.arctan2(at[..., 0], at[..., 2]), steps, hem) - .002 * top) & (np.abs(at[..., 0]) < .42)


def soften(tex, zone, masks, used, group):
    """Granica dwóch pasów tkaniny: piksel to mieszanka obu kolorów, więc maski dzielą się w tej samej proporcji
    (ostry podział zostawiałby po przefarbowaniu cienką linię starego koloru)."""
    votes = np.stack([uniform_filter((used & (zone == i)).astype(np.float32), 13) for i in group])
    order = votes.argsort(0)
    one, two = order[-1], order[-2]
    edge = used & (np.isin(zone, group) | (zone == KEEP)) & (np.take_along_axis(votes, order[-2:-1], 0)[0] > 0.12)
    base = np.array([np.median(tex[used & (zone == i)], 0) for i in group], np.float32)
    a, b = base[one[edge]], base[two[edge]]
    t = np.clip(((tex[edge] - a) * (b - a)).sum(-1) / np.maximum(((b - a) ** 2).sum(-1), 1), 0, 1)
    ys, xs = np.nonzero(edge)
    index = np.array(group)
    masks[ys, xs] = 0
    masks[ys, xs, index[one[edge]]] = 1 - t
    masks[ys, xs, index[two[edge]]] = t


def vivid(tex, rgb):
    """Ile w pikselu jaskrawej tkaniny: nasycenie w kierunku jej barwy, liczone bez względu na cień."""
    c, want = tex.astype(np.float32), np.array(rgb, np.float32)
    hue = want / want.max()
    k = ((c - c.min(-1, keepdims=True)) * (hue - hue.min())).sum(-1) / np.maximum(c.max(-1), 1)
    return np.clip((k / ((hue - hue.min()) ** 2).sum() - 0.22) / 0.38, 0, 1)


def check(tex, zone):
    """Koszula taryfiarza w kratę: maska = ile w pikselu ciemnego koloru kraty."""
    light, dark = np.array([222, 212, 188.0]), np.array([46, 108, 111.0])
    t = ((light - tex) @ (light - dark)) / ((light - dark) @ (light - dark))
    return np.clip(t, 0, 1.15) / 1.15


def main():
    args = [a for a in sys.argv[1:]]
    out = ""
    if "--podglad" in args:
        i = args.index("--podglad")
        out = args[i + 1]
        del args[i:i + 2]
    os.makedirs(os.path.join(ROOT, "looks"), exist_ok=True)
    for name in args or ZONES:
        tex, zone, used, height = zones(name)
        masks = np.stack([(zone == i).astype(np.float32) for i in range(8)], -1)
        if name == "meksykanin":
            # Siwy wąs i bokobrody: piksel na brzegu to pół włosa, pół skóry - bez tego robiła się biała obwódka.
            soften(tex, np.where(zone == KEEP, 9, zone), masks, used, [HAIR, SKIN])
            # Krata to wszystko na tułowiu, co nie jest skórą, paskiem, zegarkiem ani podkoszulkiem pod szyją.
            shirt = shirt_area(tex, zone, height)
            masks[..., TOP] = shirt * check(tex, zone)
            masks[..., [i for i in range(8) if i != TOP]] *= 1 - shirt[..., None]
        if name in SOFT:
            soften(tex, zone, masks, used, SOFT[name])
        if name in VIVID:
            # Kamizelka odblaskowa: im mniej w pikselu jaskrawego koloru (brzeg szarego paska, brud), tym mniej go przefarbowujemy -
            # inaczej wokół pasków robiła się różowa albo zielona obwódka.
            share = vivid(tex, VIVID[name])
            near = used & (zone == KEEP) & binary_dilation(zone == EXTRA1, iterations=5)
            masks[..., EXTRA1] = np.where(near, share, masks[..., EXTRA1] * share)
        full = masks.reshape(SIZE, WORK // SIZE, SIZE, WORK // SIZE, 8).mean((1, 3))
        for part, k in (("a", 0), ("b", 4)):
            img = Image.fromarray((full[..., k:k + 4] * 255 + 0.5).astype(np.uint8), "RGBA")
            img.save(os.path.join(ROOT, "looks", "%s_%s.png" % (name, part)), optimize=True)
        base = []
        for i in range(8):
            sel = used & (masks[..., i] > 0.9)
            base.append(np.median(tex[sel], 0).astype(int).tolist() if sel.sum() > 200 else None)
        print(name, [("%02x%02x%02x" % tuple(b)) if b else "" for b in base], (used & (zone == KEEP)).sum() * 100 // used.sum(), "% bez zmian")
        if out:
            show = np.array([[230, 150, 120], [60, 200, 60], [230, 40, 40], [40, 80, 230], [240, 220, 40], [160, 60, 220],
                             [40, 220, 220], [250, 130, 20], [30, 30, 30]], np.uint8)[zone]
            show[~used] = 90
            both = np.concatenate([tex, show], 1)
            Image.fromarray(both).resize((1500, 750), Image.LANCZOS).save(os.path.join(out, name + "_strefy.png"))


def shirt_area(tex, zone, height):
    c = tex.astype(np.float32)
    teal = c[..., 1] - c[..., 0]
    cream = (c.min(-1) > 125) & (c[..., 0] - c[..., 2] < 62) & (height < 0.70)
    # Ciemne pola kraty tuż nad paskiem mają odcień podobny do spodni, ale dużo więcej zieleni.
    plaid = (zone != BOTTOM) | (teal > 32) & (height > 0.335)
    area = (height > 0.33) & (height < 0.72) & ((teal > 6) | cream) & plaid
    return (uniform_filter(area.astype(np.float32), 7) > 0.5).astype(np.float32)


if __name__ == "__main__":
    main()
