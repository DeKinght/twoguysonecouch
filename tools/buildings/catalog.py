"""Wysokości modeli w skali gry (do ustawiania rzeczy jedna na drugiej w slotach)."""
import json
import os
import re
import struct


def bounds(path):
    with open(path, "rb") as f:
        raw = f.read()
    doc = json.loads(raw[20:20 + struct.unpack("<I", raw[12:16])[0]])
    a = [doc["accessors"][p["attributes"]["POSITION"]] for m in doc["meshes"] for p in m["primitives"]]
    return [min(x["min"][i] for x in a) for i in range(3)], [max(x["max"][i] for x in a) for i in range(3)]


def height(model):
    p = f"assets/models/meble/{model}.glb"
    k = 1.0
    if not os.path.exists(p):
        p = f"nowe_assety/{model}.glb"
        with open("scripts/houses/item_catalog.gd", encoding="utf8") as f:
            k = float(re.search(rf'"{model}": {{"scale": ([0-9.]+)', f.read()).group(1))
    lo, hi = bounds(p)
    return (hi[1] - lo[1]) * k
