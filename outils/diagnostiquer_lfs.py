#!/usr/bin/env python3
"""Repère les pointeurs Git LFS non matérialisés dans un projet LIFE."""
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
EXTENSIONS = {".glb", ".res", ".png", ".jpg", ".jpeg", ".hdr", ".webp", ".ttf", ".ogg", ".wav", ".scn", ".bin"}
MARKER = b"version https://git-lfs.github.com/spec/v1"

found = []
for path in ROOT.rglob("*"):
    if not path.is_file() or path.suffix.lower() not in EXTENSIONS:
        continue
    try:
        head = path.read_bytes()[:256]
    except OSError:
        continue
    if MARKER in head:
        lines = head.decode("utf-8", errors="replace").splitlines()
        oid = next((line.split("sha256:", 1)[1] for line in lines if line.startswith("oid sha256:")), "inconnu")
        size = next((line.split("size ", 1)[1] for line in lines if line.startswith("size ")), "inconnue")
        found.append((path.relative_to(ROOT), size, oid))

print(f"{len(found)} pointeur(s) Git LFS non matérialisé(s)")
for path, size, oid in found:
    print(f"{path}\t{size} octets\tsha256:{oid}")
