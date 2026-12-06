#!/usr/bin/env python3
"""
Mapeia 100% das entidades dos JSONs do NoteQuest e cruza com os sprites 16x16
já existentes em app/assets/images/ para gerar o plano completo de assets faltantes.
"""

import json
from pathlib import Path

ROOT = Path("/home/trevor/notequest-spd")
J = ROOT / "data" / "json"
OUT_JSON = ROOT / "data" / "asset_gap_map.json"
OUT_MD = ROOT / "data" / "asset_gap_map.md"

EXISTING_SPRITES = {
    "hero_warrior", "hero_mage", "hero_rogue",
    "mob_rat", "mob_gnoll", "mob_brute", "mob_skeleton", "mob_bat",
    "mob_spider", "mob_golem", "mob_slime", "mob_ghoul", "mob_ghost",
    "mob_imp", "mob_snake", "mob_scorpio", "mob_statue", "mob_necromancer",
    "mob_boss", "mob_fungus", "mob_elemental",
}


def classify_monster_coverage(name: str) -> tuple[str, str]:
    n = name.lower()
    if "rato" in n and "deus" not in n:
        return ("coberto", "mob_rat")
    if "morcego" in n:
        return ("coberto", "mob_bat")
    if "aranha" in n and "rainha" not in n:
        return ("coberto", "mob_spider")
    if "esqueleto" in n and "rei" not in n and "sete" not in n:
        return ("coberto", "mob_skeleton")
    if "limo" in n:
        return ("coberto", "mob_slime")
    if "fungóide" in n or "fungo" in n:
        return ("coberto", "mob_fungus")
    if "imp" in n:
        return ("coberto", "mob_imp")
    if "serpente" in n and "deus" not in n and "golem" not in n and "emplumada" not in n and "fogo" not in n:
        return ("coberto", "mob_snake")
    if "escorpião" in n and "imperador" not in n:
        return ("coberto", "mob_scorpio")
    if "fantasma" in n and "rei" not in n and "dama" not in n:
        return ("coberto", "mob_ghost")
    if "carniçal" in n or "zumbi" in n:
        return ("aproximado", "mob_ghoul")
    if "goblin" in n or "orc" in n:
        return ("aproximado", "mob_gnoll (precisa separar Goblin vs Orc)")
    if "minotauro" in n or "ogro" in n:
        return ("aproximado", "mob_brute (precisa sprite próprio)")
    if "golem" in n:
        return ("aproximado", "mob_golem (variações: Ossos, Serpentes, Lixo)")
    if "sentinela" in n or "gárgula" in n or "estátua" in n:
        return ("aproximado", "mob_statue (precisa sprite próprio)")
    return ("faltando", "nenhum sprite dedicado")


