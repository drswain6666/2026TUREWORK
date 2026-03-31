from __future__ import annotations

import json
import sys
from pathlib import Path

_SENTINEL_SUBSTR = "Color(-1"


def validate_buff_db_json(path: Path) -> list[str]:
    """合并后的 buff_db.json：float_text_color 须为空串或合法色串，禁止遗留 Excel 哨兵串。"""
    errors: list[str] = []
    if not path.exists():
        errors.append(f"[ERROR] buff_db.json missing: {path.as_posix()}")
        return errors
    try:
        root = json.loads(path.read_text(encoding="utf-8"))
    except json.JSONDecodeError as exc:
        errors.append(f"[ERROR] buff_db.json invalid JSON: {exc}")
        return errors
    buffs = root.get("buffs")
    if not isinstance(buffs, dict):
        errors.append("[ERROR] buff_db.json: root['buffs'] must be an object")
        return errors
    for bid, row in buffs.items():
        if not isinstance(row, dict):
            errors.append(f"[ERROR] buff {bid}: entry must be object")
            continue
        raw = row.get("float_text_color", "")
        if raw is None:
            continue
        if not isinstance(raw, str):
            errors.append(f"[ERROR] buff {bid}: float_text_color must be string, got {type(raw).__name__}")
            continue
        if _SENTINEL_SUBSTR in raw:
            errors.append(
                f"[ERROR] buff {bid}: float_text_color contains sentinel {_SENTINEL_SUBSTR!r}; "
                "re-run tools/luban/merge_luban_json_to_buff_db.py or use empty string"
            )
    return errors


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    path = repo / "resources" / "luban_json" / "buff_db.json"
    errs = validate_buff_db_json(path)
    if errs:
        for e in errs:
            print(e)
        return 1
    print(f"[INFO] buff_db.json float_text_color check passed: {path.as_posix()}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
