"""Garde-fous sur les conventions de nommage et la structure prep / tmp / hub / lnk / sat / im."""
import re
from pathlib import Path

import pytest
import yaml

ROOT = Path(__file__).resolve().parents[1]
MODELS = ROOT / "dbt" / "models"
SQL = ROOT / "dbt" / "sql"
PREFIXES = {"PK", "ID", "CD", "LB", "DT", "FG", "NB", "MT", "TX"}
RV_LAYERS = ("raw_vault_membre", "raw_vault_police", "raw_vault_sinistre")
COLUMN_RE = re.compile(r"\b(?:PK|ID|CD|LB|DT|FG|NB|MT|TX)_[A-Z0-9_]+\b")
ALIAS_RE = re.compile(r"\bas\s+([A-Z][A-Z0-9_]*)\s*,?\s*$", flags=re.M)


def _sql(layer: str, pattern: str):
    return sorted((MODELS / layer).glob(pattern))


def _ddl_columns(script: str) -> dict:
    """Retourne {SCHEMA.TABLE: {colonnes}} à partir des CREATE TABLE d'un script DDL."""
    tables = {}
    for name, body in re.findall(r"CREATE TABLE IF NOT EXISTS ([\w.]+) \((.*?)\n\)", script, flags=re.S):
        cols = {
            line.split()[0]
            for line in body.splitlines()
            if line.strip() and not line.strip().upper().startswith("CONSTRAINT")
        }
        tables[name.upper()] = cols
    return tables


@pytest.mark.parametrize("path", _sql("staging", "prep_*.sql") + _sql("im", "im_*.sql"), ids=lambda p: p.name)
def test_output_columns_use_afnor_prefixes(path):
    aliases = ALIAS_RE.findall(path.read_text(encoding="utf-8"))
    assert aliases, f"aucun alias trouvé dans {path.name}"
    for alias in aliases:
        assert alias.split("_")[0] in PREFIXES, f"{path.name}: préfixe inconnu pour {alias}"


def test_expected_files_exist_per_layer():
    assert [p.stem for p in _sql("staging", "*.sql")] == [
        "prep_mbr", "prep_pol", "prep_sin", "tmp_mbr_v", "tmp_pol_v", "tmp_sin_v",
    ]
    names = {p.stem for layer in RV_LAYERS for p in _sql(layer, "*.sql")}
    assert names == {"hub_mbr", "hub_pol", "hub_sin", "lnk_mbr_pol", "lnk_pol_sin", "sat_mbr", "sat_pol", "sat_sin"}
    assert [p.stem for p in _sql("im", "*.sql")] == ["im_mbr_pol", "im_sin_mens"]


@pytest.mark.parametrize("path", _sql("staging", "tmp_*_v.sql"), ids=lambda p: p.name)
def test_tmp_models_read_prep_and_define_technical_columns(path):
    text = path.read_text(encoding="utf-8")
    assert re.search(r"source_model: 'prep_\w+'", text)
    for col in ("LB_ORIGINE", "DT_ORIG", "FG_RETIRE"):
        assert col in text
    assert "is_hashdiff: true" in text
    assert "automate_dv.stage(" in text


@pytest.mark.parametrize("path", _sql("staging", "prep_*.sql"), ids=lambda p: p.name)
def test_prep_models_read_only_from_raw_sources(path):
    text = path.read_text(encoding="utf-8")
    assert "source('raw'" in text
    assert "ref(" not in text


def test_every_vault_model_uses_the_matching_automate_dv_macro_and_a_tmp_model():
    expected = {"hub_": "automate_dv.hub(", "lnk_": "automate_dv.link(", "sat_": "automate_dv.sat("}
    for layer in RV_LAYERS:
        for path in _sql(layer, "*.sql"):
            text = path.read_text(encoding="utf-8")
            assert expected[path.name[:4]] in text, path.name
            assert re.search(r"tmp_\w+_v", text), path.name
            assert "prep_" not in text and "source(" not in text, path.name


