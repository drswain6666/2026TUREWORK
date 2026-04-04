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
        return {str(k): _sanitize_row(v) if isinstance(v, dict) else v for k, v in rows.items()}
    out: dict[str, dict] = {}
    for row in rows:
        row = _sanitize_row(row) if isinstance(row, dict) else row
        if not isinstance(row, dict):
            continue
        kid = str(row.get(key_field, ""))
        if kid:
            out[kid] = row
    return out


def _norm_package_id_key(value: object) -> str:
    ## JSON / Excel 合并后 package_id 为 int；合并 dict 的 key 一律用十进制字符串。
    if value is None or isinstance(value, bool):
        return ""
    if isinstance(value, int):
        return str(value) if value > 0 else ""
    if isinstance(value, float):
        i = int(value)
        return str(i) if i > 0 else ""
    s = str(value).strip()
    if not s:
        return ""
    try:
        i = int(float(s))
        return str(i) if i > 0 else ""
    except (TypeError, ValueError):
        return s


def _drop_package_base_map(raw: object) -> dict[str, dict]:
    rows: list = []
    if isinstance(raw, list):
        rows = raw
    elif isinstance(raw, dict):
        rows = list(raw.values())
    out: dict[str, dict] = {}
    for row in rows:
        if not isinstance(row, dict):
            continue
        row = _sanitize_row(row)
        kid = _norm_package_id_key(row.get("package_id"))
        if not kid:
            continue
        out[kid] = row
    return out


def _rows_as_list(rows: object) -> list:
    if isinstance(rows, list):
        return [_sanitize_row(r) if isinstance(r, dict) else r for r in rows]
    if isinstance(rows, dict):
        return [_sanitize_row(v) if isinstance(v, dict) else v for v in rows.values()]
    return []


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    gen_dir = repo_root / "tools" / "luban" / "generated_item"
    output_path = repo_root / "resources" / "luban_json" / "item_db.json"

    item_rows = _load_json(gen_dir / "tb_item_base.json")
    equip_rows = _load_json(gen_dir / "tb_equipment_base.json")
    con_rows = _load_json(gen_dir / "tb_consumable_base.json")
    world_const_path = gen_dir / "tb_item_world_constants.json"
    world_const_rows: list = _load_json(world_const_path) if world_const_path.exists() else []

    drop_base_path = gen_dir / "tb_drop_package_base.json"
    drop_entry_path = gen_dir / "tb_drop_package_entry.json"
    drop_base_raw = _load_json(drop_base_path) if drop_base_path.exists() else {}
    drop_entry_raw = _load_json(drop_entry_path) if drop_entry_path.exists() else []
    drop_bases = _drop_package_base_map(drop_base_raw)
    drop_entries_by_pkg: dict[str, list[dict]] = {}
    for ent in _rows_as_list(drop_entry_raw):
        if not isinstance(ent, dict):
            continue
        pid = _norm_package_id_key(ent.get("package_id"))
        if not pid:
            continue
        drop_entries_by_pkg.setdefault(pid, []).append(ent)
    for lst in drop_entries_by_pkg.values():
        lst.sort(key=lambda r: int(r.get("entry_id", 0) or 0))

    drop_packages: dict[str, dict] = {}
    for pkg_id, base in drop_bases.items():
        drop_packages[pkg_id] = {
            **base,
            "entries": drop_entries_by_pkg.get(pkg_id, []),
        }

    payload = {
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "items": _rows_to_map(item_rows, "item_id"),
        "equipments": _rows_to_map(equip_rows, "item_id"),
        "consumables": _rows_to_map(con_rows, "item_id"),
        "world_constants": _pick_default_config_row(world_const_rows),
        "drop_packages": drop_packages,
    }
    output_path.parent.mkdir(parents=True, exist_ok=True)
    output_path.write_text(json.dumps(payload, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"[DONE] wrote {output_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
