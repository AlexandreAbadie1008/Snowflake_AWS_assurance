"""Upload des CSV vers S3 (credentials via la chaîne par défaut boto3, jamais en dur)."""
import argparse
from pathlib import Path

import boto3


def main():
    p = argparse.ArgumentParser()
    p.add_argument("--bucket", required=True)
    p.add_argument("--prefix", default="claims/")
    p.add_argument("--dir", type=Path, default=Path("data"))
    a = p.parse_args()
    s3 = boto3.client("s3")
    for f in sorted(a.dir.glob("*.csv")):
        key = f"{a.prefix.rstrip('/')}/{f.stem}/{f.name}"
        s3.upload_file(str(f), a.bucket, key)
        print(f"s3://{a.bucket}/{key}")


if __name__ == "__main__":
    main()
