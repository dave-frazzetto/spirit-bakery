#!/usr/bin/env python3
"""Copies web/head_include.html (mobile browser support: rotate hint, full screen, no page zoom or scroll) into the
Web export preset's html/head_include in export_presets.cfg. Run it after editing the HTML:

    python3 scripts/sync_web_head.py          # writes export_presets.cfg
    python3 scripts/sync_web_head.py --check  # exits 1 when the preset is out of date (CI)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
HTML = ROOT / "web" / "head_include.html"
PRESETS = ROOT / "export_presets.cfg"


def escaped(text: str) -> str:
    return text.replace("\\", "\\\\").replace('"', '\\"')


def main() -> int:
    html = HTML.read_text().rstrip("\n")
    presets = PRESETS.read_text()
    pattern = re.compile(r'^html/head_include="(?:[^"\\]|\\.)*"', re.M)
    if not pattern.search(presets):
        print("sync_web_head: html/head_include not found in export_presets.cfg", file=sys.stderr)
        return 1
    updated = pattern.sub(lambda _m: 'html/head_include="' + escaped(html) + '"', presets, count=1)
    if "--check" in sys.argv:
        if updated != presets:
            print("sync_web_head: export_presets.cfg is out of date, run python3 scripts/sync_web_head.py", file=sys.stderr)
            return 1
        return 0
    PRESETS.write_text(updated)
    return 0


if __name__ == "__main__":
    sys.exit(main())
