"""Render a static Field Guide for the same tag and ZIP as the release workflow."""

import argparse
import re
import shutil
from html.parser import HTMLParser
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
DOCS = ROOT / "docs"


class SiteChecks(HTMLParser):
    def __init__(self):
        super().__init__()
        self.ids = set()
        self.targets = set()
        self.files = set()

    def handle_starttag(self, tag, attrs):
        attrs = dict(attrs)
        if "id" in attrs:
            if attrs["id"] in self.ids:
                raise ValueError(f"Duplicate ID: {attrs['id']}")
            self.ids.add(attrs["id"])
        for attr in ("aria-controls", "aria-labelledby"):
            self.targets.update(attrs.get(attr, "").split())
        for attr in ("src", "poster", "href"):
            if attr not in attrs:
                continue
            url = attrs[attr]
            if url.startswith("#"):
                self.targets.add(url[1:])
            elif not url.startswith("https://"):
                self.files.add(url)
        if "data-icon" in attrs:
            self.files.add(f"assets/kit/{attrs['data-icon']}.webp")


def build(repository, tag):
    if not re.fullmatch(r"[\w.-]+/[\w.-]+", repository, re.ASCII):
        raise ValueError("Expected owner/repository")
    html = (DOCS / "index.html").read_text(encoding="utf-8")
    marker = re.search(r"<dt>Development build</dt><dd>([0-9.a-z-]+)</dd>", html)
    if not marker:
        raise ValueError("Missing development build in docs/index.html")
    version = marker[1]
    if not tag:
        tag = f"v{version}"  # Preview on pushes and pull requests.
    if tag not in (version, f"v{version}"):
        raise ValueError(f"Field Guide build {version} does not match release tag {tag}")

    repo = f"https://github.com/{repository}"
    archive = f"Inventory-Tetris-v{version}.zip"
    links = {
        "download": f"{repo}/releases/download/{tag}/{archive}",
        "notes": f"{repo}/releases/tag/{tag}",
        "issues": f"{repo}/issues",
        "source": f"{repo}/tree/{tag}",
        "license": f"{repo}/blob/{tag}/LICENSE",
    }
    for key, url in links.items():
        html, count = re.subn(f'data-release="{key}"(?: hidden)?', f'href="{url}"', html)
        if count != 1:
            raise ValueError(f"Expected one {key} link")
    if 'data-release-links hidden' not in html:
        raise ValueError("Missing release links panel")
    html = html.replace(' data-release-links hidden', '')
    html = html.replace(marker[0], f'<dt>Release</dt><dd><a href="{links["notes"]}">{version} ↗</a></dd>')
    html = html.replace("Inventory-Tetris-vX.Y.Z.zip", archive)

    checks = SiteChecks()
    checks.feed(html)
    checks.close()
    if checks.targets - checks.ids:
        raise ValueError(f"Missing targets: {checks.targets - checks.ids}")
    for sheet in DOCS.glob("*.css"):
        checks.files.update(re.findall(r'url\("([^"]+)"\)', sheet.read_text(encoding="utf-8")))
    for name in sorted(checks.files):
        if not (DOCS / name).is_file():
            raise ValueError(f"Missing site asset: {name}")

    out = ROOT / "dist" / "pages"
    shutil.copytree(DOCS, out, dirs_exist_ok=True, ignore=shutil.ignore_patterns("README.md", "index.html"))
    (out / "index.html").write_text(html, encoding="utf-8")
    print(f"PASS Field Guide for {tag}, {len(checks.files)} local assets checked")
    print(links["download"])


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("repository", help="GitHub owner/repository")
    parser.add_argument("--tag", help="published tag, including the optional v prefix")
    args = parser.parse_args()
    build(args.repository, args.tag)
