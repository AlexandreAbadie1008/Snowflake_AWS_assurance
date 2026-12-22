"""Vérifie que le générateur de données respecte les polices déclarés dans les tests dbt."""
import sys
from pathlib import Path

import yaml

ROOT = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(ROOT / "src"))
from generate_data import ACT_TYPES, PLANS, REGIONS, generate  # noqa: E402

PREP_YML = ROOT / "dbt" / "models" / "staging" / "prep.yml"


def _accepted_values(model: str, column: str) -> set:
    spec = yaml.safe_load(PREP_YML.read_text(encoding="utf-8"))
    for m in spec["models"]:
        if m["name"] != model:
            continue
        for col in m["columns"]:
            if col["name"] != column:
                continue
            for test in col["data_tests"]:
                if isinstance(test, dict) and "accepted_values" in test:
                    return set(test["accepted_values"]["values"])
    raise AssertionError(f"accepted_values introuvable pour {model}.{column}")


def test_generator_enums_match_dbt_accepted_values():
    assert _accepted_values("prep_mbr", "CD_REGION") == set(REGIONS)
    assert _accepted_values("prep_pol", "CD_FORMULE") == set(PLANS)
    assert _accepted_values("prep_sin", "CD_TYPE_ACTE") == set(ACT_TYPES)


def test_generated_values_are_accepted_by_dbt_tests():
    members, contracts, claims = generate(200)
    assert {m["region"] for m in members} <= _accepted_values("prep_mbr", "CD_REGION")
    assert {c["plan"] for c in contracts} <= _accepted_values("prep_pol", "CD_FORMULE")
    assert {c["act_type"] for c in claims} <= _accepted_values("prep_sin", "CD_TYPE_ACTE")


def test_every_prep_model_has_a_unit_test():
    models = {p.stem for p in (ROOT / "dbt" / "models").rglob("*.sql")}
    unit_tested = set()
    for yml in (ROOT / "dbt" / "models").rglob("*.yml"):
        spec = yaml.safe_load(yml.read_text(encoding="utf-8")) or {}
        unit_tested |= {t["model"] for t in spec.get("unit_tests", [])}
    assert unit_tested <= models
    assert {"prep_mbr", "prep_pol", "prep_sin"} <= unit_tested
