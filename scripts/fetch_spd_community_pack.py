#!/usr/bin/env python3
"""
Baixa e normaliza sprites e tilesets 16x16 no padrão exato do Shattered Pixel Dungeon
a partir de repositórios open-source (GPL-3.0) da família Pixel Dungeon:
- 00-Evan/shattered-pixel-dungeon
- Hoto-Mocha/Re-ARranged-Pixel-Dungeon
- TrashboxBobylev/Summoning-Pixel-Dungeon
- NYRDS/remixed-dungeon
"""

import urllib.request
from pathlib import Path
from PIL import Image

OUT_ROOT = Path("/home/trevor/notequest-spd/app/assets/images")
TMP_RAW = Path("/home/trevor/notequest-spd/data/raw/spd_pack_tmp")
TILES_DIR = OUT_ROOT / "tiles"
SPRITES_DIR = OUT_ROOT / "sprites"
VFX_DIR = OUT_ROOT / "vfx"

SPD = "https://raw.githubusercontent.com/00-Evan/shattered-pixel-dungeon/master/core/src/main/assets/"
REARRANGED = "https://raw.githubusercontent.com/Hoto-Mocha/Re-ARranged-Pixel-Dungeon/master/core/src/main/assets/"
SUMMONING = "https://raw.githubusercontent.com/TrashboxBobylev/Summoning-Pixel-Dungeon/master/core/src/main/assets/"
REMIXED = "https://raw.githubusercontent.com/NYRDS/remixed-dungeon/master/RemixedDungeon/src/main/assets/"


def download(url: str, dst: Path):
    dst.parent.mkdir(parents=True, exist_ok=True)
    urllib.request.urlretrieve(url, dst)


