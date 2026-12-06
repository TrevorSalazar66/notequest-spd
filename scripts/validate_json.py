#!/usr/bin/env python3
"""Valida todos os arquivos JSON de regras do NoteQuest e audita cobertura de tabelas de dados."""

import json
import sys
from pathlib import Path

JSON_DIR = Path("/home/trevor/notequest-spd/data/json")


def check_range_coverage(label, entries, expected_min, expected_max):
    covered = []
    for e in entries:
        r = e["roll"]
        if isinstance(r, list):
            covered.extend(range(r[0], r[1] + 1))
        elif isinstance(r, int):
            covered.append(r)
    expected = list(range(expected_min, expected_max + 1))
    if sorted(covered) != expected:
        raise AssertionError(f"{label}: cobertura incorreta! esperado={expected}, obtido={sorted(covered)}")


def validate():
    manifest = json.loads((JSON_DIR / "manifest.json").read_text(encoding="utf-8"))
    data = {}
    for f in manifest["files"]:
        p = JSON_DIR / f["path"]
        assert p.exists(), f"Arquivo ausente: {p}"
        data[f["id"]] = json.loads(p.read_text(encoding="utf-8"))
        print(f"[OK] JSON válido: {f['path']} ({p.stat().st_size} bytes)")

    # Core rules
    core = data["core_rules"]
    check_range_coverage("opening_doors", core["opening_doors"]["table"], 1, 6)
    check_range_coverage("dungeon_names_basic_p1", core["dungeon_name_generator"]["basic"]["part1_type"], 1, 6)
    check_range_coverage("dungeon_names_expanded", core["dungeon_name_generator"]["expanded"]["entries"], 3, 18)
    assert len(core["monster_traits"]) == 14, "Esperado 14 traços de monstros"

    # Races
    races = data["races"]
    check_range_coverage("races.basica", races["basica"]["entries"], 2, 12)
    check_range_coverage("races.incomum", races["incomum"]["entries"], 1, 6)
    check_range_coverage("races.exotica", races["exotica"]["entries"], 1, 6)
    check_range_coverage("races.monstruosa", races["monstruosa"]["entries"], 1, 6)
    zoadas_rolls = sorted(e["roll"] for e in races["zoada"]["entries"])
    expected_d66 = sorted(f"{a}-{b}" for a in range(1, 7) for b in range(1, 7))
    assert zoadas_rolls == expected_d66, "races.zoada d66 incompleto!"

    # Classes
    classes = data["classes"]
    check_range_coverage("classes.basicas", classes["basicas"]["entries"], 2, 12)
    assert len(classes["avancadas"]["entries"]) == 45, f"Esperado 45 classes avançadas, obtido {len(classes['avancadas']['entries'])}"

    # Spells
    spells = data["spells"]
    for key in ["basica", "natureza", "morte", "elemental"]:
        check_range_coverage(f"spells.{key}", spells[key]["entries"], 1, 6)
    check_range_coverage("spells.avancada", spells["avancada"]["entries"], 2, 12)

    # Dungeons (basic + deadly)
    for group_name, expected_count in [("dungeons_basic", 6), ("dungeons_deadly", 9)]:
        dungeons = data[group_name]["dungeons"]
        assert len(dungeons) == expected_count, f"{group_name}: esperado {expected_count}, obtido {len(dungeons)}"
        for d in dungeons:
            did = d["id"]
            for seg_key, seg_list in d["segments"].items():
                if seg_key == "dice":
                    continue
                check_range_coverage(f"{did}.segments.{seg_key}", seg_list, 1, 6)
            check_range_coverage(f"{did}.secret_passage", d["secret_passage"]["entries"], 1, 6)
            check_range_coverage(f"{did}.content", d["content"]["entries"], 2, 12)
            check_range_coverage(f"{did}.traps", d["traps"]["entries"], 1, 6)
            check_range_coverage(f"{did}.monsters", d["monsters"]["entries"], 2, 12)
            for rk, rv in d["rewards"].items():
                if rk == "dice":
                    continue
                check_range_coverage(f"{did}.rewards.{rk}", rv, 1, 6)
            if "bosses" in d:
                check_range_coverage(f"{did}.bosses", d["bosses"]["entries"], 1, 6)
            if "weapons" in d:
                check_range_coverage(f"{did}.weapons", d["weapons"]["entries"], 1, 6)
            if "armors" in d:
                check_range_coverage(f"{did}.armors", d["armors"]["entries"], 1, 6)

    # Expanded world
    ew = data["expanded_world"]
    check_range_coverage("vida_bandida", ew["making_money"]["vida_bandida"]["entries"], 2, 18)
    check_range_coverage("arena_champions", ew["making_money"]["arena"]["champions"], 3, 18)
    check_range_coverage("portals", ew["portals"]["entries"], 3, 18)
    for terrain, entries in ew["ruins"]["by_terrain"].items():
        check_range_coverage(f"ruins.{terrain}", entries, 2, 12)
    assert len(ew["other_worlds"]) == 4
    for ow in ew["other_worlds"]:
        assert len(ow["terrain_1d6"]) == 6
        assert len(ow["locality_1d6"]) == 6
        check_range_coverage(f"other_world.{ow['id']}.events", ow["events_2d6"], 2, 12)

    # Companions & Realm
    cr = data["companions_and_realm"]
    merc_total = sum(len(v) for v in cr["mercenaries"]["by_settlement"].values())
    assert merc_total == 16, f"Esperado 16 mercenários, obtido {merc_total}"
    assert len(cr["animals"]["domesticable"]) == 11
    assert len(cr["animals"]["mounts"]) == 8
    assert len(cr["constructions"]["entries"]) == 6

    print("\n✅ TODAS AS VALIDAÇÕES PASSARAM COM 100% DE COBERTURA E ZERO LACUNAS!")


if __name__ == "__main__":
    validate()
