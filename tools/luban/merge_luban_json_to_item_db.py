from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


def _load_json(path: Path) -> list | dict:
    return json.loads(path.read_text(encoding="utf-8"))


def _sanitize_row(row: dict) -> dict:
    clean: dict = {}
    for k, v in row.items():
        key_text = str(k)
        if key_text.startswith("##"):
            continue
        clean[key_text] = v
    return clean


def _pick_default_config_row(rows: list) -> dict:
    clean_rows: list[dict] = [_sanitize_row(r) for r in rows]
    for row in clean_rows:
        if str(row.get("config_key", "")).strip().lower() == "default":
            out = dict(row)
            out.pop("config_key", None)
            return out
    if clean_rows:
        out = dict(clean_rows[0])
        out.pop("config_key", None)
        return out
    return {}


def _rows_to_map(rows: list | dict, key_field: str) -> dict[str, dict]:
    if isinstance(rows, dict):
        return {str(k): v for k, v in rows.items()}
    out: dict[str, dict] = {}
    for row in rows:
        kid = str(row.get(key_field, ""))
        if kid:
            out[kid] = row
    return out


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    gen_dir = repo_root / "tools" / "luban" / "generated_item"
    output_path = repo_root / "resources" / "luban_json" / "item_db.json"

    item_rows = _load_json(gen_dir / "tb_item_base.json")
    equip_rows = _load_json(gen_dir / "tb_equipment_base.json")
    con_rows = _load_json(gen_dir / "tb_consumable_base.json")
    world_const_path = gen_dir / "tb_item_world_constants.json"
    world_const_rows: list = _load_json(world_const_path) if world_const_path.exists() else []

    payload = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "items": _rows_to_map(item_rows, "item_id"),
        "equipments": _rows_to_map(equip_rows, "item_id"),
        "consumables": _rows_to_map(con_rows, "item_id"),
        "world_constants": _pick_default_config_row(world_const_rows),
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[DONE] wrote {output_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
