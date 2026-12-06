#!/usr/bin/env python3
"""
Gera presets únicos de salas e corredores (24 por categoria x 3 andares x 15 masmorras)
em formato ASCII compacto, 100% validados por BFS para garantir passagem livre
entre todas as 4 bordas (N/S/L/O) e zero duplicatas dentro de cada (masmorra, andar, categoria).

Legenda ASCII:
  '.' = piso base
  ',' = tapete / piso especial
  '#' = divisória interna / alcova
  'P' = pilar / estátua
  'B' = estante de livros / prateleira
  'F' = fonte / poço / caldeirão
  'A' = pedestal / altar / mesa
"""

import json
import random
from collections import deque
from pathlib import Path

ROOT = Path("/home/trevor/notequest-spd")
OUT_DATA = ROOT / "data" / "json" / "room_presets.json"
OUT_APP = ROOT / "app" / "assets" / "data" / "room_presets.json"

CATEGORIES = {
    "corridor": (7, 3),
    "small_room": (3, 3),
    "medium_room": (5, 5),
    "long_room": (7, 5),
    "large_hall": (7, 7),
}

# Perfil de mobília/adornos por tipo de masmorra (pesos temáticos)
DUNGEON_THEMES = {
    "palacio": {"floor": [",", "."], "props": ["B", "P", "A", ","], "walls": True},
    "cripta": {"floor": [".", "."], "props": ["A", "P", "#", "."], "walls": True},
    "tumba": {"floor": [".", ","], "props": ["A", "P", "#", ","], "walls": True},
    "santuario": {"floor": [",", "."], "props": ["A", "F", "P", ","], "walls": False},
    "templo": {"floor": [",", "."], "props": ["P", "A", "F", ","], "walls": True},
    "calabouco": {"floor": [".", "."], "props": ["#", "P", "F", "A"], "walls": True},
    "esgotos": {"floor": [".", "."], "props": ["F", "P", "#", "."], "walls": True},
    "cidadela_dos_anoes": {"floor": [",", "."], "props": ["P", "A", "#", ","], "walls": True},
    "piramide": {"floor": [",", "."], "props": ["A", "P", "#", ","], "walls": True},
    "zigurate": {"floor": [",", "."], "props": ["P", "A", "F", ","], "walls": True},
    "laboratorio": {"floor": [".", ","], "props": ["B", "F", "A", "#"], "walls": True},
    "necropole": {"floor": [".", "."], "props": ["A", "P", "#", "B"], "walls": True},
    "entranhas": {"floor": [".", ","], "props": ["F", "P", "#", ","], "walls": True},
    "mega_masmorra": {"floor": [".", ","], "props": ["P", "A", "B", "#"], "walls": True},
    "caverna": {"floor": [".", "."], "props": ["P", "F", "#", "."], "walls": True},
}

WALKABLE = {".", ","}


