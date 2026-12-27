"""Validate the Inventory Tetris sources and write a reproducible MO2 archive."""

import argparse
import hashlib
import math
import re
import struct
import subprocess
import xml.etree.ElementTree as ET
from collections import Counter
from io import BytesIO
from pathlib import Path
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo


ROOT = Path(__file__).resolve().parents[1]
SCRIPTS = "gamedata/scripts/inventory_tetris"
TEXT = "gamedata/configs/text/eng/st_inventory_tetris.xml"
UI = "gamedata/configs/ui/inventory_tetris.xml"
EQUIPMENT = "gamedata/textures/ui/inventory_tetris_equipment.dds"
FIELD = "gamedata/textures/ui/inventory_tetris_field.dds"
RIGS = "gamedata/textures/ui/inventory_tetris_rigs.dds"
GEAR = "gamedata/configs/text/eng/st_inventory_tetris_gear.xml"
ITEMS = "gamedata/configs/mod_system_inventory_tetris.ltx"
RECIPES = "gamedata/configs/items/settings/mod_craft_inventory_tetris.ltx"
RIG_LAYOUTS = "gamedata/configs/inventory_tetris/rigs.ltx"
BAG_LAYOUTS = "gamedata/configs/inventory_tetris/backpacks.ltx"
PACKS = "gamedata/textures/ui/inventory_tetris_backpacks.dds"
PACK_ITEMS = "gamedata/configs/mod_system_inventory_tetris_backpacks.ltx"
WORLD_SECTIONS = {
    "pack": "runner forager courier trapper orderly freighter marksman",
    "rig": "patrol smersh cutaway marsh issue hunter drum type56 scout field_mk2 gunner assault_mk2",
    "pouch": "small medium large tall advanced medical utility",
    "case": "medical ammo ammo_large food_small food weapon weapon_large magazine parts hip pistol armor docs",
    "hip": "light cartridge trail",
}
WORLD_ASSETS = {
    key: (f"gamedata/meshes/dynamics/inventory_tetris/{key}.ogf",
          f"gamedata/textures/inventory_tetris/{key}.dds")
    for group, names in WORLD_SECTIONS.items()
    for key in (f"it_{group}_{name}" for name in names.split())
}
PACK_LABELS = "gamedata/configs/text/eng/st_inventory_tetris_backpacks.xml"
HIPS = "gamedata/textures/ui/inventory_tetris_hips.dds"
CASES = "gamedata/textures/ui/inventory_tetris_cases.dds"
CASE_ITEMS = "gamedata/configs/mod_system_inventory_tetris_cases.ltx"
CASE_LABELS = "gamedata/configs/text/eng/st_inventory_tetris_cases.xml"
CASE_LAYOUTS = "gamedata/configs/inventory_tetris/containers.ltx"
POUCHES = "gamedata/textures/ui/inventory_tetris_pouches.dds"
POUCH_ITEMS = "gamedata/configs/mod_system_inventory_tetris_pouches.ltx"
POUCH_LAYOUTS = "gamedata/configs/inventory_tetris/pouches.ltx"
POUCH_LABELS = "gamedata/configs/text/eng/st_inventory_tetris_pouches.xml"
FILES = [SCRIPTS + "_controls.script", SCRIPTS + "_actions.script", SCRIPTS + "_action_menu.script", "gamedata/configs/inventory_tetris/shortcuts.ltx", HIPS, SCRIPTS + "_hip.script", SCRIPTS + "_label_editor.script", "README.md", "LICENSE", POUCHES, POUCH_ITEMS, POUCH_LAYOUTS, POUCH_LABELS, "gamedata/configs/inventory_tetris/interaction.ltx", "gamedata/configs/inventory_tetris/field_kit.ltx", CASE_LAYOUTS, CASES, CASE_ITEMS, CASE_LABELS, RIG_LAYOUTS, BAG_LAYOUTS, TEXT, UI, EQUIPMENT, FIELD, RIGS, GEAR, ITEMS, RECIPES] + [
    SCRIPTS + suffix + ".script" for suffix in ("", "_inventory", "_profiles", "_skin", "_wrist", "_persistence", "_recovery", "_storage", "_transfer", "_diagnostics", "_cases", "_cartons", "_containers", "_distribution", "_pickups", "_window", "_tooltip", "_shortcuts", "_pouches", "_mounts", "_rigs", "_packs", "_release", "_geometry", "_adaptive", "_layout", "_sort", "_mcm", "_view", "_overlays", "_access", "_ejection", "_reload", "_equipment", "_kit", "_ground", "_sections", "_slots", "_external", "_loot", "_loot_view")
] + ["gamedata/scripts/zzzz_inventory_tetris_release.script", "gamedata/scripts/zzzz_inventory_tetris_medical.script", "gamedata/scripts/zzzz_inventory_tetris_input.script",
     "gamedata/configs/inventory_tetris/starting_rigs.ltx", "gamedata/scripts/zzzz_inventory_tetris_starting_rigs_mcm.script",
     "gamedata/configs/inventory_tetris/rig_loot.ltx", "gamedata/scripts/inventory_tetris_rig_loot.script",
     "gamedata/configs/inventory_tetris/backpack_loot.ltx",
     "gamedata/configs/inventory_tetris/pouch_loot.ltx", "gamedata/configs/inventory_tetris/hip_loot.ltx",
     "gamedata/configs/inventory_tetris/case_loot.ltx",
     "gamedata/configs/items/settings/mod_parts_inventory_tetris.ltx",
     "gamedata/configs/mod_system_zzzz_inventory_tetris_repair.ltx", SCRIPTS + "_service.script",
     "gamedata/configs/inventory_tetris/access.ltx", SCRIPTS + "_wheel.script", SCRIPTS + "_retrieval.script",
     SCRIPTS + "_help.script",
     "gamedata/configs/items/settings/mod_death_generic_inventory_tetris.ltx",
     PACKS, PACK_ITEMS, PACK_LABELS, *(path for pair in WORLD_ASSETS.values() for path in pair),
     SCRIPTS + "_crafting.script", SCRIPTS + "_sources.script",
     "gamedata/configs/mod_system_zzzz_inventory_tetris_magpouches.ltx",
     "gamedata/configs/items/settings/mod_craft_zzzz_inventory_tetris_magpouches.ltx",
     "gamedata/configs/items/settings/mod_parts_zzzz_inventory_tetris_magpouches.ltx"]


