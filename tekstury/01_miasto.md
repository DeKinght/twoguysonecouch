# Tekstury do wygenerowania w Gemini (64 sztuk)

Każdy prompt działa sam - skopiuj cały blok do Gemini. Jeden prompt = jeden obraz.

**Jak to robić**

- Najwygodniej: uruchom `tools/textures/gemini.bat` - sam kopiuje prompty do schowka i układa pobrane obrazy.
- Ręcznie: zapisuj pliki pod podaną nazwą do `nowe_assety/gemini/` i daj znać - pocięcie, skalowanie, wycięcie tła i podpięcie w grze jest po mojej stronie.
- Ustaw podane proporcje (jeśli Gemini daje wybór) i największą dostępną rozdzielczość, najlepiej 2K; wystarczy 1K.
- Tekstury "seamless" z Gemini często nie łączą się idealnie. Nie poprawiaj ich - szwy usunę sam. Odrzuć tylko obraz z perspektywą, cieniem z jednej strony albo dużą plamą.
- Przy reklamach sprawdź pisownię. Jeśli jest błąd, poproś: `Fix the spelling, keep everything else the same.`
- Dla spójności rób całą grupę w jednej rozmowie i od drugiego obrazu dopisuj: `Same art style as the previous image.`
- Nie trzeba robić wszystkiego. **Kolejność: A, B, E, C, F**, potem reszta. Każda grupa działa niezależnie.

| Grupa | Ile | Po co |
|---|---|---|
| A. Ściany i dachy | 9 | Największy skok jakości: to powierzchnie wszystkich ok. 800 budynków. Prawie białe, bo kolor każdemu budynkowi losuje gra. |
| B. Ulice i ziemia | 6 | To, na co gracz patrzy przez cały czas jazdy. |
| C. Drzewa i krzewy | 7 | Zastąpi szum w koronach. Tekstura korony ma być szczelna, a gałązki na jednolitym różowym tle, które sam wytnę. |
| D. Drewno, metal, pudła | 3 | Ławki, płoty, kontenery, skrzynie i palety. |
| E. Wnętrza za szybami | 8 | Witryny mają dziś półki z kolorowych klocków. To drugi największy zysk w śródmieściu. |
| F. Billboardy (21:9) | 10 | Niepotrzebne: billboardy i plakaty (G) są już zrobione z postaci z gry (`tools/textures/billboards.py`). |
| G. Plakaty (2:3) | 8 | Słupy ogłoszeniowe, wiaty przystankowe i mury. |
| H. Szyldy sklepów | 8 | Dziś sam tekst na kolorowym pasku. Na próbę osiem; jeśli się spodobają, dopiszę pozostałe szesnaście. |
| I. Detale ulicy | 5 | Małe obrazki na konkretne modele. |

## A. Ściany i dachy

### 1. `sciana_tynk.png` - tynk domów i kamienic (1:1)

```text
Seamless tileable texture, square 1:1 image, rough painted plaster wall of an old house, subtle trowel marks, a few hairline cracks. Colour: very light neutral grey, almost white, no colour tint. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 2. `sciana_cegla.png` - cegła (1:1)

```text
Seamless tileable texture, square 1:1 image, running bond brick wall, about 8 bricks wide and 22 rows high, slightly uneven bricks with chipped corners, recessed mortar joints. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 3. `sciana_deski.png` - siding domków (1:1)

```text
Seamless tileable texture, square 1:1 image, horizontal wooden clapboard siding, about 10 boards high, soft shadow line under each board, faint wood grain, slightly peeling paint. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 4. `sciana_kamien.png` - cokoły i kamienice (1:1)

```text
Seamless tileable texture, square 1:1 image, wall of large rectangular cut stone blocks, about 4 blocks wide and 6 rows high, bevelled edges, lightly weathered. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 5. `sciana_beton.png` - bloki, parking, mury (1:1)

```text
Seamless tileable texture, square 1:1 image, cast concrete wall with faint formwork lines, tiny air holes and very soft water streaks. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 6. `sciana_blacha.png` - hale i zakłady (1:1)

```text
Seamless tileable texture, square 1:1 image, vertical trapezoidal corrugated metal sheet, about 8 ribs across, a few screws, light scratches. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 7. `dach_dachowka.png` - dachy domów (1:1)