def is_connected(grid: list[list[str]], w: int, h: int) -> bool:
    """Garante via BFS que os 4 pontos médios das bordas (portas N/S/L/O) estão livres e conectados."""
    anchors = [
        (w // 2, 0),
        (w // 2, h - 1),
        (0, h // 2),
        (w - 1, h // 2),
    ]
    for ax, ay in anchors:
        if grid[ay][ax] not in WALKABLE:
            return False

    visited = {anchors[0]}
    q = deque([anchors[0]])
    while q:
        x, y = q.popleft()
        for dx, dy in ((0, -1), (0, 1), (-1, 0), (1, 0)):
            nx, ny = x + dx, y + dy
            if 0 <= nx < w and 0 <= ny < h and (nx, ny) not in visited:
                if grid[ny][nx] in WALKABLE:
                    visited.add((nx, ny))
                    q.append((nx, ny))

    return all(a in visited for a in anchors)


def make_candidate(w: int, h: int, theme: dict, floor_num: int, rng: random.Random) -> list[list[str]]:
    grid = [["." for _ in range(w)] for _ in range(h)]
    anchors = {(w // 2, 0), (w // 2, h - 1), (0, h // 2), (w - 1, h // 2)}

    # 1. Padrão de tapete / piso especial (',')
    carpet_mode = rng.randint(0, 5)
    if carpet_mode == 1:
        # Tapete central
        for y in range(1, h - 1):
            for x in range(1, w - 1):
                grid[y][x] = ","
    elif carpet_mode == 2:
        # Cruz processional ligando as portas
        for x in range(w):
            grid[h // 2][x] = ","
        for y in range(h):
            grid[y][w // 2] = ","
    elif carpet_mode == 3:
        # Borda decorada
        for x in range(w):
            grid[0][x] = ","
            grid[h - 1][x] = ","
    elif carpet_mode == 4:
        # Xadrez sutil
        for y in range(h):
            for x in range(w):
                if (x + y) % 2 == 0:
                    grid[y][x] = ","
    elif carpet_mode == 5:
        # Faixa longitudinal
        for x in range(w):
            grid[h // 2][x] = ","

    # 2. Mobília / pilares / divisórias (densidade cresce levemente por andar 1 -> 3)
    props = theme["props"]
    density = min(w * h // 3, 1 + floor_num + rng.randint(0, max(1, (w * h) // 7)))
    symmetric = rng.random() < 0.65

    placed = 0
    for _ in range(density * 3):
        if placed >= density:
            break
        x = rng.randint(0, w - 1)
        y = rng.randint(0, h - 1)
        if (x, y) in anchors:
            continue
        # Evita bloquear imediatamente o centro de uma sala 3x3 se já houver obstáculos
        if w == 3 and h == 3 and (x, y) == (1, 1):
            continue
        ch = rng.choice(props)
        if ch == "#" and not theme["walls"]:
            ch = "P"

        # Aplica com simetria opcional (dá aspecto arquitetônico real de dungeon!)
        targets = [(x, y)]
        if symmetric:
            mx, my = w - 1 - x, h - 1 - y
            if (mx, my) not in anchors:
                targets.append((mx, my))

        old_vals = [(tx, ty, grid[ty][tx]) for tx, ty in targets]
        for tx, ty in targets:
            grid[ty][tx] = ch

        if is_connected(grid, w, h):
            placed += 1
        else:
            for tx, ty, ov in old_vals:
                grid[ty][tx] = ov

    return grid


def generate_all():
    rng = random.Random(20260425)
    presets_by_dungeon = {}
    total_presets = 0

    for dungeon_id, theme in DUNGEON_THEMES.items():
        floors_obj = {}
        for floor_num in (1, 2, 3):
            cats_obj = {}
            for cat, (w, h) in CATEGORIES.items():
                seen = set()
                cat_list = []
                attempts = 0
                while len(cat_list) < 24 and attempts < 4000:
                    attempts += 1
                    g = make_candidate(w, h, theme, floor_num, rng)
                    rows = ["".join(r) for r in g]
                    sig = "|".join(rows)
                    if sig in seen:
                        continue
                    seen.add(sig)
                    cat_list.append(rows)
                assert len(cat_list) == 24, f"Falha ao gerar 24 presets únicos para {dungeon_id} F{floor_num} {cat}: {len(cat_list)}"
                cats_obj[cat] = cat_list
                total_presets += len(cat_list)
            floors_obj[str(floor_num)] = cats_obj
        presets_by_dungeon[dungeon_id] = floors_obj

    payload = {
        "schema_version": "1.0.0",
        "presets_per_category": 24,
        "floors": 3,
        "legend": {
            ".": "floor",
            ",": "floorSpecial",
            "#": "wall",
            "P": "pillar",
            "B": "bookshelf",
            "F": "fountain",
            "A": "pedestal",
        },
        "dungeons": presets_by_dungeon,
    }

    text = json.dumps(payload, ensure_ascii=False, separators=(",", ":"))
    OUT_DATA.write_text(text, encoding="utf-8")
    OUT_APP.write_text(text, encoding="utf-8")
    print(f"Gerados {total_presets} presets únicos (15 masmorras x 3 andares x 5 categorias x 24 presets)!")
    print(f"Tamanho compactado: {OUT_APP.stat().st_size / 1024:.1f} KB")


if __name__ == "__main__":
    generate_all()
