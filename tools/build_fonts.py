#!/usr/bin/env python3
"""Rebuild the bundled Noto Sans TC subsets from the strings in scripts/loc.gd.

The full Noto Sans TC is ~10 MB per weight; the game only needs the few hundred
glyphs it actually prints. Google Fonts' css2 API subsets server-side when given
`text=`, so this script asks it for exactly those characters (plus printable
ASCII and digits) and writes static TTFs into assets/fonts/.

Run after adding or changing any Chinese string:

    python3 tools/build_fonts.py

Licence: SIL Open Font License 1.1 (assets/fonts/OFL.txt).
"""
import pathlib
import re
import urllib.parse
import urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
OUT = ROOT / "assets" / "fonts"
WEIGHTS = {"Medium": 500, "Bold": 800}
# An old user agent makes the API return TrueType instead of WOFF2.
UA = "Mozilla/4.0"


def wanted_text() -> str:
    chars = set(chr(c) for c in range(0x20, 0x7F))
    chars |= set("·×−°（）！：，、。「」…→")
    for path in (ROOT / "scripts").rglob("*.gd"):
        chars |= {ch for ch in path.read_text(encoding="utf-8") if ord(ch) > 0x7F}
    return "".join(sorted(chars))


def fetch(weight: int, text: str) -> bytes:
    query = urllib.parse.urlencode({"family": f"Noto Sans TC:wght@{weight}", "text": text})
    req = urllib.request.Request(f"https://fonts.googleapis.com/css2?{query}", headers={"User-Agent": UA})
    css = urllib.request.urlopen(req).read().decode()
    url = re.search(r"url\((https://[^)]+)\)", css).group(1)
    return urllib.request.urlopen(urllib.request.Request(url, headers={"User-Agent": UA})).read()


def main() -> None:
    text = wanted_text()
    OUT.mkdir(parents=True, exist_ok=True)
    for name, weight in WEIGHTS.items():
        data = fetch(weight, text)
        (OUT / f"NotoSansTC-{name}.ttf").write_bytes(data)
        print(f"NotoSansTC-{name}.ttf  {len(data) // 1024} KB  ({len(text)} chars)")


if __name__ == "__main__":
    main()