def ogf_chunks(data):
    """Uncompressed OGF v4 chunks used by the gear exporters."""
    chunks = {}
    offset = 0
    while offset < len(data):
        if offset + 8 > len(data):
            raise ValueError("Incomplete OGF chunk header")
        key, size = struct.unpack_from("<II", data, offset)
        offset += 8
        if offset + size > len(data) or key in chunks:
            raise ValueError(f"Truncated or duplicate OGF chunk {key}")
        chunks[key] = data[offset:offset+size]
        offset += size
    return chunks


def validate_world_visuals(files):
    """Check all section → OGF → DDS references before X-Ray tries to resolve them."""
    visuals = {}
    for path in (ITEMS, PACK_ITEMS, POUCH_ITEMS, CASE_ITEMS):
        section = None
        for line in files[path].decode().splitlines():
            line = line.partition(";")[0].strip()
            if line.startswith("["):
                section = line[1:].partition("]")[0]
            key, _, value = line.partition("=")
            if key.strip().lower() == "visual":
                if section in visuals:
                    raise ValueError(f"Duplicate visual in {section}")
                visuals[section] = "gamedata/meshes/" + value.strip().replace("\\", "/")
    expected = {key: paths[0] for key, paths in WORLD_ASSETS.items()}
    if visuals != expected:
        raise ValueError(f"Wrong or missing gear visual: {visuals.items() ^ expected.items()}")
    triangles = []
    for key, (mesh, texture) in WORLD_ASSETS.items():
        try:
            triangles.append(validate_world_model(key, files[mesh], files[texture]))
        except (KeyError, ValueError, struct.error) as error:
            raise ValueError(f"{key} world visual: {error}") from error
    print(f"PASS {len(triangles)} world models, collision boxes and DDS mip chains "
          f"({min(triangles)}–{max(triangles)} triangles)")


