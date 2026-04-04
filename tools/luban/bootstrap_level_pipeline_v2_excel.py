from __future__ import annotations

import json
from pathlib import Path

from openpyxl import Workbook, load_workbook

_REPO = Path(__file__).resolve().parents[2]
_GEN = _REPO / "tools" / "luban" / "generated_stats"
_LEVELS = _REPO / "tables" / "levels"
_ENEMIES = _REPO / "tables" / "enemies"

## 与 stats_schema.xml LevelBaseRow 一致；LOD/性能预算见 level_performance_defaults.xlsx
_LEVEL_BASE_FIELDS: list[tuple[str, str, str, object]] = [
    ("spawn_interval_seconds", "float", "Spawn interval seconds", 5.0),
    ("auto_complete_after_seconds", "float", "Auto-complete delay seconds", 0.0),
]


def _load_json(name: str) -> list:
    path = _GEN / name
    return json.loads(path.read_text(encoding="utf-8"))


def _ensure_sheet_column(ws, key: str, value_type: str, comment: str) -> int:
    for col in range(2, ws.max_column + 1):
        if str(ws.cell(1, col).value or "") == key:
            ws.cell(2, col, value_type)
            ws.cell(4, col, comment)
            return col
    col = ws.max_column + 1
    ws.cell(1, col, key)
    ws.cell(2, col, value_type)
    ws.cell(4, col, comment)
    return col


def _rewrite_level_wave() -> None:
    rows = _load_json("tb_level_wave.json")
    wb = Workbook()
    ws = wb.active
    headers = [
        "##var",
        "level_id",
        "wave_id",
        "priority",
        "progress_min",
        "progress_max",
        "corruption_min",
        "corruption_max",
        "pool_id",
        "draw_count",
    ]
    types = ["##type", "int", "int", "int", "float", "float", "float", "float", "int", "int"]
    comments = [
        "##comment",
        "Level id",
        "Wave id",
        "Wave priority",
        "Progress min",
        "Progress max",
        "Corruption min",
        "Corruption max",
        "Monster pool id",
        "Draw count",
    ]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * (len(headers) - 1))
    ws.append(comments)
    for row in rows:
        ws.append(
            [
                None,
                row.get("level_id"),
                row.get("wave_id"),
                row.get("priority"),
                row.get("progress_min"),
                row.get("progress_max"),
                row.get("corruption_min"),
                row.get("corruption_max"),
                row.get("pool_id"),
                row.get("draw_count"),
            ]
        )
    out = _LEVELS / "level_wave.xlsx"
    wb.save(out)
    print(f"[OK] wrote {out}")


def _write_level_monster_pool_entry() -> None:
    rows = _load_json("tb_level_monster_pool_entry.json")
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "pool_id", "entry_id", "weight", "group_id"]
    types = ["##type", "int", "int", "int", "int"]
    comments = ["##comment", "Pool id", "Entry id", "Weight", "Monster group id"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 4)
    ws.append(comments)
    for row in rows:
        ws.append([None, row.get("pool_id"), row.get("entry_id"), row.get("weight"), row.get("group_id")])
    out = _LEVELS / "level_monster_pool_entry.xlsx"
    wb.save(out)
    print(f"[OK] wrote {out}")


def _rewrite_level_monster_group() -> None:
    rows = _load_json("tb_level_monster_group.json")
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "group_id", "entry_id", "monster_id", "monster_level", "spawn_count"]
    types = ["##type", "int", "int", "int", "int", "int"]
    comments = ["##comment", "Group id", "Entry id", "Monster id", "Monster level", "Spawn count"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 5)
    ws.append(comments)
    for row in rows:
        ws.append(
            [
                None,
                row.get("group_id"),
                row.get("entry_id"),
                row.get("monster_id"),
                row.get("monster_level"),
                row.get("spawn_count"),
            ]
        )
    out = _LEVELS / "level_monster_group.xlsx"
    wb.save(out)
    print(f"[OK] wrote {out}")


def _patch_level_base() -> None:
    rows = _load_json("tb_level_base.json")
    by_level_id: dict[int, dict] = {}
    for row in rows:
        try:
            level_id = int(row.get("level_id", 0))
        except Exception:
            continue
        if level_id > 0:
            by_level_id[level_id] = row

    path = _LEVELS / "level_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active

    level_id_col = _ensure_sheet_column(ws, "level_id", "int", "Level id")
    field_columns: dict[str, tuple[int, object]] = {}
    for key, value_type, comment, default in _LEVEL_BASE_FIELDS:
        field_columns[key] = (_ensure_sheet_column(ws, key, value_type, comment), default)

    for row_idx in range(5, ws.max_row + 1):
        level_id_raw = ws.cell(row_idx, level_id_col).value
        if level_id_raw is None:
            continue
        try:
            level_id = int(level_id_raw)
        except Exception:
            continue
        source_row = by_level_id.get(level_id, {})
        for key, (col, default) in field_columns.items():
            ws.cell(row_idx, col, source_row.get(key, default))

    wb.save(path)
    print(f"[OK] patched {path}")


def _patch_monster_base() -> None:
    path = _ENEMIES / "monster_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    headers = [str(ws.cell(1, c).value or "") for c in range(2, ws.max_column + 1)]
    if "corruption_value" not in headers:
        col = ws.max_column + 1
        ws.cell(1, col, "corruption_value")
        ws.cell(2, col, "float")
        ws.cell(4, col, "Map corruption contribution")
    hmap = {str(ws.cell(1, c).value): c for c in range(2, ws.max_column + 1) if ws.cell(1, c).value}
    cv_col = hmap.get("corruption_value")
    monsters = _load_json("tb_monster_base.json")
    by_key: dict[tuple[int, int], dict] = {}
    for monster in monsters:
        by_key[(int(monster["monster_id"]), int(monster["monster_level"]))] = monster
    for row_idx in range(5, ws.max_row + 1):
        monster_id = ws.cell(row_idx, hmap.get("monster_id", 2)).value
        monster_level = ws.cell(row_idx, hmap.get("monster_level", 3)).value
        if monster_id is None:
            continue
        key = (int(monster_id), int(monster_level or 1))
        monster = by_key.get(key)
        if monster and cv_col:
            ws.cell(row_idx, cv_col, float(monster.get("corruption_value", 0.0)))
    wb.save(path)
    print(f"[OK] patched {path}")


def main() -> int:
    _rewrite_level_wave()
    _write_level_monster_pool_entry()
    _rewrite_level_monster_group()
    _patch_level_base()
    _patch_monster_base()
    batch_path = _LEVELS / "level_batch.xlsx"
    if batch_path.exists():
        batch_path.unlink()
        print(f"[OK] removed legacy {batch_path}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
