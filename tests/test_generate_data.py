import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import generate_data  # noqa: E402
from generate_data import generate  # noqa: E402


def test_reproducible():
    assert generate(50, seed=1) == generate(50, seed=1)


def test_different_seed_changes_output():
    assert generate(50, seed=1) != generate(50, seed=2)


def test_referential_integrity():
    members, contracts, claims = generate(100)
    contract_ids = {c["contract_id"] for c in contracts}
    member_ids = {m["member_id"] for m in members}
    assert len(members) == len(contracts) == 100
    assert all(c["member_id"] in member_ids for c in contracts)
    assert all(c["contract_id"] in contract_ids for c in claims)


def test_unique_primary_keys():
    members, contracts, claims = generate(100)
    for rows, key in ((members, "member_id"), (contracts, "contract_id"), (claims, "claim_id")):
        ids = [r[key] for r in rows]
        assert len(ids) == len(set(ids))


def test_reimbursed_not_above_billed():
    _, _, claims = generate(100)
    assert all(c["reimbursed_amount"] <= c["billed_amount"] for c in claims)


def test_claims_not_before_contract_start():
    _, contracts, claims = generate(100)
    start = {c["contract_id"]: c["start_date"] for c in contracts}
    assert all(c["claim_date"] >= start[c["contract_id"]] for c in claims)


def test_main_writes_csv_files(tmp_path, monkeypatch):
    monkeypatch.setattr(sys, "argv", ["generate_data", "--members", "10", "--out", str(tmp_path)])
    generate_data.main()
    for name, first_col in (("members", "member_id"), ("contracts", "contract_id"), ("claims", "claim_id")):
        header = (tmp_path / f"{name}.csv").read_text(encoding="utf-8").splitlines()[0]
        assert header.split(",")[0] == first_col