def validate_world_model(key, data, dds):
    model = ogf_chunks(data)
    children = ogf_chunks(model.get(9, b""))
    child = ogf_chunks(children.get(0, b""))
    if (set(children) != {0} or model.get(1, b"")[:4] != b"\x04\x0a\0\0"
            or child.get(1, b"")[:4] != b"\x04\x05\0\0" or len(model[1]) != 44
            or child[1][4:] != model[1][4:]
            or len(model.get(13, b"")) != 70 or not model[13].startswith(b"\1\0\0\0link\0\0")):
        raise ValueError("Invalid rigid skeleton or visual header")
    bounds = struct.unpack_from("<10f", model[1], 4)
    if (not all(map(math.isfinite, bounds)) or not 0 < bounds[-1] < 2
            or any(bounds[i] >= bounds[i+3] for i in range(3))):
        raise ValueError("Invalid visual bounds")
    hard = key.startswith("it_case_") and key not in {"it_case_medical", "it_case_hip", "it_case_docs"}
    material = b"objects\\metal_box" if hard else b"objects\\clothes"
    prefix = b"\1\0\0\0" + material + b"\0\1\0\0\0"
    physics = model.get(16, b"")
    if len(physics) != len(prefix)+224 or not physics.startswith(prefix):
        raise ValueError("Invalid physics material or box")
    box = struct.unpack_from("<6f", physics, len(prefix)+36)
    for i in range(3):
        if not (box[i+3] > 0 and bounds[i]-.001 <= box[i]-box[i+3]
                and box[i]+box[i+3] <= bounds[i+3]+.001):
            raise ValueError("Invalid collision box dimensions")
    if child.get(2) != b"inventory_tetris\\" + key.encode() + b"\0models\\model\0":
        raise ValueError("Model references the wrong texture or shader")
    side = 2048 if key.startswith("it_pack_") else 1024
    levels = side.bit_length()
    size = 128 + sum(8 * max(1, (side//4) >> level)**2 for level in range(levels))
    if (len(dds) != size or dds[:4] != b"DDS " or dds[84:88] != b"DXT1"
            or struct.unpack_from("<II8xI", dds, 12) != (side, side, levels)):
        raise ValueError(f"Expected a complete {side}px DXT1 mip chain")
    vb, ib = child.get(3, b""), child.get(4, b"")
    count = int.from_bytes(vb[4:8], "little")
    indices = int.from_bytes(ib[:4], "little")
    if (vb[:4] != b"\1\0\0\0" or not 0 < count <= 65535 or len(vb) != 8 + count*60
            or not 0 < indices <= 3*8000 or indices % 3 or len(ib) != 4 + indices*2
            or any(i >= count for i, in struct.iter_unpack("<H", ib[4:]))):
        raise ValueError("Invalid vertex or triangle buffer")
    for vertex in struct.iter_unpack("<14fI", vb[8:]):
        if (vertex[-1] != 0 or not all(map(math.isfinite, vertex[:-1]))
                or not all(0 <= v <= 1 for v in vertex[12:14])
                or any(not bounds[i]-.0001 <= vertex[i] <= bounds[i+3]+.0001 for i in range(3))
                or any(not .95 < math.hypot(*vertex[i:i+3]) < 1.05 for i in (3, 6, 9))):
            raise ValueError("Invalid vertex, tangent basis, UV or bone assignment")
    return indices//3



def validate_atlas(atlas, height=256, width=512):
    if (atlas[:4] != b"DDS " or atlas[84:88] != b"DXT5" or len(atlas) != 128 + width * height
            or int.from_bytes(atlas[12:16], "little") != height or int.from_bytes(atlas[16:20], "little") != width):
        raise ValueError("Invalid DXT5 atlas")


def sprite_rects(items, kind, height):
    used = set()
    for block in items.split("[it_" + kind + "_")[1:]:
        block = block.split("[", 1)[0]
        name = block.split("]", 1)[0]
        bounds = dict(re.findall(r"^inv_grid_(\w+) = (\d+)$", block, re.M))
        x, y, w, h = (int(bounds[k]) for k in ("x", "y", "width", "height"))
        cells = {(i, j) for i in range(x, x+w) for j in range(y, y+h)}
        if not cells or cells & used or (x+w)*50 > 512 or (y+h)*50 > height:
            raise ValueError(f"Bad {kind} sprite coordinates for {name}")
        used.update(cells)
        yield f"it_{kind}_{name}", x*50, y*50, w*50, h*50


def validate_sprites(items, kind, height, atlas):
    """Check the actual DXT5 coverage, including cells that share a 4x4 block."""
    width = 512
    validate_atlas(atlas, height, width)
    alpha = bytearray(width * height)
    for offset in range(128, len(atlas), 16):
        a, b = atlas[offset:offset+2]
        if a == b == 0 and not any(atlas[offset+2:offset+8]):
            continue
        n = 7 if a > b else 5
        palette = [a, b] + [((n-i)*a + i*b)//n for i in range(1, n)] + [0, 255]
        bits = int.from_bytes(atlas[offset+2:offset+8], "little")
        row, column = divmod((offset-128)//16, width//4)
        for y in range(row*4, row*4+4):
            for x in range(column*4, column*4+4):
                alpha[y*width+x] = palette[bits & 7]
                bits >>= 3
    for name, x, y, w, h in sprite_rects(items, kind, height):
        # Leave one transparent pixel on every side for linear sampling.
        covered = 0
        for j in range(y+1, y+h-1):
            start = j*width+x+1
            covered += sum(a >= 128 for a in alpha[start:start+w-2])
            alpha[start:start+w-2] = bytes(w-2)
        if covered < w*h//16:
            raise ValueError(f"Missing or undersized icon for {name}")
    if max(alpha) > 16:
        raise ValueError(f"Stray pixels or icon bleed in {kind} atlas")


def validate_progression(data, outputs):
    # Validate exactly what the native equipment tab and recipe notes read.
    # A missing component can otherwise be skipped by GAMMA's loader.
    tiers = {("1", "recipe_basic_0"): 1, ("1", "recipe_basic_1"): 2,
             ("2", "recipe_advanced_1"): 3, ("3", "recipe_expert_1"): 4}
    materials = {"sewing_thread", "prt_i_scrap", "prt_i_fasteners"} | {
        f"prt_o_fabrics_{n}" for n in range(1, 5)}
    recipes = {}
    lines = [line.partition(";")[0].strip() for line in data.decode().splitlines()]
    if not lines or lines[0] != "![2]":
        raise ValueError("Missing DLTX equipment recipe section")
    for line in filter(None, lines[1:]):
        key, _, value = line.partition("=")
        name = key.strip().removeprefix("x_")
        parts = [part.strip() for part in value.split(",")]
        if not key.startswith("x_") or name not in outputs or name in recipes:
            raise ValueError(f"Unknown or repeated Inventory Tetris recipe {key}")
        tier = tiers.get(tuple(parts[:2]))
        if not tier or len(parts) not in (6, 8, 10):
            raise ValueError(f"Invalid tool, unlock or ingredient count for {name}")
        inputs = set(parts[2::2])
        if len(inputs) != len(parts[2::2]) or not inputs <= materials | outputs:
            raise ValueError(f"Repeated or unknown ingredient for {name}")
        if not all(q.isdigit() and int(q) > 0 for q in parts[3::2]):
            raise ValueError(f"Invalid ingredient amount for {name}")
        recipes[name] = tier, dict(zip(parts[2::2], map(int, parts[3::2])))
    if set(recipes) != outputs:
        raise ValueError(f"Missing recipes for {outputs - set(recipes)}")
    totals = {}
    for name, (tier, inputs) in sorted(recipes.items(), key=lambda row: row[1][0]):
        dependencies = inputs.keys() - materials
        if name.startswith("it_pack_") and dependencies:
            raise ValueError(f"Custom backpack {name} must use materials only")
        for item in dependencies:
            if recipes[item][0] >= tier:
                raise ValueError(f"{name} must consume an earlier tier spare, got {item}")
        total = Counter()
        for item, amount in inputs.items():
            for material, count in totals.get(item, {item: 1}).items():
                total[material] += count * amount
        totals[name] = total
    return totals


def validate_service(files, totals):
    outputs = set(totals)
    parts = files["gamedata/configs/items/settings/mod_parts_inventory_tetris.ltx"].decode()
    if "![nor_parts_list]" not in parts:
        raise ValueError("Missing native salvage section")
    seen = set()
    for key, row in re.findall(r"^(it_\w+)\s*=\s*(.+)$", parts, re.M):
        if key in seen or any(not re.fullmatch(r"prt_(?:o_fabrics_[1-4]|i_scrap|i_fasteners)", s.strip())
                              for s in row.split(",")):
            raise ValueError(f"Bad salvage table for {key}")
        # A Recycler bonus can duplicate any one entry, including a rare component.
        yields = Counter(s.strip() for s in row.split(","))
        if key not in totals or any(n + 1 > totals[key][mat] for mat, n in yields.items()):
            raise ValueError(f"Recycler could return more of a material than went into {key}")
        if sum(yields.values()) + 1 >= sum(totals[key].values()):
            raise ValueError(f"Full material recovery for {key}")
        seen.add(key)
    items = "\n".join(files[k].decode() for k in (ITEMS, PACK_ITEMS, POUCH_ITEMS, CASE_ITEMS))
    tagged = re.findall(r"^\[(it_\w+)\]:[^\n]+\nrepair_type = (it_fabric|it_hardware)$", items, re.M)
    if seen != outputs or set(dict(tagged)) != outputs:
        raise ValueError("Salvage, repair and crafting item sets differ")
    costs = {}
    for key, body in re.findall(r"^\[(it_\w+)\]([^\[]+)", items, re.M):
        if key not in outputs:
            continue
        values = dict(re.findall(r"^(\w+)\s*=\s*([0-9.]+)\s*$", body, re.M))
        costs[key] = int(values["cost"])
        if costs[key] <= 0 or float(values["inv_weight"]) <= 0:
            raise ValueError(f"Invalid value or weight for {key}")
        if key.startswith("it_pack_"):
            carry = float(values["additional_inventory_weight"])
            if carry <= 0 or carry != float(values["additional_inventory_weight2"]):
                raise ValueError(f"Inconsistent carry bonuses for {key}")
    for key, row in re.findall(r"^x_(it_\w+)\s*=\s*(.+)$", files[RECIPES].decode(), re.M):
        for part in row.split(",")[2::2]:
            if part.strip() in costs and costs[part.strip()] >= costs[key]:
                raise ValueError(f"Upgrade {key} must have higher base value than its spare")
    kits = files["gamedata/configs/mod_system_zzzz_inventory_tetris_repair.ltx"].decode()
    pairs = re.findall(r"^!\[(\w+)\]\n>repair_only = (\w+)$", kits, re.M)
    if dict(pairs) != {**{"sewing_kit_" + k: "it_fabric" for k in "bah"},
                       **{"glue_" + k: "it_hardware" for k in "bae"}}:
        raise ValueError("Unexpected repair kit mapping")


def validate_pouch_removal(files, gamma):
    """Check targeted DLTX removals against both installed Mags variants, if present."""
    names = {f"af_magpouch_{size}" for size in "sml"}
    for domain, section, prefix in (("system", None, ""), ("craft", "2", "x_"),
                                    ("parts", "nor_parts_list", "")):
        base = "configs/" if not section else "configs/items/settings/"
        source = f"{base}mod_{domain}_magpouches.ltx"
        patch = source.replace("_magpouches.", "_zzzz_inventory_tetris_magpouches.")
        lines = [line.partition(";")[0].strip() for line in files["gamedata/" + patch].decode().splitlines()]
        lines = list(filter(None, lines))
        if section and (not lines or lines.pop(0) != f"![{section}]"):
            raise ValueError(f"Wrong removal section in {patch}")
        expected = {"!" + prefix + name if section else f"!![{name}]" for name in names}
        if len(lines) != len(expected) or set(lines) != expected:
            raise ValueError(f"Missing or unrelated pouch removal in {patch}")
        if gamma:
            for path in (gamma / "mods").glob("*Mags*Reloaded*/gamedata/" + source):
                text = path.read_text(encoding="cp1251", errors="replace")
                if section:
                    section_text = re.search(rf"^!\[{section}\]([^\[]*)", text, re.M)
                    block = section_text.group(1) if section_text else ""
                    keys = set(re.findall(r"^\s*(\w+)\s*=", block, re.M))
                else:
                    keys = set(re.findall(r"^\[(\w+)\]", text, re.M))
                if not {prefix + name for name in names} <= keys:
                    raise ValueError(f"Review changed Mags pouch definitions in {path}")
    print("PASS DLTX removal scope for three original outfit pouches, recipes and parts")


def validate(files, gamma):
    sources = {p.relative_to(ROOT).as_posix() for p in (ROOT / "gamedata").rglob("*") if p.is_file()}
    expected = sources | {"README.md", "LICENSE"}
    if expected != set(files):
        raise ValueError(f"Package manifest mismatch {expected ^ set(files)}")
    if not files["LICENSE"].startswith(b"Inventory Tetris License 1.0"):
        raise ValueError("Expected Inventory Tetris License 1.0 in LICENSE")
    validate_atlas(files[EQUIPMENT], 1024, 1024)
    validate_atlas(files[FIELD], 1024, 2048)
    validate_pouch_removal(files, gamma)
    labels = {e.get("id") for e in ET.fromstring(files[GEAR]).findall("string") if e.findtext("text")}
    items = files[ITEMS].decode()
    if not re.search(r"^\[it_storage_box\]:hidden_box$", items, re.M):
        raise ValueError("Missing private storage section")
    if labels != set(re.findall(r"= (st_it_\w+)", items)) | {
        "st_it_open", "st_it_automatic", "st_it_preferred", "st_it_manual",
        "st_it_label", "st_it_label_apply", "st_it_label_clear", "st_it_label_cancel", "st_it_send",
        "st_it_supported_pouches", "st_it_compatible_rigs", "st_it_mount_both",
        "st_it_mount_left", "st_it_mount_right",
    }:
        raise ValueError("Missing or unused chest rig strings")
    rigs = set(re.findall(r"^\[(it_rig_\w+)\]", items, re.M))
    recipes = set(re.findall(r"^x_(it_rig_\w+) ", files[RECIPES].decode(), re.M))
    profiles = set(re.findall(r"^(it_rig_\w+)\s*=", files[RIG_LAYOUTS].decode(), re.M))
    if len(rigs) != 12 or rigs != profiles or rigs != recipes:
        raise ValueError("Rig definitions, recipes and profiles disagree")
    validate_sprites(items, "rig", 512, files[RIGS])
    validate_world_visuals(files)
    sections = files[PACK_ITEMS].decode()
    validate_sprites(sections, "pack", 512, files[PACKS])
    names = {e.get("id") for e in ET.fromstring(files[PACK_LABELS]).findall("string") if e.findtext("text")}
    packs = set(re.findall(r"^\[(it_pack_\w+)\]:itm_backpack$", sections, re.M))
    stock = {"itm_backpack", "equ_small_pack", "equ_small_military_pack", "equ_military_pack", "equ_tourist_pack"}
    recipes = re.findall(r"^x_(it_pack_\w+) = (.+)$", files[RECIPES].decode(), re.M)
    layouts = files[BAG_LAYOUTS].decode().split("[backpacks]", 1)[1].split("[", 1)[0]
    if (len(packs) != 7 or len(recipes) != 7 or packs != {name for name, _ in recipes}
            or packs | stock != set(re.findall(r"^(\w+)\s*=", layouts, re.M))
            or names != set(re.findall(r"= (st_it_\w+)", sections))):
        raise ValueError("Backpack definitions, recipes, labels and layouts disagree")
    sections = files[POUCH_ITEMS].decode()
    names = {e.get("id") for e in ET.fromstring(files[POUCH_LABELS]).findall("string") if e.findtext("text")}
    pouches = set(re.findall(r"^\[(it_pouch_\w+)\]", sections, re.M))
    recipes = set(re.findall(r"^x_(it_pouch_\w+) ", files[RECIPES].decode(), re.M))
    layouts = set(re.findall(r"^(it_pouch_\w+)\s*=", files[POUCH_LAYOUTS].decode(), re.M))
    if (len(pouches) != 7 or pouches != recipes or pouches != layouts
            or names != set(re.findall(r"= (st_it_\w+)", sections))):
        raise ValueError("Pouch definitions, recipes, labels and profiles disagree")
    validate_sprites(sections, "pouch", 256, files[POUCHES])
    data = files[CASE_ITEMS].decode()
    names = {e.get("id") for e in ET.fromstring(files[CASE_LABELS]).findall("string") if e.findtext("text")}
    if names != set(re.findall(r"= (st_it_\w+)", data)):
        raise ValueError("Missing or unused case strings")
    cases = set(re.findall(r"^\[(it_case_\w+)\]", data, re.M))
    recipes = set(re.findall(r"^x_(it_case_\w+) ", files[RECIPES].decode(), re.M))
    profiles = set(re.findall(r"^(it_case_\w+)\s*=", files[CASE_LAYOUTS].decode(), re.M))
    if len(cases) < 13 or cases != profiles or cases != recipes:
        raise ValueError("Case definitions, recipes and profiles disagree")
    validate_sprites(data, "case", 512, files[CASES])
    validate_sprites(data, "hip", 64, files[HIPS])
    hips = set(re.findall(r"^\[(it_hip_\w+)\]", data, re.M))
    hip_recipes = set(re.findall(r"^x_(it_hip_\w+) ", files[RECIPES].decode(), re.M))
    hip_layouts = files[CASE_LAYOUTS].decode().split("[containers]", 1)[1].split("[", 1)[0]
    if len(hips) != 3 or hips != hip_recipes or hips != set(re.findall(r"^(it_hip_\w+)\s*=", hip_layouts, re.M)):
        raise ValueError("Hip pouch definitions, recipes and profiles disagree")
    totals = validate_progression(files[RECIPES], rigs | packs | pouches | cases | hips)
    validate_service(files, totals)
    for name, data in files.items():
        if name.endswith(".script"):
            subprocess.run(
                ["luajit", "-e", "assert(loadstring(io.read('*a')))"],
                input=data, check=True, cwd=ROOT,
            )
    if ET.fromstring(files[UI]).find("tile/texture") is None:
        raise ValueError("Missing grid tile")
    strings = ET.fromstring(files[TEXT]).findall("string")
    labels = {entry.get("id") for entry in strings if entry.findtext("text")}
    if len(labels) != len(strings):
        raise ValueError("Duplicate or empty MCM translation")
    if not any(entry.get("id") == "ui_mcm_menu_inventory_tetris"
               and entry.findtext("text") == "Inventory Tetris" for entry in strings):
        raise ValueError("Incorrect Inventory Tetris menu name")
    binding_keys = re.findall(r'id="(\w+)"', files[SCRIPTS + "_controls.script"].decode())
    ltx = files["gamedata/configs/inventory_tetris/shortcuts.ltx"].decode()
    if Counter(binding_keys) != Counter(re.findall(r"^\s*(\w+)\s*=", ltx, re.M)):
        raise ValueError("Controls in MCM and shortcuts.ltx must match")
    window = ET.fromstring(files[UI])
    if window.find("shortcut_button/text") is None:
        raise ValueError("Missing shortcut button")
    for widget in ("chip", "apply", "clear", "cancel"):
        if window.find("editor/" + widget) is None:
            raise ValueError(f"Missing label editor widget {widget}")
    # Resolve dynamic groups, legacy-only controls and list choices from the real tree.
    expected = set(subprocess.check_output(
        ["luajit", "tests/mcm.lua", "--labels"], cwd=ROOT, text=True,
    ).splitlines())
    if expected != labels:
        raise ValueError(f"MCM label mismatch {expected ^ labels}")
    subprocess.run(["luajit", "tests/mcm.lua", *([str(gamma.resolve())] if gamma else [])], cwd=ROOT, check=True)
    for suite in ("layout", "cases", "sorting", "minimal", "roster", "starting_rigs", "rig_loot", "backpacks"):
        subprocess.run(["luajit", f"tests/{suite}.lua"], cwd=ROOT, check=True)
    subprocess.run(["luajit", "tests/crafting.lua", *([str(gamma.resolve())] if gamma else [])], cwd=ROOT, check=True)
    if gamma:
        gamma = gamma.resolve()
        subprocess.run(["luajit", "tests/wheel.lua", str(gamma)], cwd=ROOT, check=True)
        subprocess.run(["luajit", "tests/starting_profiles.lua", str(gamma)], cwd=ROOT, check=True)
        subprocess.run(["luajit", "tests/rig_loot_profiles.lua", str(gamma)], cwd=ROOT, check=True)
        modes = ["normal"]
        if (gamma.parent / "Anomaly/gamedata/scripts/aaaa_script_fixes_mp.script").is_file():
            modes.append("optimized")
        for mode in modes:
            for order in ("standalone", "before", "after"):
                print(f"Testing {mode} hover, Inventory Sections {order}", flush=True)
                # Keep the fixed schedule and exercise different rig pairs
                # with reproducible delivery permutations on each build.
                seed = {"before": "1708", "after": "1701"}.get(order)
                args = ["endurance", "24", seed] if mode == modes[-1] and seed else []
                if mode == "optimized" and order == "standalone":
                    args = ["bench"]
                if mode == "normal" and order == "standalone":
                    args = ["backpacks", "24", "1705"]
                if mode == "normal" and order == "before":
                    # Reverse the pickup source (corpse or stash) for every new model.
                    args = ["backpacks", "24", "1706"]
                subprocess.run(
                    ["luajit", "tests/profile.lua", str(gamma), order, mode, *args],
                    cwd=ROOT, check=True,
                )


def release_version(tag):
    """Keep the original Git tag for links, but avoid a doubled v in the ZIP and log."""
    if not re.fullmatch(r"[a-zA-Z0-9][a-zA-Z0-9._-]*", tag):
        raise ValueError("Start the release tag with a letter or digit. Use letters, digits, dots, underscores or hyphens.")
    return re.sub(r"^[vV](?=\d)", "", tag)


def archive_name(version):
    return f"Inventory-Tetris-v{version}.zip"


def prepare_version(files, release):
    main = SCRIPTS + ".script"
    marker = re.search(rb'^local VERSION\s*=\s*"([^"\r\n]+)"', files[main], re.M)
    if not marker:
        raise ValueError(f"Missing VERSION declaration in {main}")
    # Stamp the archive copy only. A GitHub tag overrides the local build.
    version = release_version(release if release is not None else marker[1].decode())
    if release is not None:
        start, end = marker.span(1)
        files[main] = files[main][:start] + version.encode() + files[main][end:]
    if "README.md" in files:
        readme = re.sub(rb"^# Inventory Tetris(?: v[^\r\n]+)?(?=\r?\n|$)", b"# Inventory Tetris v" + version.encode(), files["README.md"])
        files["README.md"] = readme.replace(b"Inventory-Tetris-vX.Y.Z.zip", archive_name(version).encode())
    return version


def build(gamma, *, check=False, release=None):
    files = {name: (ROOT / name).read_bytes() for name in FILES}
    version = prepare_version(files, release)
    validate(files, gamma)
    stream = BytesIO()
    with ZipFile(stream, "w") as archive:
        for name, data in files.items():
            entry = ZipInfo(name)
            entry.external_attr = 0o100644 << 16
            archive.writestr(entry, data, compress_type=ZIP_DEFLATED, compresslevel=9)
    with ZipFile(stream) as archive:
        if archive.testzip() or archive.namelist() != FILES:
            raise RuntimeError("Archive verification failed")
        if any(archive.read(k) != v for k, v in files.items()):
            raise RuntimeError("Archive does not match the project")
    payload = stream.getvalue()
    if check:
        print("PASS archive contents and integrity")
        return
    out = ROOT / "dist" if release is not None else ROOT.parent / "10_Artifacts"
    out.mkdir(exist_ok=True)
    target = out / archive_name(version)
    if not target.exists():
        with target.open("xb") as output:
            output.write(payload)
    if target.read_bytes() != payload:
        raise FileExistsError(f"Different content at {target}. Choose a new tag with --release TAG.")
    print(target)
    print("SHA256", hashlib.sha256(payload).hexdigest())


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--gamma", type=Path, help="GAMMA directory containing mods/")
    mode = parser.add_mutually_exclusive_group()
    mode.add_argument("--check", action="store_true", help="test and verify the ZIP in memory only")
    mode.add_argument("--release", metavar="TAG", help="stamp the GitHub tag into a release ZIP under dist/")
    args = parser.parse_args()
    build(args.gamma, check=args.check, release=args.release)
