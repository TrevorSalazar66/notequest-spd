#!/usr/bin/env python3
"""Extrai todo o texto do PDF NOTEQUEST_web.pdf página a página sem truncar."""

import os
import sys
from pathlib import Path
from pypdf import PdfReader

PDF_PATH = Path("/storage/emulated/0/1pdf/RPGs/Coisinha Verde - RPG/NOTEQUEST_web.pdf")
OUT_DIR = Path("/home/trevor/notequest-spd/data/raw")
OUT_TXT = OUT_DIR / "notequest_full.txt"
OUT_LAYOUT_TXT = OUT_DIR / "notequest_layout.txt"


def extract_all():
    if not PDF_PATH.exists():
        print(f"ERRO: PDF não encontrado em {PDF_PATH}", file=sys.stderr)
        sys.exit(1)

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    reader = PdfReader(str(PDF_PATH))
    total = len(reader.pages)
    print(f"Total de páginas: {total}")

    std_parts = []
    layout_parts = []
    low_text_pages = []

    for idx, page in enumerate(reader.pages, start=1):
        text_std = page.extract_text() or ""
        try:
            text_layout = page.extract_text(extraction_mode="layout") or ""
        except TypeError:
            text_layout = text_std

        char_count = len(text_std.strip())
        if char_count < 30:
            low_text_pages.append((idx, char_count))

        header = f"\n{'=' * 60}\n=== PÁGINA {idx} DE {total} (chars: {char_count}) ===\n{'=' * 60}\n"
        std_parts.append(header + text_std.strip() + "\n")
        layout_parts.append(header + text_layout.rstrip() + "\n")

    OUT_TXT.write_text("\n".join(std_parts), encoding="utf-8")
    OUT_LAYOUT_TXT.write_text("\n".join(layout_parts), encoding="utf-8")

    print(f"Salvo padrão: {OUT_TXT} ({OUT_TXT.stat().st_size} bytes)")
    print(f"Salvo layout: {OUT_LAYOUT_TXT} ({OUT_LAYOUT_TXT.stat().st_size} bytes)")
    if low_text_pages:
        print(f"Páginas com pouco/nenhum texto (possíveis imagens/capas): {low_text_pages}")


if __name__ == "__main__":
    extract_all()
