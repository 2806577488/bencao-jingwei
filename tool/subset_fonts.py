#!/usr/bin/env python3
"""Subset the OFL Noto SC variable fonts for the characters used by the app.

Usage:
  python tool/subset_fonts.py --source-dir <folder with full NotoSerifSC-full.ttf
                                             and NotoSansSC-full.ttf>

The full variable fonts can be obtained from the Google Fonts repository
(ofl/notoserifsc/NotoSerifSC[wght].ttf and ofl/notosanssc/NotoSansSC[wght].ttf).
Outputs overwrite assets/fonts/NotoSerifSC.ttf and NotoSansSC.ttf.
Requires: pip install fonttools
"""
from __future__ import annotations

import argparse
import subprocess
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent


def gb2312_chars() -> set[str]:
    chars: set[str] = set()
    for hi in range(0xA1, 0xF8):
        for lo in range(0xA1, 0xFF):
            try:
                chars.add(bytes([hi, lo]).decode("gb2312"))
            except UnicodeDecodeError:
                pass
    return chars


def collect_text() -> str:
    chars = gb2312_chars()
    chars.update(chr(c) for c in range(0x20, 0x7F))
    chars.update("·—…“”‘’《》〈〉「」『』【】〔〕、。，；：？！（）～＋－×÷°①②③④✦●○■□◆◇→←↑↓")
    for path in list((ROOT / "lib").rglob("*.dart")) + list((ROOT / "assets/seed").glob("*.json")):
        chars.update(path.read_text(encoding="utf-8"))
    chars = {c for c in chars if c >= " " and c not in "\ufeff"}
    ordered = "".join(sorted(chars))
    (ROOT / "tool/font_chars.txt").write_text(ordered, encoding="utf-8")
    return ordered


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--source-dir", required=True, help="folder containing NotoSerifSC-full.ttf and NotoSansSC-full.ttf")
    args = parser.parse_args()
    source_dir = Path(args.source_dir)
    text_path = ROOT / "tool/font_chars.txt"
    text = collect_text()
    print(f"charset: {len(set(text))} characters")
    for name in ("NotoSerifSC.ttf", "NotoSansSC.ttf"):
        src = source_dir / name.replace(".ttf", "-full.ttf")
        if not src.exists():
            raise SystemExit(f"full source font missing: {src}")
        out = ROOT / "assets/fonts" / name
        subprocess.run(
            [
                sys.executable, "-m", "fontTools.subset", str(src),
                f"--text-file={text_path}", f"--output-file={out}",
                "--layout-features=*", "--name-IDs=*", "--notdef-outline",
                "--recommended-glyphs", "--no-hinting", "--desubroutinize",
            ],
            check=True,
        )
        print(f"{out.name}: {out.stat().st_size / 1024 / 1024:.2f} MiB")


if __name__ == "__main__":
    main()
