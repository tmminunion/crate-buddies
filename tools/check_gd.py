#!/usr/bin/env python3
"""Cek sintaks GDScript (parse penuh, ala gdparse) untuk semua skrip proyek atau file yang disebut.

  python3 tools/check_gd.py                 # semua scripts/ modes/ tools/*.gd
  python3 tools/check_gd.py modes/tdm/TdmLobby.gd scripts/UiTheme.gd

Butuh:  pip install "gdtoolkit==4.*"   (parser Godot 4). Ini cek SINTAKS saja, bukan tipe/nama simbol.
Exit code 1 bila ada file yang gagal di-parse.
"""
import glob
import sys

try:
    from gdtoolkit.parser import parser
except Exception as e:  # pragma: no cover
    print("gdtoolkit belum terpasang:", e)
    sys.exit(2)


def main() -> int:
    files = sys.argv[1:] or sorted(glob.glob("scripts/**/*.gd", recursive=True) + glob.glob("modes/**/*.gd", recursive=True))
    bad = 0
    for f in files:
        try:
            parser.parse(open(f, encoding="utf-8").read(), gather_metadata=False)
        except Exception as e:
            bad += 1
            msg = str(e).strip().splitlines()
            print("GAGAL", f, "|", " ".join(msg[:3])[:220])
    print(f"{len(files) - bad}/{len(files)} file lolos parse" + ("" if not bad else f", {bad} GAGAL"))
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
