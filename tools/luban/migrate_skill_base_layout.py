"""
将 skill_base.xlsx 迁移为与 skill_schema.xml 一致：
- skill_type 置于 description 之后（前列）
- 删除 is_passive、三个 sustained_* 列；持续技参数并入 parameters_json
运行：在仓库根 python tools/luban/migrate_skill_base_layout.py
"""
from __future__ import annotations

import json
import sys
from pathlib import Path

from openpyxl import load_workbook
from openpyxl.workbook.workbook import Workbook

from skill_row_params import merge_sustained_into_params, parse_parameters_dict

COLUMN_ORDER: list[str] = [
    "skill_id",
    "level",
    "skill_name",
    "description",
    "skill_type",
    "cooldown",
    "windup_duration",
    "active_duration",
    "recovery_duration",
    "can_move_during_recovery",
    "energy_cost",
    "tracking_range",
    "ability_range",
    "icon_path",
    "stats_path",
    "ability_scene_path",
    "damage_strategy_json",
    "parameters_json",
]

TYPE_DEFAULTS: dict[str, str] = {
    "skill_id": "string",
    "level": "int",
    "skill_name": "string",
    "description": "string",
    "skill_type": "string",
    "cooldown": "float",
    "windup_duration": "float",
    "active_duration": "float",
    "recovery_duration": "float",
    "can_move_during_recovery": "bool",
    "energy_cost": "float",
    "tracking_range": "float",
    "ability_range": "float",
    "icon_path": "string",
    "stats_path": "string",
    "ability_scene_path": "string",
    "damage_strategy_json": "string",
    "parameters_json": "string",
}

COMMENT_DEFAULTS: dict[str, str] = {
    "skill_type": "basic_attack / passive_ability / hero_passive_skill / active_skill / passive_skill / sustained_skill；被动语义用类型表达，勿再依赖 is_passive 列。",
    "parameters_json": "JSON。持续技（sustained_skill）在此填写 sustained_energy_drain_per_second 等键，勿用表级通用列。",
}


def _read_sheet_matrix(ws) -> tuple[list[list], dict[str, int]]:
    headers = [ws.cell(row=1, column=c).value for c in range(2, ws.max_column + 1)]
    name_to_col: dict[str, int] = {}
    for idx, name in enumerate(headers):
        if name and str(name).strip():
            name_to_col[str(name).strip()] = idx + 2
    meta: list[list] = []
    for r in range(1, 5):
        row_vals = [ws.cell(row=r, column=c).value for c in range(1, ws.max_column + 1)]
        meta.append(row_vals)
    return meta, name_to_col


def _cell_by_name(row_vals: list, name_to_col: dict[str, int], key: str):
    c = name_to_col.get(key)
    if c is None:
        return None
    if c - 1 < len(row_vals):
        return row_vals[c - 1]
    return None


def _migrate_row(row_vals: list, name_to_col: dict[str, int]) -> dict[str, object]:
    out: dict[str, object] = {}
    for name in COLUMN_ORDER:
        out[name] = _cell_by_name(row_vals, name_to_col, name)
    pj = parse_parameters_dict(out.get("parameters_json"))
    s1 = s2 = 0.0
    for k_old, idx in (
        ("sustained_energy_drain_per_second", 1),
        ("sustained_energy_drain_per_basic_attack", 2),
    ):
        v = _cell_by_name(row_vals, name_to_col, k_old)
        if v is not None and str(v).strip() != "":
            try:
                f = float(v)
            except (TypeError, ValueError):
                f = 0.0
            if idx == 1:
                s1 = f
            else:
                s2 = f
    st = str(out.get("skill_type") or "").strip()
    if st == "sustained_skill" or s1 != 0.0 or s2 != 0.0:
        merge_sustained_into_params(pj, s1, s2, 0.0)
    out["parameters_json"] = json.dumps(pj, ensure_ascii=False, separators=(",", ":")) if pj else "{}"
    # skill_type 若空，由旧 is_passive 推断（仅迁移辅助）
    if not str(out.get("skill_type") or "").strip():
        ip = _cell_by_name(row_vals, name_to_col, "is_passive")
        if isinstance(ip, bool) and ip:
            out["skill_type"] = "passive_ability"
        else:
            out["skill_type"] = "active_skill"
    return out


def _meta_for_column(old_meta: list[list], name_to_col: dict[str, int], col_name: str) -> tuple[object, object, object]:
    c = name_to_col.get(col_name)
    if c is None:
        return (
            TYPE_DEFAULTS.get(col_name, "string"),
            None,
            COMMENT_DEFAULTS.get(col_name, ""),
        )
    idx = c - 1
    r2 = old_meta[1][idx] if idx < len(old_meta[1]) else None
    r3 = old_meta[2][idx] if idx < len(old_meta[2]) else None
    r4 = old_meta[3][idx] if idx < len(old_meta[3]) else None
    typ = r2 if r2 not in (None, "") else TYPE_DEFAULTS.get(col_name, "string")
    grp = r3
    com = r4 if r4 not in (None, "") else COMMENT_DEFAULTS.get(col_name, "")
    if col_name == "skill_type" and (com is None or str(com).strip() == ""):
        com = COMMENT_DEFAULTS["skill_type"]
    if col_name == "parameters_json" and (com is None or str(com).strip() == ""):
        com = COMMENT_DEFAULTS["parameters_json"]
    return typ, grp, com


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    path = repo / "tables" / "abilities" / "skill_base.xlsx"
    if not path.exists():
        print(f"[ERROR] missing {path}")
        return 1
    wb_old = load_workbook(path)
    ws_old = wb_old.active
    meta, name_to_col = _read_sheet_matrix(ws_old)
    migrated: list[dict[str, object]] = []
    for r in range(5, ws_old.max_row + 1):
        row_vals = [ws_old.cell(row=r, column=c).value for c in range(1, ws_old.max_column + 1)]
        if all(v is None or str(v).strip() == "" for v in row_vals[1:]):
            continue
        migrated.append(_migrate_row(row_vals, name_to_col))

    wb_new = Workbook()
    ws_new = wb_new.active
    ws_new.title = ws_old.title
    for ci, name in enumerate(COLUMN_ORDER, start=2):
        ws_new.cell(row=1, column=ci, value=name)
        typ, grp, com = _meta_for_column(meta, name_to_col, name)
        ws_new.cell(row=2, column=ci, value=typ)
        ws_new.cell(row=3, column=ci, value=grp)
        ws_new.cell(row=4, column=ci, value=com)
    ws_new.cell(row=1, column=1, value="##var")
    ws_new.cell(row=2, column=1, value="##type")
    ws_new.cell(row=3, column=1, value="##group")
    ws_new.cell(row=4, column=1, value="##comment")
    for ri, row_dict in enumerate(migrated, start=5):
        for ci, name in enumerate(COLUMN_ORDER, start=2):
            ws_new.cell(row=ri, column=ci, value=row_dict.get(name))
    path_backup = path.with_suffix(".xlsx.bak_migrate_skill_layout")
    try:
        import shutil

        shutil.copy2(path, path_backup)
        print(f"[INFO] backup -> {path_backup}")
    except OSError as e:
        print(f"[WARN] backup failed: {e}")
    wb_new.save(path)
    print(f"[DONE] migrated {len(migrated)} rows -> {path}")
    return 0


if __name__ == "__main__":
    sys.path.insert(0, str(Path(__file__).resolve().parent))
    raise SystemExit(main())