@pytest.mark.parametrize("path", _sql("im", "im_*.sql"), ids=lambda p: p.name)
def test_im_models_use_only_the_raw_vault(path):
    text = path.read_text(encoding="utf-8")
    refs = set(re.findall(r"ref\('(\w+)'\)", text))
    assert refs, path.name
    assert all(r.startswith(("hub_", "lnk_", "sat_")) for r in refs), f"{path.name}: {refs}"
    assert "source(" not in text


def test_hash_keys_follow_pk_prefix_convention():
    for path in _sql("staging", "tmp_*_v.sql"):
        text = path.read_text(encoding="utf-8")
        keys = re.findall(r"^\s{2}((?:PK|ID_EMPREINTE)_\w+):", text, flags=re.M)
        assert keys, path.name


@pytest.mark.parametrize("layer", RV_LAYERS)
def test_links_and_satellites_have_relationship_tests_to_hubs(layer):
    spec = yaml.safe_load((MODELS / layer / f"{layer}.yml").read_text(encoding="utf-8"))
    for model in spec["models"]:
        if not model["name"].startswith(("lnk_", "sat_")):
            continue
        targets = [
            t["relationships"]["to"]
            for col in model["columns"]
            for t in col.get("data_tests", [])
            if isinstance(t, dict) and "relationships" in t
        ]
        assert targets, model["name"]
        assert all(t.startswith("ref('hub_") for t in targets), model["name"]


def test_raw_vault_ddl_covers_every_column_emitted_by_the_models():
    ddl = _ddl_columns((SQL / "04_ddl_raw_vault.sql").read_text(encoding="utf-8"))
    schema_of = {"raw_vault_membre": "RAW_VAULT_MEMBRE", "raw_vault_police": "RAW_VAULT_POLICE", "raw_vault_sinistre": "RAW_VAULT_SINISTRE"}
    for layer in RV_LAYERS:
        for path in _sql(layer, "*.sql"):
            table = f"{schema_of[layer]}.{path.stem.upper()}"
            assert table in ddl, f"DDL manquant pour {table}"
            text = path.read_text(encoding="utf-8")
            used = {c for c in COLUMN_RE.findall(text) if not c.startswith("ID_EMPREINTE_")}
            assert used <= ddl[table], f"{table}: colonnes absentes du DDL: {sorted(used - ddl[table])}"


def test_information_mart_ddl_covers_every_column_emitted_by_the_models():
    ddl = _ddl_columns((SQL / "05_ddl_information_mart.sql").read_text(encoding="utf-8"))
    for path in _sql("im", "im_*.sql"):
        table = f"IM.{path.stem.upper()}"
        assert table in ddl, f"DDL manquant pour {table}"
        aliases = set(ALIAS_RE.findall(path.read_text(encoding="utf-8")))
        assert aliases == ddl[table], f"{table}: écart entre le modèle et le DDL: {sorted(aliases ^ ddl[table])}"


def test_rv_and_im_models_never_trigger_full_refresh():
    project = yaml.safe_load((ROOT / "dbt" / "dbt_project.yml").read_text(encoding="utf-8"))
    layers = project["models"]["insurance_ingestion"]
    for layer in (*RV_LAYERS, "im"):
        assert layers[layer]["+full_refresh"] is False, layer


def test_information_mart_uses_the_annule_remplace_strategy_defined_by_a_macro():
    project = yaml.safe_load((ROOT / "dbt" / "dbt_project.yml").read_text(encoding="utf-8"))
    strategy = project["models"]["insurance_ingestion"]["im"]["+incremental_strategy"]
    assert strategy == "annule_remplace"
    macro = (ROOT / "dbt" / "macros" / "incremental_annule_remplace.sql").read_text(encoding="utf-8")
    assert f"macro get_incremental_{strategy}_sql" in macro
    assert "insert overwrite into" in macro
    for path in _sql("im", "im_*.sql"):
        assert "unique_key" not in path.read_text(encoding="utf-8"), path.name
