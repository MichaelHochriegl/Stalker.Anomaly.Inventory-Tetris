"""Regression checks for tag-driven packaging and the published Field Guide."""

import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch
from zipfile import ZipFile

from tools import package, pages


class ReleaseTests(unittest.TestCase):
    def test_tag_overrides_development_version(self):
        main = package.SCRIPTS + ".script"
        original = (package.ROOT / main).read_bytes()
        readme = (package.ROOT / "README.md").read_bytes()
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
                    self.assertTrue(release.read("README.md").startswith(b"# Inventory Tetris v9.8.7-beta.1\n"))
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
        self.assertEqual(files["README.md"], b"# Inventory Tetris v1.2.3-dev\nInventory-Tetris-v1.2.3-dev.zip")
        self.assertEqual(files[main], source)
