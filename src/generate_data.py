"""Génère des données synthétiques d'assurance santé (membres, polices, sinistres)."""
import argparse
import csv
import random
from datetime import date, timedelta
from pathlib import Path

ACT_TYPES = {
    "CONSULTATION": (25, 70),
    "PHARMACIE": (5, 120),
    "OPTIQUE": (60, 600),
    "DENTAIRE": (50, 900),
    "HOSPITALISATION": (500, 6000),
}
PLANS = ["ESSENTIEL", "CONFORT", "PREMIUM"]
REGIONS = ["IDF", "ARA", "PACA", "OCC", "NAQ", "HDF", "GES", "BRE"]


def _rand_date(rng: random.Random, start: date, end: date) -> date:
    return start + timedelta(days=rng.randint(0, (end - start).days))


def generate(n_members: int, seed: int = 42):
    rng = random.Random(seed)
    members, contracts, claims = [], [], []
    claim_id = 1
    for i in range(1, n_members + 1):
        birth = _rand_date(rng, date(1940, 1, 1), date(2008, 12, 31))
        members.append({
            "member_id": f"M{i:07d}",
            "birth_date": birth.isoformat(),
            "region": rng.choice(REGIONS),
            "email": f"member{i}@example.invalid",
        })
        start = _rand_date(rng, date(2022, 1, 1), date(2024, 6, 30))
        contracts.append({
            "contract_id": f"C{i:07d}",
            "member_id": f"M{i:07d}",
            "plan": rng.choice(PLANS),
            "start_date": start.isoformat(),
            "monthly_premium": round(rng.uniform(25, 140), 2),
        })
        for _ in range(rng.randint(0, 12)):
            act = rng.choice(list(ACT_TYPES))
            lo, hi = ACT_TYPES[act]
            amount = round(rng.uniform(lo, hi), 2)
            claims.append({
                "claim_id": f"CL{claim_id:09d}",
                "contract_id": f"C{i:07d}",
                "act_type": act,
                "claim_date": _rand_date(rng, start, date(2025, 12, 31)).isoformat(),
                "billed_amount": amount,
                "reimbursed_amount": round(amount * rng.uniform(0.3, 1.0), 2),
            })
            claim_id += 1
    return members, contracts, claims


def _write(path: Path, rows):
    path.parent.mkdir(parents=True, exist_ok=True)
    with path.open("w", newline="", encoding="utf-8") as f:
        w = csv.DictWriter(f, fieldnames=list(rows[0]))
        w.writeheader()
        w.writerows(rows)


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--members", type=int, default=1000)
    p.add_argument("--seed", type=int, default=42)
    p.add_argument("--out", type=Path, default=Path("data"))
    a = p.parse_args()
    members, contracts, claims = generate(a.members, a.seed)
    _write(a.out / "members.csv", members)
    _write(a.out / "contracts.csv", contracts)
    _write(a.out / "claims.csv", claims)
    print(f"{len(members)} membres, {len(contracts)} polices, {len(claims)} sinistres")


if __name__ == "__main__":
    main()
