#!/usr/bin/env python3
"""
Extrai sprites 16x16 ÚNICOS para cada Arma e cada Peça de Armadura do items.png
oficial do Shattered Pixel Dungeon (GPL-3.0) e cria os exclusivos do NoteQuest
na mesma paleta 16x16 (Pá, Picareta, Clava, Cutelo, Castiçal, Panela, Elmo,
Ombreiras, Botas).
"""

import urllib.request
from pathlib import Path
from PIL import Image

UI_DIR = Path("/home/trevor/notequest-spd/app/assets/images/ui")
TMP_ITEMS = Path("/home/trevor/notequest-spd/data/raw/spd_items_tmp.png")
ITEMS_URL = "https://raw.githubusercontent.com/00-Evan/shattered-pixel-dungeon/master/core/src/main/assets/sprites/items.png"

PAL = {
    "O": (24, 20, 32, 255),
    "W": (245, 240, 232, 255),
    "S": (158, 164, 180, 255),
    "K": (86, 92, 110, 255),
    "N": (124, 78, 48, 255),
    "L": (184, 130, 82, 255),
    "Y": (255, 218, 74, 255),
    "P": (232, 134, 42, 255),
    "R": (214, 58, 66, 255),
    "B": (76, 152, 232, 255),
}


def draw_px(grid: list[str]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(grid[:16]):
        for x, ch in enumerate(row[:16]):
            if ch in PAL:
                im.putpixel((x, y), PAL[ch])
    return im


def main():
    UI_DIR.mkdir(parents=True, exist_ok=True)
    TMP_ITEMS.parent.mkdir(parents=True, exist_ok=True)
    urllib.request.urlretrieve(ITEMS_URL, TMP_ITEMS)
    items = Image.open(TMP_ITEMS).convert("RGBA")

    # (nome_arquivo, col, row) no items.png (256x512 = 16x32 tiles de 16x16)
    slices = [
        ("equip_rapier.png", 3, 6),
        ("equip_dagger.png", 4, 6),
        ("equip_shortsword.png", 8, 6),
        ("equip_axe.png", 9, 6),
        ("equip_spear.png", 10, 6),
        ("equip_staff.png", 11, 6),
        ("equip_sword.png", 0, 7),
        ("equip_mace.png", 1, 7),
        ("equip_scimitar.png", 2, 7),
        ("equip_claw.png", 4, 7),
        ("equip_whip.png", 5, 7),
        ("equip_longsword.png", 8, 7),
        ("equip_battleaxe.png", 9, 7),
        ("equip_greatsword.png", 0, 8),
        ("equip_hammer.png", 1, 8),
        ("equip_glaive.png", 2, 8),
        ("equip_greataxe.png", 3, 8),
        ("equip_bracers.png", 5, 8),
        ("equip_scythe.png", 6, 8),
        ("equip_chestplate.png", 4, 11),
        ("equip_ring.png", 0, 14),
    ]

    for name, c, r in slices:
        tile = items.crop((c * 16, r * 16, (c + 1) * 16, (r + 1) * 16))
        tile.save(UI_DIR / name)

    # Peças de armadura & armas exclusivas do NoteQuest em 16x16 (paleta SPD)
    custom = {
        "equip_helmet.png": [
            "................", ".....OOOOOO.....", "...OOKSSSSKOO...", "..OKSSWWWWSSKO..", "..OKSSSSSSSSKO..", "..OKSSKKKKSSKO..", "..OKSOKOOOKSKO..", "..OKSOKOOOKSKO..", "..OKSSKKKKSSKO..", "...OKSSSSSSKO...", "....OOKKKKOO....", "......OOOO......", "................", "................", "................", "................",
        ],
        "equip_pauldrons.png": [
            "................", "................", "..OOOO....OOOO..", ".OKSSKO..OKSSKO.", "OKSWWSKOOKSWWSKO", "OKSSSSKOOKSSSSKO", "OKKKKKKOOKKKKKKO", ".OKSSKO..OKSSKO.", "..OOOO....OOOO..", "................", "................", "................", "................", "................", "................", "................",
        ],
        "equip_boots.png": [
            "................", "................", "...OOOO..OOOO...", "...ONNO..ONNO...", "...OLLNO.OLLNO..", "...ONNNO.ONNNO..", "...ONNNO.ONNNO..", "..OONNNOOONNNO..", ".ONNNNNNONNNNNO.", ".OLLLLLLOLLLLLO.", ".OOOOOOOOOOOOOO.", "................", "................", "................", "................", "................",
        ],
        "equip_shovel.png": [
            "............OO..", "...........ONNO.", "..........ONNO..", ".........ONNO...", "........ONNO....", ".......ONNO.....", "......ONNO......", "....OOKKO.......", "...OKSSKO.......", "..OKSWWSKO......", "..OKSSSSKO......", "...OKSSKO.......", "....OOKO........", ".....OO.........", "................", "................",
        ],
        "equip_pickaxe.png": [
            "................", "......OOOOOO....", "....OOKSSSSKO...", "...OKSWWSSSKSO..", "..OKSO..OOKSSKO.", "..OO.....ONNOKO.", "........ONNO.OO.", ".......ONNO.....", "......ONNO......", ".....ONNO.......", "....ONNO........", "...ONNO.........", "..ONNO..........", "..OO............", "................", "................",
        ],
        "equip_club.png": [
            "................", "..........OOO...", ".........OLLLO..", "........OLLNLLO.", ".......OLLNNLO..", "......OLLNNLO...", ".....ONNNNO.....", "....ONNNO.......", "...ONNNO........", "..ONNO..........", "..OO............", "................", "................", "................", "................", "................",
        ],
        "equip_cleaver.png": [
            "................", "......OOOOOO....", ".....OKWWWWKO...", "....OKWSSSSSKO..", "....OKSSSSSSKO..", "....OKSSOOSSKO..", "....OKSSSSSSKO..", ".....OOKKKKKO...", "......ONNO......", ".....ONNO.......", "....ONNO........", "...ONNO.........", "...OO...........", "................", "................", "................",
        ],
        "equip_candlestick.png": [
            ".......P........", "......PYP.......", ".......W........", "......OWO.......", "......OWO.......", ".....OYYYO......", "......OYO.......", "......OYO.......", "......OYO.......", ".....OYYYO......", "....OYYYYYO.....", "....OOOOOOO.....", "................", "................", "................", "................",
        ],
        "equip_pan.png": [
            "................", "................", "....OOOOOO......", "..OOKKKKKKOO....", ".OKKSSSSSSKKO...", ".OKSSWWWWSSKO...", ".OKSSSSSSSSKO...", "..OOKKKKKKOO....", "....OOOOOOKKO...", "..........OKKO..", "...........OKKO.", "............OO..", "................", "................", "................", "................",
        ],
    }

    for name, grid in custom.items():
        draw_px(grid).save(UI_DIR / name)

    TMP_ITEMS.unlink(missing_ok=True)
    print(f"Extraídos {len(slices)} sprites únicos do SPD + {len(custom)} exclusivos NoteQuest = {len(slices) + len(custom)} ícones únicos de equipamento!")


if __name__ == "__main__":
    main()
