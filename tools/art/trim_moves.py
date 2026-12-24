"""Leaves out the animations that nothing in the game plays, to keep the download small.

An animation is kept if its name stands in quotes in a script or scene. If a script needs one that was left out,
write its name in the script and sculpt that character again ("assemble" is enough), then run this.
Run: python trim_moves.py [characters...]
"""
import glob
import os
import re
import sys

from glb import Glb

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.join(HERE, "..", "..")


def trim(path, wanted):
    old, new = Glb(path), Glb()
    moves = [a for a in old.json["animations"] if a["name"] in wanted]
    if len(moves) == len(old.json["animations"]):
        return
    new.json = old.json
    before, left = os.path.getsize(path), len(old.json["animations"]) - len(moves)
    accessors, views = old.json["accessors"], old.json["bufferViews"]
    views_kept = {}

    def view(i):
        if i not in views_kept:
            v = views[i]
            at = v.get("byteOffset", 0)
            views_kept[i] = new.add_blob(old.source[at:at + v["byteLength"]], v.get("target"))
        return views_kept[i]
    kept = {}

    def accessor(i):
        if i not in kept:
            new.accessors.append({**accessors[i], "bufferView": view(accessors[i]["bufferView"])})
            kept[i] = len(new.accessors) - 1
        return kept[i]
    for m in new.json["meshes"]:
        for p in m["primitives"]:
            p["attributes"] = {k: accessor(i) for k, i in p["attributes"].items()}
            p["indices"] = accessor(p["indices"])
    for s in new.json.get("skins", []):
        s["inverseBindMatrices"] = accessor(s["inverseBindMatrices"])
    for i in new.json.get("images", []):
        i["bufferView"] = view(i["bufferView"])
    for a in moves:
        for s in a["samplers"]:
            s["input"], s["output"] = accessor(s["input"]), accessor(s["output"])
    new.json["animations"] = moves
    new.save(path)
    print(f"{os.path.basename(path)}: left out {left} animations, {before // 1024} KB to {os.path.getsize(path) // 1024} KB")


if __name__ == "__main__":
    text = "".join(open(f).read() for kind in ("scripts/*.gd", "scenes/**/*.tscn", "tests/*.gd") for f in glob.glob(os.path.join(ROOT, kind), recursive=True))
    wanted = set(re.findall(r'"([^"\n]+)"', text))
    names = sys.argv[1:] or [os.path.basename(f)[:-4] for f in glob.glob(os.path.join(ROOT, "assets/characters/*.glb"))]
    for name in sorted(names):
        if name not in ("Rogue", "dreamer"):  # The hero keeps learning new moves, and his come from the Rogue.
            trim(os.path.join(ROOT, "assets/characters", name + ".glb"), wanted)
