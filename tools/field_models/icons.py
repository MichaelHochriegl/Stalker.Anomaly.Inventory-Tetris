"""Pack the transparent Blender masters into the shipped 50 px inventory grid."""
from pathlib import Path
import os
import subprocess
import sys

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
import package as pkg

ART = Path(__file__).resolve().parent / "weathered"
SHEETS = {
    "pack": (pkg.PACK_ITEMS, pkg.PACKS, 512),
    "rig": (pkg.ITEMS, pkg.RIGS, 512),
    "pouch": (pkg.POUCH_ITEMS, pkg.POUCHES, 256),
    "case": (pkg.CASE_ITEMS, pkg.CASES, 512),
    "hip": (pkg.CASE_ITEMS, pkg.HIPS, 64),
}
GUIDE = {
    "pack_runner": "runner", "pack_orderly": "orderly", "pack_marksman": "marksman",
    "pack_freighter": "freighter", "rig_patrol": "patrol", "rig_smersh": "smersh",
    "rig_field_mk2": "mk2", "rig_assault_mk2": "assault", "case_hip": "field",
    "case_medical": "med", "case_food_small": "food", "case_ammo": "ammo",
    "case_docs": "docs", "case_armor": "armor",
    **{f"{kind}_{name}": name for kind in ("pouch", "hip")
       for name in pkg.WORLD_SECTIONS[kind].split()},
}


def magick(*args):
    subprocess.run(["magick", *args], env=dict(os.environ, MAGICK_THREAD_LIMIT="1"), check=True)


def build(stage):
    stage.mkdir(exist_ok=True, parents=True)
    kit = stage / "kit"
    kit.mkdir(exist_ok=True)
    icons = {}
    for kind, (source, atlas, height) in SHEETS.items():
        items = (pkg.ROOT / source).read_text()
        dest = stage / Path(atlas).name
        cmd = ["-size", f"512x{height}", "xc:none"]
        for key, x, y, w, h in pkg.sprite_rects(items, kind, height):
            master = ART / "icons" / (key + ".png")
            layer = [master, "-trim", "+repage", "-resize", f"{w-6}x{h-6}",
                     "-channel", "RGB", "-unsharp", "0x0.65+0.65+0.02", "+channel",
                     "-background", "none", "-gravity", "center", "-extent", f"{w}x{h}"]
            cmd.extend(["(", *layer, ")", "-gravity", "northwest", "-geometry", f"+{x}+{y}", "-composite"])
            if key[3:] in GUIDE:
                magick(*layer, "-quality", "94", kit / (GUIDE[key[3:]] + ".webp"))
            icons[key[3:]] = (dest, x, y, w, h)
        magick(*cmd, "-background", "#39332a", "-alpha", "background",
               "-define", "dds:cluster-fit=true", "-define", "dds:weight-by-alpha=true",
               "-define", "dds:compression=dxt5", "-define", "dds:mipmaps=0", dest)
        pkg.validate_sprites(items, kind, height, dest.read_bytes())
        print(dest, flush=True)
    if {"it_" + k for k in icons} != set(pkg.WORLD_ASSETS):
        raise ValueError("Icon and model inventories differ")
    proof(icons)


def proof(icons):
    # Decode the five finished DDS files. Keep each sprite at native scale.
    def group(kind):
        return [kind + "_" + name for name in pkg.WORLD_SECTIONS[kind].split()]
    rigs = group("rig")
    cases = [k for k in group("case") if k != "case_hip"]
    rows = [group("pack"), rigs[:6], rigs[6:], group("pouch"), group("hip") + ["case_hip"],
            cases[:6], cases[6:]]
    canvas = 960
    args = []
    top = 24
    for row in rows:
        left = (canvas - sum(icons[k][3] for k in row) - (len(row)-1)*12)//2
        assert left >= 0
        height = max(icons[k][4] for k in row)
        for k in row:
            path, x, y, w, h = icons[k]
            args.extend(["(", path, "-crop", f"{w}x{h}+{x}+{y}", "+repage", ")",
                         "-geometry", f"+{left}+{top+(height-h)//2}", "-composite"])
            left += w+12
        top += height+24
    magick("-size", f"{canvas}x{top}", "xc:#252829", *args, ART / "boards" / "icons.png")


if __name__ == "__main__":
    build(Path(sys.argv[1]).resolve())