```text
Seamless tileable texture, square 1:1 image, clay roof tiles in regular overlapping rows, about 8 tiles wide and 8 rows high, rounded lower edges, slight tone variation between tiles. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 8. `dach_gont.png` - dachy mansard (1:1)

```text
Seamless tileable texture, square 1:1 image, asphalt roof shingles in staggered rows, about 8 wide and 10 rows high, grainy surface. Colour: very light neutral grey, almost white, no colour tint (the colour is added later in the game), so only the shading, joints and wear are visible. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 9. `dach_papa.png` - dachy płaskie (1:1)

```text
Seamless tileable texture, square 1:1 image, flat roof covered with bitumen felt and fine gravel, two faint overlapping seams. Colour: dark warm grey. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```


## B. Ulice i ziemia

### 10. `asfalt.png` - jezdnie (1:1)

```text
Seamless tileable texture, square 1:1 image, worn city asphalt, fine aggregate, a few thin sealed cracks and barely visible patches. Colour: dark neutral grey. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 11. `chodnik.png` - chodniki (1:1)

```text
Seamless tileable texture, square 1:1 image, city sidewalk made of square concrete slabs, exactly 4 by 4 slabs, thin joints with a little dirt, a few chewing gum spots. Colour: light warm grey. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 12. `kostka.png` - place i podjazdy (1:1)

```text
Seamless tileable texture, square 1:1 image, interlocking rectangular paving bricks in herringbone pattern, sand in the joints. Colour: muted reddish brown and grey. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 13. `trawnik.png` - parki i ogrody (1:1)

```text
Seamless tileable texture, square 1:1 image, short mown lawn seen from directly above, small clumps of grass blades, a few clover leaves. Colour: fresh medium green with small variation. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 14. `zwir_ziemia.png` - alejki, plac zabaw (1:1)

```text
Seamless tileable texture, square 1:1 image, packed light gravel path seen from directly above, small rounded pebbles in sandy soil. Colour: warm beige. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 15. `ziemia_grzadka.png` - grządki, donice (1:1)

```text
Seamless tileable texture, square 1:1 image, dark loose garden soil seen from directly above, small clods and tiny roots. Colour: dark brown. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```


## C. Drzewa i krzewy

### 16. `liscie_korona.png` - korony drzew i krzewy (1:1)

```text
Seamless tileable texture, square 1:1 image, dense tree foliage completely filled with overlapping broad leaves in several layers, darker gaps between the leaves. Colour: neutral light grey-green, low saturation (the exact green is added later in the game). Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 17. `liscie_igly.png` - świerki i sosny (1:1)

```text
Seamless tileable texture, square 1:1 image, dense spruce branches completely filled with short needles, layered twigs. Colour: neutral grey-green, low saturation. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 18. `liscie_zywoplot.png` - żywopłoty (1:1)

```text
Seamless tileable texture, square 1:1 image, trimmed boxwood hedge surface, very small dense leaves. Colour: neutral grey-green, low saturation. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 19. `kora.png` - pnie (1:1)

```text
Seamless tileable texture, square 1:1 image, tree bark with deep vertical furrows. Colour: medium neutral greyish brown. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 20. `kora_brzoza.png` - brzozy (1:1)

```text
Seamless tileable texture, square 1:1 image, white birch bark with short dark horizontal marks and a few peeling curls. Colour: off-white with charcoal marks. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 21. `galazki_liscie.png` - listki na obrysie koron (1:1)

```text
A sheet of 4 separate leafy twigs in a 2 by 2 grid, each twig fan-shaped with 8 to 12 broad green leaves, each one different, stem at the bottom. Stylized hand-painted video game look. Everything lies flat, seen exactly from the front, evenly lit, not touching the image borders. Background: one completely uniform pure magenta (#FF00FF) with no shadow, no gradient and no glow. No magenta or pink anywhere on the objects. No text.
```

### 22. `kepki_traw_kwiaty.png` - trawy i łąki (1:1)

```text
A sheet of 4 separate plants in a 2 by 2 grid, each growing upward from the bottom of its cell: a tuft of tall grass, a clump of white daisies, a clump of yellow dandelions, a clump of red poppies. Stylized hand-painted video game look. Everything lies flat, seen exactly from the front, evenly lit, not touching the image borders. Background: one completely uniform pure magenta (#FF00FF) with no shadow, no gradient and no glow. No magenta or pink anywhere on the objects. No text.
```