def main():
    races = json.loads((J / "races.json").read_text(encoding="utf-8"))
    classes = json.loads((J / "classes.json").read_text(encoding="utf-8"))
    spells = json.loads((J / "spells.json").read_text(encoding="utf-8"))
    db = json.loads((J / "dungeons_basic.json").read_text(encoding="utf-8"))["dungeons"]
    dd = json.loads((J / "dungeons_deadly.json").read_text(encoding="utf-8"))["dungeons"]
    ew = json.loads((J / "expanded_world.json").read_text(encoding="utf-8"))
    cr = json.loads((J / "companions_and_realm.json").read_text(encoding="utf-8"))

    # 1. Raças
    races_gap = {}
    for cat in ["basica", "incomum", "exotica", "monstruosa", "zoada"]:
        items = []
        for r in races[cat]["entries"]:
            status = "aproximado (herói humano)" if r["id"] == "humano" else "faltando"
            items.append({"id": r["id"], "name": r["name"], "status": status})
        races_gap[cat] = items

    # 2. Classes (ícones / badges / variações visuais)
    classes_gap = {
        "basicas": [{"id": c["id"], "name": c["name"], "weapon": c["starting_weapon"]["name"], "status": "faltando_icone_e_visual"} for c in classes["basicas"]["entries"]],
        "avancadas_count": len(classes["avancadas"]["entries"]),
        "avancadas_names": [c["name"] for c in classes["avancadas"]["entries"]],
    }

    # 3. Monstros e Chefes (separados em Básicas vs Mortais)
    basic_mobs = {}
    basic_bosses = []
    for d in db:
        for m in d["monsters"]["entries"]:
            if m["hp"] > 0:
                st, ref = classify_monster_coverage(m["name"])
                basic_mobs[m["name"]] = {"status": st, "current": ref}
        for b in d.get("bosses", {}).get("entries", []):
            basic_bosses.append({"dungeon": d["name"], "name": b["name"], "status": "faltando_boss_unico"})

    deadly_mobs = {}
    deadly_bosses = []
    for d in dd:
        for m in d["monsters"]["entries"]:
            if m["hp"] > 0 and m["name"] not in basic_mobs:
                st, ref = classify_monster_coverage(m["name"])
                deadly_mobs[m["name"]] = {"status": st, "current": ref}
        for b in d.get("bosses", {}).get("entries", []):
            deadly_bosses.append({"dungeon": d["name"], "name": b["name"], "status": "faltando_boss_unico"})

    # 4. Biomas / Tilesets faltantes
    biomes_gap = {
        "cobertos_16x16": ["city (Palácio/Santuário)", "prison (Cripta/Tumba)", "halls (Templo/Necrópole)", "sewers (Calabouço/Esgotos)", "caves (Caverna/Mina)"],
        "faltando_dedicados": [
            "Pirâmide (arenito egípcio, hieróglifos, sarcófagos)",
            "Zigurate (pedra maia/asteca, musgo, altares solares)",
            "Laboratório (alquimia, frascos, caldeirões, grades)",
            "Entranhas (orgânico: carne, muco, tentáculos, poros)",
            "Mapa Hexagonal Mundo Expandido (8 terrenos: Planície, Montanha, Floresta, Pântano, Deserto, Geleira, Tundra, Água + localidades)",
            "4 Outros Mundos (Inferno/Magma, Mundo dos Mortos/Neblina, Pesadelum/Sangue+Espinhos, Mundo dos Doces/Caramelo+Pirulito)",
        ],
    }

    # 5. Efeitos Visuais (VFX), Magias e Armadilhas
    vfx_gap = {
        "magias_basicas_vfx": [s["name"] for s in spells["basica"]["entries"]],
        "magias_expandidas_vfx": sorted({
            s["name"]
            for sc in ["natureza", "morte", "elemental", "avancada"]
            for s in spells[sc]["entries"]
        }),
        "tracos_e_status_vfx": [
            "Explosão (Explosivo)", "Chama/Labareda (Fogo)", "Dano Venenoso/Gotas Verdes (Veneno)",
            "Teia/Gelo (Paralisar)", "Brilho Etéreo (Intangível)", "Escudo de Pedra (Corpo de Pedra)",
            "Cura/Regeneração (+PV verde)", "Crítico/Ponto Fraco (flash dourado)",
            "Morte Súbita (foice/caveira)", "Invocação Necromancia/Horda",
            "Animação de corte/golpe da arma", "Número flutuante de dano/cura",
        ],
        "armadilhas_tiles_vfx": [
            "Lâmina de Teto", "Jorro de Ácido", "Fosso / Buraco com Estacas",
            "Dardo de Parede", "Lanças do Chão", "Martelo Gigante", "Desmoronamento",
            "Grade de Prisão", "Nuvem de Gás", "Círculo Mágico / Portal",
        ],
    }

    # 6. Itens, Armas, Armaduras e Maravilhas únicos
    weapons_basic = sorted({w["name"] for d in db for w in d.get("weapons", {}).get("entries", [])})
    weapons_deadly = sorted({w["name"] for d in dd for w in d.get("weapons", {}).get("entries", [])} - set(weapons_basic))
    wonders_basic = sorted({w["text"].split("(")[0].strip() for d in db for w in d["rewards"].get("maravilha", [])})
    relics = [
        "6 Relíquias Anãs (Cidadela)",
        "6 Relíquias Esquecidas (Necrópole)",
        "6 Poções de Laboratório + Efeitos de Mutação",
        "6 Tesouros do Mundo dos Doces (Pirulito Gigante, Ovo de Páscoa, etc.)",
    ]

    # 7. Companheiros, Animais, Montarias, Construções
    realm_gap = {
        "mercenarios": [m["name"] for lst in cr["mercenaries"]["by_settlement"].values() for m in lst],
        "animais": [a["name"] for a in cr["animals"]["domesticable"]],
        "montarias": [m["name"] for m in cr["animals"]["mounts"]],
        "construcoes": [c["name"] for c in cr["constructions"]["entries"]],
        "campeoes_arena": [c["name"] for c in ew["making_money"]["arena"]["champions"]],
    }

    result = {
        "resumo": {
            "sprites_ja_prontos_16x16": len(EXISTING_SPRITES) + 12,
            "biomas_prontos_16x16": 5,
            "racas_basicas_faltando": 10,
            "racas_expandidas_e_zoadas_faltando": 48,
            "monstros_basicos_sem_sprite_dedicado": sum(1 for v in basic_mobs.values() if v["status"] != "coberto"),
            "chefes_basicos_unicos_faltando": len(basic_bosses),
            "monstros_mortais_unicos_faltando": sum(1 for v in deadly_mobs.values() if v["status"] != "coberto"),
            "chefes_mortais_unicos_faltando": len(deadly_bosses),
        },
        "races": races_gap,
        "classes": classes_gap,
        "monsters_basic": basic_mobs,
        "bosses_basic": basic_bosses,
        "monsters_deadly": deadly_mobs,
        "bosses_deadly": deadly_bosses,
        "biomes": biomes_gap,
        "vfx_and_traps": vfx_gap,
        "items_unique": {
            "weapons_basic": weapons_basic,
            "weapons_deadly": weapons_deadly,
            "wonders_basic": wonders_basic,
            "relics_and_specials": relics,
        },
        "realm_and_companions": realm_gap,
    }

    OUT_JSON.write_text(json.dumps(result, ensure_ascii=False, indent=2), encoding="utf-8")

    # Gera versão Markdown legível e priorizada
    md = [
        "# Mapa de Assets Faltantes — NoteQuest SPD (16×16 Pixel Art)\n",
        "## Resumo Atual",
        f"- **Já integrados:** 5 biomas completos (12 tiles 16×16 cada), 21 sprites de entidades (3 heróis + 18 monstros) e 12 ícones 16×16 de UI/itens.",
        f"- **Meta:** Padronização 100% pixel art 16×16 na mesma paleta, sem emojis e sem sprites genéricos repetidos.\n",
        "---",
        "## PRIORIDADE 1 — Jogo Básico (Masmorras Básicas)",
        "### 1.1 Raças Básicas (10 faltando — Humano já usa base)",
        ", ".join(r["name"] for r in races_gap["basica"] if r["id"] != "humano"),
        "\n### 1.2 Classes Básicas (11 ícones/variações visuais)",
        ", ".join(f'{c["name"]} ({c["weapon"]})' for c in classes_gap["basicas"]),
        "\n### 1.3 Monstros Básicos que precisam de sprite dedicado",
        *[f"- **{k}** — atual: `{v['current']}`" for k, v in sorted(basic_mobs.items()) if v["status"] != "coberto"],
        "\n### 1.4 Chefes das 6 Masmorras Básicas (36 chefes únicos)",
        *[f"- **{b['dungeon']}:** {b['name']}" for b in basic_bosses],
        "\n### 1.5 Armas & Maravilhas Únicas do Básico",
        "- **Armas (23):** " + ", ".join(weapons_basic),
        "- **Maravilhas/Itens Únicos:** " + ", ".join(wonders_basic),
        "\n### 1.6 VFX de Magias Básicas, Traços e Armadilhas",
        "- **Magias Básicas (6):** " + ", ".join(vfx_gap["magias_basicas_vfx"]),
        "- **Traços/Combate (12):** " + ", ".join(vfx_gap["tracos_e_status_vfx"]),
        "- **Armadilhas (10):** " + ", ".join(vfx_gap["armadilhas_tiles_vfx"]),
        "\n---",
        "## PRIORIDADE 2 — Masmorras Mortais & Mundo Expandido",
        "### 2.1 Biomas & Tilesets Faltantes",
        *[f"- {b}" for b in biomes_gap["faltando_dedicados"]],
        "\n### 2.2 Raças Incomuns, Exóticas e Monstruosas (18)",
        "- **Incomuns:** " + ", ".join(r["name"] for r in races_gap["incomum"]),
        "- **Exóticas:** " + ", ".join(r["name"] for r in races_gap["exotica"]),
        "- **Monstruosas:** " + ", ".join(r["name"] for r in races_gap["monstruosa"]),
        "\n### 2.3 Monstros Únicos das Masmorras Mortais",
        ", ".join(sorted(k for k, v in deadly_mobs.items() if v["status"] != "coberto")),
        "\n### 2.4 Chefes das Masmorras Mortais (22 + Gerador da Necrópole)",
        ", ".join(f"{b['name']} ({b['dungeon']})" for b in deadly_bosses),
        "\n### 2.5 Companheiros, Animais, Montarias, Construções & Arena",
        f"- **Mercenários ({len(realm_gap['mercenarios'])}):** " + ", ".join(realm_gap["mercenarios"]),
        f"- **Animais ({len(realm_gap['animais'])}):** " + ", ".join(realm_gap["animais"]),
        f"- **Montarias ({len(realm_gap['montarias'])}):** " + ", ".join(realm_gap["montarias"]),
        f"- **Construções ({len(realm_gap['construcoes'])}):** " + ", ".join(realm_gap["construcoes"]),
        f"- **Campeões da Arena ({len(realm_gap['campeoes_arena'])}):** " + ", ".join(realm_gap["campeoes_arena"]),
        "\n---",
        "## PRIORIDADE 3 — Extras & Conteúdo Zoado",
        f"- **Raças Zoadas (36):** " + ", ".join(r["name"] for r in races_gap["zoada"]),
        f"- **Classes Avançadas ({classes_gap['avancadas_count']} ícones de título/emblema)**",
        "- **Relíquias & Especiais:** " + "; ".join(relics),
        "- **Magias Expandidas VFX (21):** " + ", ".join(vfx_gap["magias_expandidas_vfx"]),
    ]
    OUT_MD.write_text("\n".join(md) + "\n", encoding="utf-8")
    print(f"Mapa gerado em {OUT_MD} e {OUT_JSON}!")


if __name__ == "__main__":
    main()
