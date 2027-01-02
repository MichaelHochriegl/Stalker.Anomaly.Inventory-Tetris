"""Regression checks for tag-driven packaging and the published Field Guide."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from tools import package, pages


class ReleaseTests(unittest.TestCase):
    def test_inventory_icon_coverage(self):
        items = (package.ROOT / package.PACK_ITEMS).read_text()
        atlas = (package.ROOT / package.PACKS).read_bytes()
        package.validate_sprites(items, "pack", 512, atlas)
        # A valid DDS header alone cannot catch an empty Runner or a broken gutter.
        blank = bytearray(atlas)
        key, x, y, w, h = next(package.sprite_rects(items, "pack", 512))
        self.assertEqual(key, "it_pack_runner")
        for row in range(y, y+h, 4):
            for col in range(x, x+w, 4):
                offset = 128 + (row//4 * 128 + col//4)*16
                blank[offset:offset+8] = bytes(8)
        with self.assertRaisesRegex(ValueError, key):
            package.validate_sprites(items, "pack", 512, blank)
        bleed = bytearray(atlas)
        bleed[128:136] = bytes([255]) + bytes(7)
        with self.assertRaisesRegex(ValueError, "bleed"):
            package.validate_sprites(items, "pack", 512, bleed)

    def test_world_visuals(self):
        tables = (package.ITEMS, package.PACK_ITEMS, package.POUCH_ITEMS, package.CASE_ITEMS)
        files = {path: (package.ROOT / path).read_bytes() for path in package.FILES}
        self.assertEqual(len(package.WORLD_ASSETS), 44)
        package.validate_world_visuals(files)
        # Both the Runner and Courier used this missing optional mesh.
        for key in ("it_pack_runner", "it_pack_courier"):
            line = fr"visual = dynamics\inventory_tetris\{key}.ogf".encode()
            missing = rb"visual = dynamics\devices\dev_rukzak\dev_rukzak_sta_bl.ogf"
            changed = files[package.PACK_ITEMS].replace(line, missing)
            with self.subTest(section=key), self.assertRaisesRegex(ValueError, "visual"):
                package.validate_world_visuals({**files, package.PACK_ITEMS: changed})
        # A missing explicit visual would silently inherit the parent item's model.
        for table in tables:
            lines = files[table].splitlines(keepends=True)
            index = next(i for i, line in enumerate(lines) if line.startswith(b"visual ="))
            for replacement in (b"", lines[index] * 2):
                changed = b"".join(lines[:index] + [replacement] + lines[index+1:])
                with self.subTest(table=table, replacement=replacement), self.assertRaisesRegex(ValueError, "visual"):
                    package.validate_world_visuals({**files, table: changed})

        for path in package.WORLD_ASSETS["it_pack_runner"]:
            with self.subTest(missing=path), self.assertRaises(ValueError):
                package.validate_world_visuals({k: v for k, v in files.items() if k != path})
        for key in ("it_pack_runner", "it_pack_trapper", "it_rig_issue", "it_pouch_tall",
                    "it_case_ammo", "it_hip_trail"):
            model, texture = (files[path] for path in package.WORLD_ASSETS[key])
            for bad_mesh, bad_dds in ((model[:-1], texture), (model, texture[:-1]),
                                      (model.replace(key.encode(), b"x"*len(key)), texture)):
                with self.subTest(section=key), self.assertRaises(ValueError):
                    package.validate_world_model(key, bad_mesh, bad_dds)


    def test_tag_overrides_development_version(self):
        main = package.SCRIPTS + ".script"
        original = (package.ROOT / main).read_bytes()
        readme = (package.ROOT / "README.md").read_bytes()
        self.assertEqual(readme.splitlines()[0], b"# Inventory Tetris")
        for tag in ("v9.8.7-beta.1", "9.8.7-beta.1", "V9.8.7-beta.1"):
            with self.subTest(tag=tag), tempfile.TemporaryDirectory() as temp:
                root = Path(temp)
                for name in package.FILES:
                    dest = root / name
                    dest.parent.mkdir(exist_ok=True, parents=True)
                    dest.write_bytes((package.ROOT / name).read_bytes())

                # The workflow runs the Lua suites separately. Exercise the real ZIP and HTML writers.
                with patch.object(package, "ROOT", root), patch.object(package, "validate"), patch.object(pages, "ROOT", root):
                    package.build(None, release=tag)
                    pages.build("owner/project", tag)

                archive = root / "dist/Inventory-Tetris-v9.8.7-beta.1.zip"
                with ZipFile(archive) as release:
                    self.assertIn(b'local VERSION="9.8.7-beta.1"', release.read(main))
                    self.assertEqual(release.read("README.md").splitlines()[0], b"# Inventory Tetris")
                    self.assertIn(archive.name.encode(), release.read("README.md"))
                    for name in package.FILES:
                        if name not in (main, "README.md"):
                            self.assertEqual(release.read(name), (package.ROOT / name).read_bytes())
                html = (root / "dist/pages/index.html").read_text(encoding="utf-8")
                self.assertIn(f'/releases/download/{tag}/{archive.name}', html)
                self.assertIn(f'/releases/tag/{tag}">9.8.7-beta.1', html)
                self.assertEqual((root / main).read_bytes(), original)
                self.assertEqual((root / "README.md").read_bytes(), readme)

    def test_reject_unsafe_tags(self):
        for tag in ("", "../escape", "-flag", 'v1"\nprint(1)', "a/b", "<tag>"):
            with self.subTest(tag=tag), self.assertRaises(ValueError):
                package.release_version(tag)

    def test_local_build_keeps_source_version(self):
        main = package.SCRIPTS + ".script"
        source = b'local VERSION="1.2.3-dev"\r\n'
        files = {main: source, "README.md": b"# Inventory Tetris\nInventory-Tetris-vX.Y.Z.zip"}
        self.assertEqual(package.prepare_version(files, None), "1.2.3-dev")
        self.assertEqual(files["README.md"], b"# Inventory Tetris\nInventory-Tetris-v1.2.3-dev.zip")
        self.assertEqual(files[main], source)