## D. Drewno, metal, pudła

### 23. `drewno_deski.png` - ławki, płoty, palety (1:1)

```text
Seamless tileable texture, square 1:1 image, vertical wooden planks, exactly 6 planks wide, visible grain, small knots, thin dark gaps, a few nail heads. Colour: light neutral wood, low saturation. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 24. `lakier_rdza.png` - kontenery, śmietniki (1:1)

```text
Seamless tileable texture, square 1:1 image, old painted steel sheet with light scratches, small chips and thin rust streaks running down. Colour: the paint is very light neutral grey, almost white; only the rust is orange-brown. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```

### 25. `ogrodzenie_beton.png` - mury zakładów (1:1)

```text
Seamless tileable texture, square 1:1 image, prefabricated concrete fence panel surface with a subtle horizontal plank pattern, weathered, light moss at the joints. Colour: light warm grey. Stylized hand-painted video game look, slightly simplified shapes, clean and readable, not photorealistic, medium detail. Perfectly flat orthographic front view, the pattern fills the whole image edge to edge and continues across all four borders. Even diffuse lighting, no shadows cast from one side, no vignette, no perspective, no text, no logo, no border, no single eye-catching stain that would visibly repeat.
```


## E. Wnętrza za szybami

### 26. `witryna_sklep.png` - witryny sklepów (3:2)

```text
Interior of a small convenience store: shelves full of colourful generic boxes, cans and bottles, a counter with a cash register, a fridge at the back. Aspect ratio 3:2. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 27. `witryna_lombard.png` - witryny sklepów (3:2)

```text
Interior of a shabby pawn shop: guitars on the wall, old TVs, a glass counter with watches and rings, a stuffed raccoon. Aspect ratio 3:2. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 28. `witryna_fryzjer.png` - witryny sklepów (3:2)

```text
Interior of a cheap retro hair salon: three chairs, round mirrors, hood dryers, hair on the floor. Aspect ratio 3:2. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 29. `witryna_bar.png` - witryny sklepów (3:2)

```text
Interior of a dodgy diner at dusk: red booths, a long counter with stools, a coffee machine, a flickering neon shape without letters. Aspect ratio 3:2. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 30. `witryna_biuro.png` - okna biurowców (3:2)

```text
Interior of a depressing open-plan office: grey desks, old computers, a dying plant, a water cooler, ceiling light panels. Aspect ratio 3:2. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 31. `okno_salon.png` - okna mieszkań (4:3)