def normalize_first_frame(src: Path, fw: int, fh: int, row: int = 0) -> Image.Image:
    im = Image.open(src).convert("RGBA")
    y0 = min(row * fh, max(0, im.height - fh))
    frame = im.crop((0, y0, min(fw, im.width), min(y0 + fh, im.height)))
    bbox = frame.getbbox()
    cropped = frame.crop(bbox) if bbox else frame
    cw, ch = cropped.size
    if cw > 16 or ch > 16:
        scale = min(16 / cw, 16 / ch)
        cropped = cropped.resize(
            (max(1, int(round(cw * scale))), max(1, int(round(ch * scale)))),
            Image.Resampling.NEAREST,
        )
        cw, ch = cropped.size
    out = Image.new("RGBA", (16, 16), (0, 0, 0, 0))
    out.paste(cropped, ((16 - cw) // 2, 16 - ch), cropped)
    return out


def build_extra_biomes():
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    tile_coords = [
        (0, 0), (0, 3), (8, 4), (8, 3), (10, 3), (9, 3),
        (1, 4), (1, 1), (0, 1), (4, 1), (4, 0), (2, 0),
    ]
    sources = {
        "temple": REARRANGED + "environment/tiles_temple.png",
        "labs": REARRANGED + "environment/tiles_labs.png",
        "abyss": SUMMONING + "environment/tiles_abyss.png",
    }
    for name, url in sources.items():
        raw_p = TMP_RAW / f"tiles_{name}.png"
        download(url, raw_p)
        src = Image.open(raw_p).convert("RGBA")
        strip = Image.new("RGBA", (16 * len(tile_coords), 16), (0, 0, 0, 0))
        for idx, (c, r) in enumerate(tile_coords):
            tile = src.crop((c * 16, r * 16, (c + 1) * 16, (r + 1) * 16))
            strip.paste(tile, (idx * 16, 0))
        strip.save(TILES_DIR / f"biome_{name}.png")
    print("3 novos biomas SPD padronizados: temple (Pirâmide/Zigurate), labs (Laboratório), abyss (Entranhas/Inferno).")


def build_community_sprites():
    SPRITES_DIR.mkdir(parents=True, exist_ok=True)
    # (url, out_name, frame_w, frame_h, row)
    catalog = [
        # Heróis com armadura + Raças / Classes (SPD + Forks)
        (SPD + "sprites/warrior.png", "hero_warrior.png", 12, 15, 2),
        (SPD + "sprites/mage.png", "hero_mage.png", 12, 15, 2),
        (SPD + "sprites/rogue.png", "hero_rogue.png", 12, 15, 2),
        (SPD + "sprites/huntress.png", "race_elfo.png", 12, 15, 2),
        (SPD + "sprites/cleric.png", "class_clerigo.png", 12, 15, 2),
        (SPD + "sprites/duelist.png", "class_gladiador.png", 12, 15, 2),
        (SUMMONING + "sprites/guardian_dwarf.png", "race_anao.png", 12, 16, 0),
        (SPD + "sprites/blacksmith.png", "class_ferreiro.png", 13, 16, 0),
        (SUMMONING + "sprites/slime_minion.png", "race_homem_gosma.png", 14, 12, 0),
        (SUMMONING + "sprites/mob_drake.png", "race_meio_dragao.png", 16, 16, 0),
        (REMIXED + "mobs/black_cat_npc.png", "race_povo_gato.png", 16, 16, 0),
        (REMIXED + "mobs/kobold.png", "mob_goblin.png", 16, 16, 0),
        # Monstros & Chefes únicos do NoteQuest (SPD + Forks)
        (SPD + "sprites/ratking.png", "boss_deus_rato.png", 16, 17, 0),
        (SPD + "sprites/goo.png", "boss_pudim_morte.png", 20, 14, 0),
        (SPD + "sprites/wraith.png", "boss_barqueiro.png", 14, 15, 0),
        (SPD + "sprites/warlock.png", "mob_cultista.png", 12, 15, 0),
        (SPD + "sprites/succubus.png", "boss_vampiro.png", 12, 15, 0),
        (SPD + "sprites/eye.png", "mob_olho_flutuante.png", 16, 18, 0),
        (SPD + "sprites/bee.png", "boss_vespa_gigante.png", 16, 16, 0),
        (SPD + "sprites/rot_lasher.png", "boss_tentaculo.png", 12, 16, 0),
        (SPD + "sprites/yog.png", "boss_aberracao.png", 20, 19, 0),
        (SPD + "sprites/guard.png", "mob_sentinela.png", 12, 16, 0),
        (SPD + "sprites/thief.png", "mob_bandido.png", 12, 13, 0),
        (SPD + "sprites/monk.png", "mob_barbaro.png", 15, 14, 0),
        (SPD + "sprites/spirit_hawk.png", "animal_aguia.png", 15, 15, 0),
        (SUMMONING + "sprites/angel_ghost.png", "mob_anjo.png", 14, 15, 0),
        (SUMMONING + "sprites/demon.png", "boss_demonio.png", 16, 16, 0),
        (SUMMONING + "sprites/wolf.png", "animal_lobo.png", 16, 16, 0),
        (SUMMONING + "sprites/doggy.png", "animal_cachorro.png", 16, 16, 0),
        (REARRANGED + "sprites/knight.png", "class_cavaleiro.png", 12, 16, 0),
        (REARRANGED + "sprites/spirit_horse.png", "mount_cavalo.png", 16, 16, 0),
        (REMIXED + "mobs/lich.png", "boss_lich.png", 16, 16, 0),
        (REMIXED + "mobs/worm.png", "mob_verme.png", 16, 16, 0),
        (REMIXED + "mobs/plaguedoctor.png", "boss_alquimista.png", 16, 16, 0),
        (REMIXED + "mobs/death_knight.png", "boss_morte.png", 16, 16, 0),
    ]

    ok = 0
    for url, out_name, fw, fh, row in catalog:
        raw_p = TMP_RAW / out_name
        try:
            download(url, raw_p)
            sprite = normalize_first_frame(raw_p, fw, fh, row=row)
            sprite.save(SPRITES_DIR / out_name)
            ok += 1
        except Exception as e:
            print(f"[WARN] Falhou {out_name} ({url}): {e}")
    print(f"Sprites comunitários SPD baixados e normalizados: {ok}/{len(catalog)}.")


def build_vfx_and_spells():
    VFX_DIR.mkdir(parents=True, exist_ok=True)
    # Baixa spell_icons.png e terrain_features.png oficiais do SPD (16x16 padronizados!)
    for name, url in [
        ("spell_icons.png", SPD + "effects/spell_icons.png"),
        ("specks.png", SPD + "effects/specks.png"),
        ("effects.png", SPD + "effects/effects.png"),
        ("terrain_features.png", SPD + "environment/terrain_features.png"),
    ]:
        download(url, VFX_DIR / name)
    print("Folhas de VFX, ícones de magia e armadilhas oficiais do SPD baixadas em assets/images/vfx/.")


if __name__ == "__main__":
    build_extra_biomes()
    build_community_sprites()
    build_vfx_and_spells()
