#!/usr/bin/env python3
"""
Fase 2 de Assets:
1. Baixa 25 sprites CC0 Public Domain do Dungeon Crawl Stone Soup (crawl/crawl)
   e normaliza para 16x16 nítido compatível com o padrão SPD.
2. Corrige recorte de frame em boss_demonio.png e boss_morte.png.
3. Cria sob medida em 16x16 (paleta SPD) APENAS os 10 sprites 100% exclusivos
   do NoteQuest que não existem em nenhum pacote open-source.
"""

import urllib.request
from pathlib import Path
from PIL import Image

SPRITES_DIR = Path("/home/trevor/notequest-spd/app/assets/images/sprites")
TMP_DIR = Path("/home/trevor/notequest-spd/data/raw/cc0_tmp")
DCSS = "https://raw.githubusercontent.com/crawl/crawl/master/"
SUMMONING = "https://raw.githubusercontent.com/TrashboxBobylev/Summoning-Pixel-Dungeon/master/core/src/main/assets/"
REMIXED = "https://raw.githubusercontent.com/NYRDS/remixed-dungeon/master/RemixedDungeon/src/main/assets/"


def download(url: str, dst: Path):
    dst.parent.mkdir(parents=True, exist_ok=True)
    urllib.request.urlretrieve(url, dst)


