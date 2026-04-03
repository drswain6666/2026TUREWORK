## 将关卡管线 v2 写回 tables/levels/*.xlsx（与 stats_schema / generated_stats JSON 对齐）
from __future__ import annotations

import json
from pathlib import Path

from openpyxl import Workbook, load_workbook

_REPO = Path(__file__).resolve().parents[2]
_GEN = _REPO / "tools" / "luban" / "generated_stats"
_LEVELS = _REPO / "tables" / "levels"
_ENEMIES = _REPO / "tables" / "enemies"


def _load_json(name: str) -> list:
    p = _GEN / name
    return json.loads(p.read_text(encoding="utf-8"))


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
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * (len(headers) - 1))
    ws.append(
        ["##comment", "关卡", "波次唯一ID", "多行匹配时取最大", "进度下限", "进度上限", "感染度下限", "感染度上限", "怪物池ID", "每tick抽取次数"]
    )
    for r in rows:
        ws.append(
            [
                None,
                r.get("level_id"),
                r.get("wave_id"),
                r.get("priority"),
                r.get("progress_min"),
                r.get("progress_max"),
                r.get("corruption_min"),
                r.get("corruption_max"),
                r.get("pool_id"),
                r.get("draw_count"),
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
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 4)
    ws.append(["##comment", "池ID", "池内序号", "权重", "怪物组ID"])
    for r in rows:
        ws.append([None, r.get("pool_id"), r.get("entry_id"), r.get("weight"), r.get("group_id")])
    out = _LEVELS / "level_monster_pool_entry.xlsx"
    wb.save(out)
    print(f"[OK] wrote {out}")


def _rewrite_level_monster_group() -> None:
    rows = _load_json("tb_level_monster_group.json")
    wb = Workbook()
    ws = wb.active
    headers = ["##var", "group_id", "entry_id", "monster_id", "monster_level", "spawn_count"]
    types = ["##type", "int", "int", "int", "int", "int"]
    ws.append(headers)
    ws.append(types)
    ws.append(["##group"] + [None] * 5)
    ws.append(["##comment", "组ID", "组内序号", "怪物ID", "等级", "数量"])
    for r in rows:
        ws.append(
            [
                None,
                r.get("group_id"),
                r.get("entry_id"),
                r.get("monster_id"),
                r.get("monster_level"),
                r.get("spawn_count"),
            ]
        )
    out = _LEVELS / "level_monster_group.xlsx"
    wb.save(out)
    print(f"[OK] wrote {out}")


def _patch_level_base() -> None:
    row = _load_json("tb_level_base.json")[0]
    path = _LEVELS / "level_base.xlsx"
    wb = load_workbook(path)
    ws = wb.active
    headers = [ws.cell(1, c).value for c in range(2, ws.max_column + 1)]
    if "spawn_interval_seconds" not in headers:
        col = ws.max_column + 1
        ws.cell(1, col, "spawn_interval_seconds")
        ws.cell(2, col, "float")
        ws.cell(4, col, "关卡刷怪间隔秒")
        headers.append("spawn_interval_seconds")
    if "auto_complete_after_seconds" not in headers:
        col = ws.max_column + 1
        ws.cell(1, col, "auto_complete_after_seconds")
        ws.cell(2, col, "float")
        ws.cell(4, col, "自动胜利秒数，0=不自动结束")
    # find column indices
    hmap = {str(ws.cell(1, c).value): c for c in range(2, ws.max_column + 1) if ws.cell(1, c).value}
    si = hmap.get("spawn_interval_seconds")
    ac = hmap.get("auto_complete_after_seconds")
    for r in range(5, ws.max_row + 1):
        if ws.cell(r, 2).value is None:
            continue
        if si:
            ws.cell(r, si, row.get("spawn_interval_seconds", 5.0))
        if ac:
            ws.cell(r, ac, row.get("auto_complete_after_seconds", 0.0))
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
        ws.cell(4, col, "地图感染度贡献")
    hmap = {str(ws.cell(1, c).value): c for c in range(2, ws.max_column + 1) if ws.cell(1, c).value}
    cv_col = hmap.get("corruption_value")
    monsters = _load_json("tb_monster_base.json")
    by_key: dict[tuple[int, int], dict] = {}
    for m in monsters:
        by_key[(int(m["monster_id"]), int(m["monster_level"]))] = m
    for r in range(5, ws.max_row + 1):
        mid = ws.cell(r, hmap.get("monster_id", 2)).value
        ml = ws.cell(r, hmap.get("monster_level", 3)).value
        if mid is None:
            continue
        key = (int(mid), int(ml or 1))
        m = by_key.get(key)
        if m and cv_col:
            ws.cell(r, cv_col, float(m.get("corruption_value", 0.0)))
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
