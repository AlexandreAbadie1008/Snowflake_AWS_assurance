import sys
from pathlib import Path
from unittest.mock import MagicMock, patch

sys.path.insert(0, str(Path(__file__).resolve().parents[1] / "src"))
import upload_to_s3  # noqa: E402


def test_upload_keys_follow_table_layout(tmp_path, monkeypatch):
    (tmp_path / "members.csv").write_text("member_id\nM1\n", encoding="utf-8")
    (tmp_path / "claims.csv").write_text("claim_id\nCL1\n", encoding="utf-8")
    s3 = MagicMock()
    monkeypatch.setattr(sys, "argv", ["upload_to_s3", "--bucket", "b", "--prefix", "claims/", "--dir", str(tmp_path)])
    with patch.object(upload_to_s3.boto3, "client", return_value=s3):
        upload_to_s3.main()
    keys = sorted(call.args[2] for call in s3.upload_file.call_args_list)
    assert keys == ["claims/claims/claims.csv", "claims/members/members.csv"]