def normalize_to_16x16(src: Path, crop_box=None) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    if crop_box:
        im = im.crop(crop_box)
    bbox = im.getbbox()
    cropped = im.crop(bbox) if bbox else im
    cw, ch = cropped.size
    if cw > 16 or ch > 16:
        scale = min(16 / cw, 16 / ch)
        nw = max(1, int(round(cw * scale)))
        nh = max(1, int(round(ch * scale)))
        # Downscale com BOX para preservar cores e depois binariza alpha para pixel art nítida
        resized = cropped.resize((nw, nh), Image.Resampling.BOX)
        px = resized.load()
        for y in range(nh):
            for x in range(nw):
                r, g, b, a = px[x, y]
                px[x, y] = (r, g, b, 255 if a >= 110 else 0)
        cropped = resized
        cw, ch = cropped.size
    out = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    out.paste(cropped, ((16 - cw) // 2, 16 - ch), cropped)
    return out


def fetch_dcss_cc0():
    catalog = [
        # Raças básicas & expandidas
        ("crawl-ref/source/rltiles/mon/humanoids/spriggans/spriggan.png", "race_fada.png"),
        ("crawl-ref/source/rltiles/mon/humanoids/halfling.png", "race_pequenino.png"),
        ("crawl-ref/source/rltiles/player/base/gnome_f.png", "race_gnomo.png"),
        ("crawl-ref/source/rltiles/mon/demihumanoids/tengu.png", "race_corvino.png"),
        ("crawl-ref/source/rltiles/mon/animals/skyshark.png", "race_sharkin.png"),
        ("crawl-ref/source/rltiles/mon/demihumanoids/taurs/centaur-melee.png", "race_centauro.png"),
        ("crawl-ref/source/rltiles/mon/fungi_plants/wandering_mushroom.png", "race_fungoide.png"),
        ("crawl-ref/source/rltiles/mon/humanoids/orcs/orc.png", "mob_orc.png"),
        ("crawl-ref/source/rltiles/mon/humanoids/goblin.png", "mob_goblin.png"),
        ("crawl-ref/source/rltiles/mon/humanoids/ogre.png", "mob_ogro.png"),
        # Monstros & Chefes
        ("crawl-ref/source/rltiles/mon/demihumanoids/minotaur.png", "mob_minotauro.png"),
        ("crawl-ref/source/rltiles/mon/nonliving/gargoyle.png", "mob_gargula.png"),
        ("crawl-ref/source/rltiles/mon/demihumanoids/naga/naga.png", "boss_medusa.png"),
        ("crawl-ref/source/rltiles/mon/nonliving/mannequins/mannequin_mummy.png", "mob_mumia.png"),
        ("crawl-ref/source/rltiles/mon/dragons/fire_dragon.png", "boss_dragao.png"),
        ("crawl-ref/source/rltiles/mon/dragons/wyvern.png", "mob_wyvern.png"),
        ("crawl-ref/source/rltiles/mon/humanoids/deep_troll.png", "mob_troll.png"),
        ("crawl-ref/source/rltiles/mon/animals/hell_hound.png", "boss_cao_infernal.png"),
        ("crawl-ref/source/rltiles/mon/aquatic/kraken_head.png", "boss_kraken.png"),
        ("crawl-ref/source/rltiles/mon/animals/crocodile.png", "mob_crocodilo.png"),
        ("crawl-ref/source/rltiles/mon/undead/death_scarab.png", "mob_escaravelho.png"),
        ("crawl-ref/source/rltiles/mon/animals/giant_cockroach.png", "mob_barata.png"),
        # Animais & Montarias
        ("crawl-ref/source/rltiles/mon/animals/raven.png", "animal_corvo.png"),
        ("crawl-ref/source/rltiles/mon/animals/polar_bear.png", "animal_urso_polar.png"),
        ("crawl-ref/source/rltiles/mon/animals/elephant.png", "mount_mamute.png"),
    ]
    ok = 0
    for rel, out_name in catalog:
        raw_p = TMP_DIR / out_name
        download(DCSS + rel, raw_p)
        normalize_to_16x16(raw_p).save(SPRITES_DIR / out_name)
        ok += 1
    print(f"DCSS CC0 baixados e normalizados: {ok}/{len(catalog)}.")


def fix_spd_crops():
    # Corrige recorte exato do frame 0 de boss_demonio (12px) e boss_morte (12px)
    p1 = TMP_DIR / "fix_demon.png"
    download(SUMMONING + "sprites/demon.png", p1)
    normalize_to_16x16(p1, crop_box=(0, 0, 12, 16)).save(SPRITES_DIR / "boss_demonio.png")

    p2 = TMP_DIR / "fix_death.png"
    download(REMIXED + "mobs/death_knight.png", p2)
    normalize_to_16x16(p2, crop_box=(0, 0, 12, 16)).save(SPRITES_DIR / "boss_morte.png")
    print("Recortes de boss_demonio.png e boss_morte.png corrigidos.")


def draw_px(grid: list[str], pal: dict[str, tuple[int, int, int, int]]) -> Image.Image:
    im = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    for y, row in enumerate(grid):
        for x, ch in enumerate(row):
            if ch in pal:
                im.putpixel((x, y), pal[ch])
    return im


def create_notequest_exclusives():
    # Paleta base SPD (contorno escuro #1A1622 + sombreamento em 2-3 tons)
    O = (26, 22, 34, 255)
    W = (242, 238, 228, 255)
    Y = (255, 222, 74, 255)
    G = (166, 232, 92, 255)
    D = (68, 138, 62, 255)
    B = (122, 78, 48, 255)
    L = (176, 120, 72, 255)
    S = (140, 146, 162, 255)
    K = (86, 92, 108, 255)
    R = (214, 62, 72, 255)
    P = (232, 124, 42, 255)
    Q = (168, 76, 24, 255)
    C = (255, 196, 206, 255)

    exclusives = {
        # 1. Vagalóide (insetoide bioluminescente)
        "race_vagaloide.png": (
            [
                ".....O....O.....",
                "......O..O......",
                ".....OOOOOO.....",
                "....ODDDDDDO....",
                "...ODWODDWODO...",
                "....ODDDDDDO....",
                "..O..OOOOOO..O..",
                ".OYO.OYYYYO.OYO.",
                ".OYO.OYWWYO.OYO.",
                "..OO.OYYYYO.OO..",
                ".....ODGGDO.....",
                ".....ODGGDO.....",
                ".....OO..OO.....",
                "....OD....DO....",
                "....OO....OO....",
                "................",
            ],
            {"O": O, "D": D, "W": W, "Y": Y, "G": G},
        ),
        # 2. Rinoceróide (guerreiro rinoceronte com chifre)
        "race_rinoceroide.png": (
            [
                "...........OO...",
                "..........OWO...",
                "....OOOOOOOWO...",
                "...OSSSSSSSSO...",
                "..OSWOKSSSSSO...",
                "..OSSSSSSSSKO...",
                "...OOKKKKKOO....",
                "...OBBBBBBBBO...",
                "..OBBSSSSSSBO...",
                "..OBBBBBBBBBO...",
                "...OOKKKKKOO....",
                "....OKK..KKO....",
                "....OKK..KKO....",
                "...OOK....KOO...",
                "...OOO....OOO...",
                "................",
            ],
            {"O": O, "W": W, "S": S, "K": K, "B": B},
        ),
        # 3. Aboboróide (cabeça de abóbora)
        "race_aboboroide.png": (
            [
                ".......OO.......",
                "......ODDO......",
                "....OOOOOOOO....",
                "...OPQPPQPPQO...",
                "..OPQPYPPYPPQO..",
                "..OPQPPPPPPPQO..",
                "..OPQPOOOOPPQO..",
                "...OPQPPPPPQO...",
                "....OOOOOOOO....",
                "....ODDDDDDO....",
                "...ODDDGGDDDO...",
                "....ODDDDDDO....",
                ".....OO..OO.....",
                "....OB....BO....",
                "....OO....OO....",
                "................",
            ],
            {"O": O, "D": D, "G": G, "P": P, "Q": Q, "Y": Y, "B": B},
        ),
        # 4. Samambro (ser planta/samambaia)
        "race_samambro.png": (
            [
                "..OO..OOOO..OO..",
                ".OGGOOGGGGOOGGO.",
                "..OGGDGGGGDGGO..",
                "...OOGGGGGGOO...",
                "...OGDWGGWDGO...",
                "....OGGGGGGO....",
                "..OOGDDDDDGGOO..",
                ".OGGDGGGGGGDGGO.",
                "..OO.ODDDDO.OO..",
                ".....ODGGDO.....",
                ".....ODDDDO.....",
                ".....OO..OO.....",
                "....OD....DO....",
                "....OB....BO....",
                "....OO....OO....",
                "................",
            ],
            {"O": O, "G": G, "D": D, "W": W, "B": B},
        ),
        # 5. Patovsky (pato guerreiro)
        "race_patovsky.png": (
            [
                ".....OOOOOO.....",
                "....OWWWWWWO....",
                "...OWWWOOWWWOO..",
                "...OWWWWWWWPPPO.",
                "...OWWWWWWPPPPO.",
                "....OWWWWWOOOO..",
                ".....OOOOOO.....",
                "...ORRRRRRRRO...",
                "..ORWWWRRWWWR...",
                "..ORRRRRRRRRO...",
                "....ORRRRRRO....",
                ".....OO..OO.....",
                ".....OP..PO.....",
                "....OPP..PPO....",
                "....OOO..OOO....",
                "................",
            ],
            {"O": O, "W": W, "P": P, "R": R},
        ),
        # 6. Pandakhan (panda conquistador)
        "race_pandakhan.png": (
            [
                "...OO......OO...",
                "..OKKO....OKKO..",
                "..OKOOOOOOOOOK..",
                "..OWWWWWWWWWWO..",
                "..OWKKOWWOKKWO..",
                "..OWKWWOWWWKWO..",
                "...OWWWKKWWWO...",
                "....OOOOOOOO....",
                "..ORRRRRRRRRRO..",
                "..ORYRRRRRRYRO..",
                "..OKKRRRRRRKKO..",
                "...OOKKKKKKOO...",
                "....OKK..KKO....",
                "...OOK....KOO...",
                "...OOO....OOO...",
                "................",
            ],
            {"O": O, "K": K, "W": W, "R": R, "Y": Y},
        ),
        # 7. Cadeira Viva (Laboratório)
        "mob_cadeira_viva.png": (
            [
                "....OO....OO....",
                "....OBOOOOOBO...",
                "....OBLLLLBO....",
                "....OBLRLRBO....",
                "....OBLLLLBO....",
                "....OBOOOOOBO...",
                "....OB....BO....",
                "...OOBBBBBBOO...",
                "..OLLLLLLLLLLO..",
                "..OBBBBBBBBBBO..",
                "..OBO......OBO..",
                "..OBO......OBO..",
                "..OBO......OBO..",
                "..OBO......OBO..",
                "..OOO......OOO..",
                "................",
            ],
            {"O": O, "B": B, "L": L, "R": R},
        ),
        # 8. Glóbulo Branco com Alabarda (Entranhas)
        "mob_globulo_branco.png": (
            [
                "............OO..",
                "...........OSSO.",
                "....OOOOOO..OSO.",
                "...OWWWWWWO..OB.",
                "..OWWSSSSWWO.OB.",
                "..OWOOWWOOWO.OB.",
                "..OWWWWWWWWO.OB.",
                "..OWWSSSSWWOOBO.",
                "...OWWWWWWWOBO..",
                "...OWWSSSSWO.O..",
                "....OWWWWWWO....",
                ".....OO..OO.....",
                "....OW....WO....",
                "....OO....OO....",
                "................",
                "................",
            ],
            {"O": O, "W": W, "S": S, "B": B},
        ),
        # 9. Bolo de Aniversário Mal Digerido (Entranhas)
        "mob_bolo_mal_digerido.png": (
            [
                ".....OY..YO.....",
                ".....OR..RO.....",
                ".....OW..WO.....",
                "...OOOOOOOOOO...",
                "..OCCCCCCCCCCO..",
                ".OCWCCWCCWCCWCO.",
                ".OCCCCCCCCCCCCO.",
                ".OGGGGGGGGGGGGO.",
                ".OBBBOOBBBOOBBO.",
                ".OBBBRRBBBRRBBO.",
                ".OGGGGGGGGGGGGO.",
                ".OBBBBBBBBBBBBO.",
                "..OOOOOOOOOOOO..",
                "..OG..OGG..GO...",
                "...O...OO...O...",
                "................",
            ],
            {"O": O, "Y": Y, "R": R, "W": W, "C": C, "G": G, "B": B},
        ),
        # 10. Marshminion (Mundo dos Doces)
        "mob_marshminion.png": (
            [
                "................",
                "....OOOOOOOO....",
                "...OWWWWWWWWO...",
                "..OWWWWWWWWWWO..",
                "..OWWCCCCCCWWO..",
                "..OWWOOWWOOWWO..",
                "..OWWWWWWWWWWO..",
                "..OWWWCCCCWWWO..",
                "..OWWWWWWWWWWO..",
                "...OWWWWWWWWO...",
                "....OOOOOOOO....",
                ".....OO..OO.....",
                "....OC....CO....",
                "....OO....OO....",
                "................",
                "................",
            ],
            {"O": O, "W": W, "C": C},
        ),
    }

    for fname, (grid, pal) in exclusives.items():
        draw_px(grid, pal).save(SPRITES_DIR / fname)
    print(f"Sprites 100% exclusivos do NoteQuest criados na paleta SPD: {len(exclusives)}.")


def build_wave2_preview():
    new_names = [
        "race_fada.png", "race_pequenino.png", "race_gnomo.png", "race_corvino.png",
        "race_sharkin.png", "race_centauro.png", "race_fungoide.png", "mob_orc.png",
        "mob_goblin.png", "mob_ogro.png", "mob_minotauro.png", "mob_gargula.png",
        "boss_medusa.png", "mob_mumia.png", "boss_dragao.png", "mob_wyvern.png",
        "mob_troll.png", "boss_cao_infernal.png", "boss_kraken.png", "mob_crocodilo.png",
        "mob_escaravelho.png", "mob_barata.png", "animal_corvo.png", "animal_urso_polar.png",
        "mount_mamute.png", "boss_demonio.png", "boss_morte.png",
        "race_vagaloide.png", "race_rinoceroide.png", "race_aboboroide.png",
        "race_samambro.png", "race_patovsky.png", "race_pandakhan.png",
        "mob_cadeira_viva.png", "mob_globulo_branco.png", "mob_bolo_mal_digerido.png",
        "mob_marshminion.png",
    ]
    cols = 10
    rows = (len(new_names) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * 20, rows * 20), (24, 20, 32, 255))
    for i, name in enumerate(new_names):
        im = Image.open(SPRITES_DIR / name).convert("RGBA")
        sheet.paste(im, ((i % cols) * 20 + 2, (i // cols) * 20 + 2), im)
    sheet.resize((sheet.width * 3, sheet.height * 3), Image.Resampling.NEAREST).save(
        Path("/home/trevor/notequest-spd/data/raw/sprites_wave2_preview.png")
    )
    print("Preview salvo em data/raw/sprites_wave2_preview.png")


if __name__ == "__main__":
    fetch_dcss_cc0()
    fix_spd_crops()
    create_notequest_exclusives()
    build_wave2_preview()