```text
Cosy cluttered living room: a big worn couch, a floor lamp, a TV, crooked pictures on patterned wallpaper. Aspect ratio 4:3. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 32. `okno_kuchnia.png` - okna mieszkań (4:3)

```text
Small old kitchen: cabinets, a table with a checked tablecloth, a fridge with magnets, a hanging lamp. Aspect ratio 4:3. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```

### 33. `okno_kartony.png` - okna mieszkań (4:3)

```text
Half-empty room during a house move: stacks of taped cardboard boxes, a rolled carpet, a mattress leaning on the wall, a bare light bulb. Aspect ratio 4:3. Stylized hand-painted video game look, simplified shapes, warm evening light inside. Seen perfectly straight from the front through an invisible window, camera at eye level, centred one-point perspective, everything in focus. No people, no window frame, no glass reflections, no readable text, no real brands. Fill the whole image edge to edge.
```


## F. Billboardy (21:9)

### 34. `billboard_0.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. Two exhausted cartoon movers squashed under one gigantic orange couch, one of them giving a thumbs up. Exact text, spelled exactly like this and nothing else: "TWO GUYS. ONE COUCH.", "We have seen your basement. We said nothing.". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 35. `billboard_1.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A sleazy cartoon furniture salesman with gold teeth hugging a stained purple sofa, sale starburst. Exact text, spelled exactly like this and nothing else: "SOFA KING CHEAP", "Couches from $9.99. Stains included.". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 36. `billboard_2.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A smug cartoon divorce lawyer holding half of a house sawn cleanly in two. Exact text, spelled exactly like this and nothing else: "SHE GOT THE HOUSE", "Denial & Sons, divorce lawyers". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 37. `billboard_3.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A sweaty cartoon bodybuilder crushing a turquoise energy drink can, his eyes glowing, foam everywhere. Exact text, spelled exactly like this and nothing else: "MOIST", "The energy drink your doctor warned you about". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 38. `billboard_4.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A cartoon preacher in sunglasses with a halo made of neon, holding a smartphone like a holy book, purple rays. Exact text, spelled exactly like this and nothing else: "SIN NOW, TEXT LATER", "Only 4.99 per confession". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 39. `billboard_5.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A happy cartoon couple living inside a tiny closet, a landlord behind them counting cash. Exact text, spelled exactly like this and nothing else: "OWN NOTHING. BE CHARGED.", "Luxury closets from $2,900 a month". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 40. `billboard_6.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. An empty blue politician suit with no head, waving at the crowd, confetti. Exact text, spelled exactly like this and nothing else: "HE'S EMPTY INSIDE TOO", "Vote Nobody". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 41. `billboard_7.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A cartoon plastic surgeon with a chainsaw and a very wide smile, a patient with a face stretched like a drum. Exact text, spelled exactly like this and nothing else: "SMILE. YOU HAVE TO.", "Discount Faces Clinic. Now 40% licensed.". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 42. `billboard_8.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A cartoon insurance agent calmly selling a policy in front of his own burning house. Exact text, spelled exactly like this and nothing else: "IT WAS LIKE THAT", "Flammable Mutual Insurance". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```

### 43. `billboard_9.png` - billboardy przy ulicach i estakadzie (21:9)

```text
Wide billboard advertisement, aspect ratio 21:9, parody satire in the style of over-the-top fake ads in a crime-comedy video game, entirely fictional brand, no real people, no real logos. A cartoon gun shop owner in a bathrobe presenting a rocket launcher like a baby. Exact text, spelled exactly like this and nothing else: "HOME ALONE?", "Uncle Boom. Self-defence for people with no self-control.". Big bold letters readable from 50 metres, strong contrast, flat graphic 1970s-2000s American advertising style, artwork fills the whole image edge to edge. No frame, no billboard structure, no street around it.
```


## G. Plakaty (2:3)

### 44. `plakat_0.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A sad couch lying on a therapist's couch. Exact text, spelled exactly like this and nothing else: "COUCH THERAPY", "It has seen things.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 45. `plakat_1.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A wedding cake cut exactly in half with a chainsaw. Exact text, spelled exactly like this and nothing else: "DIVORCED?", "We'll take half too.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 46. `plakat_2.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A missing poster with a blurry photo of a garden gnome holding a knife. Exact text, spelled exactly like this and nothing else: "MISSING", "Do not approach. He knows what he did.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 47. `plakat_3.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A wrestling poster with two furious grandmothers holding handbags. Exact text, spelled exactly like this and nothing else: "GRANNY SLAM", "No teeth. No mercy. Friday 8 PM". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 48. `plakat_4.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A landlord shaking hands with a rat in a suit. Exact text, spelled exactly like this and nothing else: "ROOM FOR RENT", "Rat included. Rat pays less.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 49. `plakat_5.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A cheerful tooth holding a crowbar. Exact text, spelled exactly like this and nothing else: "BACK ALLEY DENTAL", "Cash only. Bring a friend to hold you.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 50. `plakat_6.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A couch falling from a window onto a small car, seen like an action movie poster. Exact text, spelled exactly like this and nothing else: "GRAVITY 2", "This time it's upholstered.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```

### 51. `plakat_7.png` - słup ogłoszeniowy, przystanek (2:3)

```text
Vertical street poster, aspect ratio 2:3, parody satire in the style of fake ads in a crime-comedy video game, entirely fictional, no real people, no real logos. A motivational speaker with fire in his eyes and a cheap microphone. Exact text, spelled exactly like this and nothing else: "QUIT YOUR JOB", "Seminar: $3,000. Regret: free.". Bold readable letters, few strong colours, flat graphic print, artwork fills the whole image edge to edge. No frame, no wall, no mockup.
```


## H. Szyldy sklepów

