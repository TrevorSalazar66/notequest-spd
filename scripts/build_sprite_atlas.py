#!/usr/bin/env python3
"""
Normaliza os tilesets e sprites open-source do Shattered Pixel Dungeon (GPLv3)
para sprites 16x16 padronizados e gera ícones/variações pixel art na mesma paleta.
"""

from pathlib import Path
from PIL import Image, ImageEnhance

RAW_DIR = Path("/home/trevor/notequest-spd/app/assets/images/raw")
OUT_ROOT = Path("/home/trevor/notequest-spd/app/assets/images")
TILES_DIR = OUT_ROOT / "tiles"
SPRITES_DIR = OUT_ROOT / "sprites"
UI_DIR = OUT_ROOT / "ui"


def crop_tile(im: Image.Image, col: int, row: int, size: int = 16) -> Image.Image:
    return im.crop((col * size, row * size, (col + 1) * size, (row + 1) * size)).convert("RGBA")


def build_biomes():
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    # Coordenadas padronizadas (col, row) nos tiles_*.png do SPD (256x256 = 16x16 tiles)
    tile_coords = [
        (0, 0),   # 0: floor
        (0, 3),   # 1: wall
        (8, 4),   # 2: pillar / statue
        (8, 3),   # 3: door_closed
        (10, 3),  # 4: door_locked
        (9, 3),   # 5: door_open
        (1, 4),   # 6: door_broken (barricade/debris)
        (1, 1),   # 7: stairs_down
        (0, 1),   # 8: stairs_up
        (4, 1),   # 9: boss_altar / pedestal
        (4, 0),   # 10: floor_alt
        (2, 0),   # 11: trap_floor
    ]

    for biome in ["city", "prison", "halls", "sewers", "caves"]:
        src = Image.open(RAW_DIR / f"tiles_{biome}.png").convert("RGBA")
        strip = Image.new("RGBA", (16 * len(tile_coords), 16), (0, 0, 0, 0))
        for idx, (c, r) in enumerate(tile_coords):
            tile = crop_tile(src, c, r, 16)
            strip.paste(tile, (idx * 16, 0))
        strip.save(TILES_DIR / f"biome_{biome}.png")
    print("Biomas padronizados gerados (5 strips 192x16).")


def extract_first_frame_16x16(src_path: Path, frame_w: int, frame_h: int) -> Image.Image:
    im = Image.open(src_path).convert("RGBA")
    frame = im.crop((0, 0, frame_w, frame_h))
    # Remove bordas totalmente transparentes e centraliza num canvas 16x16 padronizado
    bbox = frame.getbbox()
    if bbox:
        cropped = frame.crop(bbox)
    else:
        cropped = frame
    cw, ch = cropped.size
    if cw > 16 or ch > 16:
        scale = min(16 / cw, 16 / ch)
        cropped = cropped.resize(
            (max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))),
            Image.Resampling.NEAREST,
        )
        cw, ch = cropped.size
    out = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    ox = (16 - cw) // 2
    oy = 16 - ch  # alinha pelos pés
    out.paste(cropped, (ox, oy), cropped)
    return out


def build_entities():
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    # (arquivo_raw, nome_saida, frame_w, frame_h)
    specs = [
        ("warrior.png", "hero_warrior.png", 12, 15),
        ("mage.png", "hero_mage.png", 12, 15),
        ("rogue.png", "hero_rogue.png", 12, 15),
        ("rat.png", "mob_rat.png", 16, 15),
        ("gnoll.png", "mob_gnoll.png", 12, 15),
        ("brute.png", "mob_brute.png", 12, 16),
        ("skeleton.png", "mob_skeleton.png", 12, 15),
        ("bat.png", "mob_bat.png", 15, 15),
        ("spinner.png", "mob_spider.png", 16, 16),
        ("golem.png", "mob_golem.png", 17, 19),
        ("slime.png", "mob_slime.png", 14, 12),
        ("ghoul.png", "mob_ghoul.png", 12, 14),
        ("ghost.png", "mob_ghost.png", 14, 15),
        ("imp.png", "mob_imp.png", 12, 14),
        ("snake.png", "mob_snake.png", 12, 11),
        ("scorpio.png", "mob_scorpio.png", 18, 17),
        ("statue.png", "mob_statue.png", 12, 15),
        ("necromancer.png", "mob_necromancer.png", 16, 16),
        ("king.png", "mob_boss.png", 16, 16),
        ("fungal_core.png", "mob_fungus.png", 16, 16),
        ("elemental.png", "mob_elemental.png", 12, 14),
    ]
    for raw_name, out_name, fw, fh in specs:
        sprite = extract_first_frame_16x16(RAW_DIR / raw_name, fw, fh)
        sprite.save(SPRITES_DIR / out_name)
    print(f"Sprites de heróis e monstros normalizados ({len(specs)} arquivos 16x16).")


