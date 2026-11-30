"""Eksportuje model Siedziby (siedziba_v6.blend) do gry jako assets/models/hq/hq_building.glb.

Uruchomienie (bez okna, plik źródłowy zostaje nietknięty):
  blender -b --factory-startup --disable-autoexec assets/models/hq/source/siedziba_v6.blend \
      -P tools/blender/export_hq_building.py -- assets/models/hq/hq_building.glb

Model w Blenderze (metry, Z w górę): hala x -4,9..4,9, y 0..10,2 z bramą garażową we wschodniej
ścianie (x = 4,9, y 1,2..5,4), magazyn i pokój na zachodzie, zaplecze na północy.
Skrypt obraca budynek o 180° i przesuwa tak, żeby w grze (glTF: x, y w górę, z = -y Blendera):
  - zewnętrzna ściana z bramą była na x = 0, a budynek rozciągał się w +x,
  - środek bramy wypadał na z = 7,58 (jak w starej Siedzibie - podjazd, dostawczak
    i generator miasta pasują bez zmian),
  - wierzch posadzki był na y = 0.
Modyfikatory (fazki) są nakładane przy eksporcie. Drzwi i brama zostają osobnymi węzłami
(Drzwi_*, Brama_garazowa) - gra robi z nich otwierane skrzydła.
"""
import sys

import bpy
from mathutils import Matrix

OUT = sys.argv[sys.argv.index("--") + 1]

GATE_OUTER_X = 4.9      ## zewnętrzna powierzchnia ściany z bramą (Blender)
GATE_CENTER_Y = 3.3     ## środek otworu bramy (Blender)
GAME_GATE_Z = 7.58      ## środek bramy w grze


def main():
    # Blender (x, y) -> obrót 180° wokół Z -> (-x, -y), potem przesunięcie:
    # gra x = -x + GATE_OUTER_X, gra z = -(Blender y') = y + (GAME_GATE_Z - GATE_CENTER_Y).
    move = Matrix.Translation((GATE_OUTER_X, -(GAME_GATE_Z - GATE_CENTER_Y), 0.0))
    xform = move @ Matrix.Rotation(3.141592653589793, 4, "Z")
    for obj in bpy.data.objects:
        if obj.parent is None:
            obj.matrix_world = xform @ obj.matrix_world
    bpy.ops.export_scene.gltf(
        filepath=OUT,
        export_format="GLB",
        export_apply=True,
        export_yup=True,
        export_lights=False,
        export_cameras=False,
        use_visible=False,
    )
    print("zapisano", OUT)


main()