### 52. `szyld_hardware.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Dark red board, cream vintage lettering, a crossed hammer and saw on the left. Exact text, spelled exactly like this and nothing else: large "BIG WOODY'S HARDWARE", below it small "we've got the tool for you". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 53. `szyld_hotdog.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Yellow board, red letters, a grinning cartoon hot dog wearing a crown. Exact text, spelled exactly like this and nothing else: large "WIENER TAKES ALL", below it small "hot dogs & regret". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 54. `szyld_pawn.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Dark green board, gold letters, three gold pawnbroker balls. Exact text, spelled exactly like this and nothing else: large "PAWN TO BE WILD", below it small "your grandma's ring, our problem". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 55. `szyld_hair.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Hot pink board, white brush letters, big scissors with a cut-off ponytail. Exact text, spelled exactly like this and nothing else: large "SHEAR REGRET", below it small "hair salon, no refunds". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 56. `szyld_liquor.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Dark purple board, pink neon-style letters, a tipping bottle. Exact text, spelled exactly like this and nothing else: large "LIQUOR? I HARDLY KNOW HER", below it small "open until you fall over". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 57. `szyld_pharmacy.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. White board, green letters, a pill winking. Exact text, spelled exactly like this and nothing else: large "ASK YOUR DEALER", below it small "pharmacy 24h". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 58. `szyld_loan.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Blue board, white letters, a shark in a tie. Exact text, spelled exactly like this and nothing else: large "LOAN SHARK PAYDAY", below it small "only 900% APR, we know where you live". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```

### 59. `szyld_market.png` - szyld nad witryną (21:9)

```text
Long horizontal shop sign board, image 21:9, the sign is one flat rectangular strip with proportions 8:1, centred, touching the left and right image borders; above and below it plain black. Parody shop in a crime-comedy video game, fictional brand. Red board, white letters, a dented can and a suspicious fish. Exact text, spelled exactly like this and nothing else: large "BOTTOM SHELF", below it small "it's still food, legally". Seen exactly from the front, evenly lit, slightly worn paint, no wall, no perspective.
```


## I. Detale ulicy

### 60. `automat_front.png` - automat z napojami (9:16)

```text
Front face of a red retro vending machine, aspect ratio 9:16: glass window with rows of colourful generic cans and snack bags, coin slot, keypad, pick-up flap at the bottom. Exact text and nothing else: "MOIST" at the top. Flat front view filling the whole image edge to edge, evenly lit, stylized hand-painted video game look, no perspective, no background, fictional brands only.
```

### 61. `gazeta.png` - gazetomat, śmieci (3:4)

```text
Front page of a trashy tabloid newspaper, aspect ratio 3:4, yellowish paper, a photo of a couch that crushed a car, body text as unreadable grey lines. Exact readable text and nothing else: "THE DAILY LIE", "COUCH FALLS, MOVERS BLAME GRAVITY". Flat front view filling the whole image edge to edge, evenly lit, stylized hand-painted video game look, no perspective, no background, fictional brands only.
```

### 62. `tablica_menu.png` - potykacze (2:3)

```text
Chalkboard cafe menu, aspect ratio 2:3, white and yellow chalk lettering, a small doodle of a bottle. Exact text and nothing else: "SOUP OF THE DAY:", "WHISKEY". Flat front view filling the whole image edge to edge, evenly lit, stylized hand-painted video game look, no perspective, no background, fictional brands only.
```

### 63. `graffiti.png` - mury, kontenery, estakada (1:1)

```text
A sheet of 4 separate spray-paint graffiti pieces in a 2 by 2 grid: a crowned couch, a rat in a suit, a crying clown face, an abstract tag without readable letters. Bold outlines, drips. Stylized hand-painted video game look. Everything lies flat, seen exactly from the front, evenly lit, not touching the image borders. Background: one completely uniform pure magenta (#FF00FF) with no shadow, no gradient and no glow. No magenta or pink anywhere on the objects.
```

### 64. `naklejki_kontenery.png` - kontenery i skrzynie (1:1)

```text
A sheet of 4 separate freight company logos in a 2 by 2 grid, stencil style, worn. Exact text, one per logo and nothing else: "SHADY & SONS", "NOT A FRONT", "LEAKY PIPE CO.", "DEAD WEIGHT". Fully white logos. Stylized hand-painted video game look. Seen exactly from the front, evenly lit, not touching the image borders. Background: one completely uniform pure magenta (#FF00FF) with no shadow, no gradient and no glow. No magenta or pink anywhere on the objects.
```