def draw_pixel_icon(pixels: list[str], palette: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(pixels):
        for x, ch in enumerate(row):
            if ch in palette:
                im.putpixel((x, y), palette[ch])
    return im


def build_items_and_ui():
    UI_DIR.mkdir(parents=True, exist_ok=True)
    items = Image.open(RAW_DIR / "items.png").convert("RGBA")

    item_slices = {
        "item_coin.png": (2, 1),
        "item_chest.png": (4, 2),
        "item_torch.png": (3, 3),
        "item_key.png": (7, 3),
        "item_sword.png": (0, 6),
        "item_armor.png": (2, 11),
        "item_scroll.png": (0, 19),
        "item_potion.png": (0, 22),
        "item_bag.png": (1, 30),
    }
    for name, (c, r) in item_slices.items():
        tile = crop_tile(items, c, r, 16)
        tile.save(UI_DIR / name)

    # Baú aberto (versão escurecida/aberta coerente com a paleta)
    chest = Image.open(UI_DIR / "item_chest.png").convert("RGBA")
    chest_opened = ImageEnhance.Brightness(chest).enhance(0.45)
    chest_opened.save(UI_DIR / "item_chest_opened.png")

    # Ícones 16x16 gerados na paleta SPD (sem emojis!)
    heart_px = [
        "................",
        "................",
        "...OOO....OOO...",
        "..ORRRRO.ORRRRO.",
        ".ORWWWRRORRRRRRO",
        ".ORWWRRRRRRRRRRO",
        ".ORRRRRRRRRRRDRO",
        "..ORRRRRRRRRDRO.",
        "...ORRRRRRRDRO..",
        "....ORRRRRDRO...",
        ".....ORRRDRO....",
        "......ORRDRO....",
        ".......ORDO.....",
        "........OO......",
        "................",
        "................",
    ]
    heart_pal = {
        "O": (38, 12, 18, 255),
        "R": (214, 48, 59, 255),
        "D": (148, 24, 38, 255),
        "W": (255, 175, 180, 255),
    }
    draw_pixel_icon(heart_px, heart_pal).save(UI_DIR / "ui_heart.png")

    skull_px = [
        "................",
        ".....OOOOOO.....",
        "...OOWWWWWWO....",
        "..OWWWWWWWWWO...",
        "..OWWWWWWWWDWO..",
        "..OWWOOOWWOOOW..",
        "..OWWOOOWWOOOW..",
        "..OWWWWWWWWDWO..",
        "...OWWWOWWWDO...",
        "....OWWWWWDO....",
        "....OWOWOWDO....",
        ".....OOOOOO.....",
        "................",
        "................",
        "................",
        "................",
    ]
    skull_pal = {
        "O": (28, 24, 34, 255),
        "W": (232, 224, 210, 255),
        "D": (166, 156, 144, 255),
    }
    draw_pixel_icon(skull_px, skull_pal).save(UI_DIR / "ui_skull.png")

    # Contact sheet de conferência visual
    all_imgs = sorted(list(SPRITES_DIR.glob("*.png")) + list(UI_DIR.glob("*.png")))
    cols = 8
    rows = (len(all_imgs) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 20, rows * 20), (24, 20, 32, 255))
    for i, p in enumerate(all_imgs):
        im = Image.open(p).convert("RGBA")
        sheet.paste(im, ((i % cols) * 20 + 2, (i // cols) * 20 + 2), im)
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.Resampling.NEAREST).save(
        Path("/home/trevor/notequest-spd/data/raw/sprites_preview.png")
    )
    print(f"Itens e UI gerados ({len(item_slices) + 3} arquivos 16x16) + preview salvo.")


if __name__ == "__main__":
    build_biomes()
    build_entities()
    build_items_and_ui()
