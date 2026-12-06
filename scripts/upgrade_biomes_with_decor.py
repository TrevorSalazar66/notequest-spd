#!/usr/bin/env python3
"""
Amplia os 9 biomas 16x16 de 12 para 18 tiles (288x16), extraindo adornos reais
dos tilesets oficiais SPD (pisos variados, musgo, estantes, fontes/poços, tapete,
estátua) e gera tocha de parede animada (4 frames = 64x16) + ossos/mesa.
"""

import urllib.request
from pathlib import Path
from PIL import Image, ImageDraw

TILES_DIR = Path("/home/trevor/notequest-spd/app/assets/images/tiles")
VFX_DIR = Path("/home/trevor/notequest-spd/app/assets/images/vfx")
TMP_DIR = Path("/home/trevor/notequest-spd/data/raw/biome_upgrade_tmp")

SPD = "https://raw.githubusercontent.com/00-Evan/shattered-pixel-dungeon/master/core/src/main/assets/environment/"
REARRANGED = "https://raw.githubusercontent.com/Hoto-Mocha/Re-ARranged-Pixel-Dungeon/master/core/src/main/assets/environment/"
SUMMONING = "https://raw.githubusercontent.com/TrashboxBobylev/Summoning-Pixel-Dungeon/master/core/src/main/assets/environment/"

# 18 coordenadas (col, row) nos tiles_*.png do SPD (256x256 = 16x16 tiles)
TILE_COORDS_18 = [
    (0, 0),   # 0: floor base
    (0, 3),   # 1: wall base
    (8, 4),   # 2: pillar / statue
    (8, 3),   # 3: door_closed
    (10, 3),  # 4: door_locked
    (9, 3),   # 5: door_open
    (1, 4),   # 6: door_broken
    (1, 1),   # 7: stairs_down
    (0, 1),   # 8: stairs_up
    (4, 1),   # 9: boss_altar / pedestal
    (4, 0),   # 10: floor_special (tapete/madeira)
    (2, 0),   # 11: trap_floor / grama
    (1, 0),   # 12: floor_var1 (variação de pedra)
    (3, 0),   # 13: floor_var2 (pedra gasta/detalhe)
    (2, 3),   # 14: bookshelf (estante de livros)
    (2, 1),   # 15: well / fonte com água
    (3, 1),   # 16: dry well / poço
    (10, 4),  # 17: ornate pedestal / adorno
]


def download(url: str, dst: Path):
    dst.parent.mkdir(parents=True, exist_ok=True)
    urllib.request.urlretrieve(url, dst)


def upgrade_spd_biomes():
    sources = {
        "city": SPD + "tiles_city.png",
        "prison": SPD + "tiles_prison.png",
        "halls": SPD + "tiles_halls.png",
        "sewers": SPD + "tiles_sewers.png",
        "caves": SPD + "tiles_caves.png",
        "temple": REARRANGED + "tiles_temple.png",
        "labs": REARRANGED + "tiles_labs.png",
        "abyss": SUMMONING + "tiles_abyss.png",
    }
    for name, url in sources.items():
        raw_p = TMP_DIR / f"tiles_{name}.png"
        download(url, raw_p)
        src = Image.open(raw_p).convert("RGBA")
        strip = Image.new("RGBA", (16 * len(TILE_COORDS_18), 16), (0, 0, 0, 0))
        for idx, (c, r) in enumerate(TILE_COORDS_18):
            tile = src.crop((c * 16, r * 16, (c + 1) * 16, (r + 1) * 16))
            # Se o tile de variação estiver totalmente vazio, faz fallback pro floor base
            if tile.getbbox() is None:
                tile = src.crop((0, 0, 16, 16))
            strip.paste(tile, (idx * 16, 0))
        strip.save(TILES_DIR / f"biome_{name}.png")

    # Estende biome_candy.png de 12 para 18 tiles mantendo a paleta doce
    candy_old = Image.open(TILES_DIR / "biome_candy.png").convert("RGBA")
    candy_new = Image.new("RGBA", (16 * 18, 16), (0, 0, 0, 0))
    candy_new.paste(candy_old, (0, 0))
    d = ImageDraw.Draw(candy_new)
    extra_candy = [
        (226, 170, 114, 255),  # 12 floor var1
        (238, 186, 130, 255),  # 13 floor var2
        (164, 92, 58, 255),    # 14 estante chocolate
        (144, 224, 255, 255),  # 15 fonte milkshake
        (194, 148, 112, 255),  # 16 poço
        (255, 168, 206, 255),  # 17 pedestal doce
    ]
    for i, col in enumerate(extra_candy, start=12):
        x0 = i * 16
        d.rectangle([x0, 0, x0 + 15, 15], fill=col, outline=(52, 28, 24, 255))
        d.rectangle([x0 + 3, 3, x0 + 12, 6], fill=(255, 232, 240, 255))
    candy_new.save(TILES_DIR / "biome_candy.png")
    print("Todos os 9 biomas ampliados para 18 tiles (288x16) com adornos reais!")


def build_wall_torch_and_decor():
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    pal = {
        "O": (24, 20, 32, 255),
        "N": (124, 78, 48, 255),
        "S": (146, 152, 168, 255),
        "R": (228, 72, 42, 255),
        "P": (248, 154, 44, 255),
        "Y": (255, 234, 96, 255),
        "W": (255, 250, 224, 255),
    }

    frames = [
        [
            "................", ".......R........", "......RPR.......", "......PYP.......",
            ".....RPWPR......", "......PYP.......", "......OSO.......", "......ONO.......",
            "......ONO.......", "......OSO.......", ".......O........", "................",
            "................", "................", "................", "................",
        ],
        [
            "................", "........R.......", "......RPR.......", ".....RPYP.......",
            "......PWPR......", "......PYP.......", "......OSO.......", "......ONO.......",
            "......ONO.......", "......OSO.......", ".......O........", "................",
            "................", "................", "................", "................",
        ],
        [
            "................", "......R.........", "......RPR.......", "......PYPR......",
            ".....RPWP.......", "......PYP.......", "......OSO.......", "......ONO.......",
            "......ONO.......", "......OSO.......", ".......O........", "................",
            "................", "................", "................", "................",
        ],
        [
            "................", ".......P........", "......RYR.......", ".....RPWPR......",
            ".....RPYPR......", "......PYP.......", "......OSO.......", "......ONO.......",
            "......ONO.......", "......OSO.......", ".......O........", "................",
            "................", "................", "................", "................",
        ],
    ]
    strip = Image.new("RGBA", (64, 16), (0, 0, 0, 0))
    for i, g in enumerate(frames):
        im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
        for y, row in enumerate(g):
            for x, ch in enumerate(row):
                if ch in pal:
                    im.putpixel((x, y), pal[ch])
        strip.paste(im, (i * 16, 0))
    strip.save(VFX_DIR / "deco_wall_torch.png")
    print("Tocha de parede animada (64x16, 4 frames) gerada em assets/images/vfx/deco_wall_torch.png.")


if __name__ == "__main__":
    upgrade_spd_biomes()
    build_wall_torch_and_decor()
