from __future__ import annotations

from pathlib import Path
from typing import Any

from openpyxl import load_workbook


def _header_map(ws) -> dict[str, int]:
    return {
        str(ws.cell(row=1, column=col).value): col
        for col in range(2, ws.max_column + 1)
        if ws.cell(row=1, column=col).value
    }


def _is_empty_row(ws, row: int, cols: dict[str, int]) -> bool:
    for col in cols.values():
        if ws.cell(row=row, column=col).value not in (None, ""):
            return False
    return True


def _as_str(value: Any) -> str:
    if value is None:
        return ""
    return str(value).strip()


def _as_int(value: Any) -> int:
    if isinstance(value, int):
        return value
    text = _as_str(value)
    if text == "":
        raise ValueError("cannot be empty")
    return int(float(text))


def _err(errors: list[str], table: str, row: int, field: str, msg: str) -> None:
    errors.append(f"[ERROR] {table} row={row} field=[{field}] {msg}")


def _collect_rows(path: Path, required: list[str]) -> tuple[list[dict[str, Any]], list[str]]:
    wb = load_workbook(path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []
    for key in required:
        if key not in cols:
            errors.append(f"[ERROR] {path.name} missing column: {key}")
    if errors:
        return [], errors

    rows: list[dict[str, Any]] = []
    for r in range(5, ws.max_row + 1):
        if _is_empty_row(ws, r, cols):
            continue
        row = {"__row": r}
        for k in cols:
            row[k] = ws.cell(row=r, column=cols[k]).value
        rows.append(row)
    return rows, []


def main() -> int:
    repo = Path(__file__).resolve().parents[2]
    cfg_characters = repo / "config" / "characters"
    cfg_enemies = repo / "config" / "enemies"
    cfg_levels = repo / "config" / "levels"
    errors: list[str] = []

    profession_rows, e = _collect_rows(
        cfg_characters / "characters_base.xlsx",
        ["profession_id", "profession_name", "stats_path"],
    )
    errors.extend(e)
    monster_rows, e = _collect_rows(
        cfg_enemies / "monster_base.xlsx",
        ["monster_id", "monster_name", "stats_path", "enemy_scene_path"],
    )
    errors.extend(e)
    level_base_rows, e = _collect_rows(
        cfg_levels / "level_base.xlsx",
        ["level_id", "level_name", "level_config_path"],
    )
    errors.extend(e)
    level_wave_rows, e = _collect_rows(
        cfg_levels / "level_wave.xlsx",
        ["level_id", "wave_id", "wave_index", "timeline_mode"],
    )
    errors.extend(e)
    level_batch_rows, e = _collect_rows(
        cfg_levels / "level_batch.xlsx",
        ["wave_id", "batch_id", "batch_order", "batch_mode"],
    )
    errors.extend(e)
    level_group_rows, e = _collect_rows(
        cfg_levels / "level_monster_group.xlsx",
        ["batch_id", "group_id", "monster_id", "spawn_count"],
    )
    errors.extend(e)
    level_spawn_rows, e = _collect_rows(
        cfg_levels / "level_spawn_point.xlsx",
        ["level_id", "point_id", "x", "y"],
    )
    errors.extend(e)

    # 全局唯一ID：职业/怪物/关卡
    global_ids: dict[int, str] = {}

    for row in profession_rows:
        rid = row["__row"]
        try:
            pid = _as_int(row.get("profession_id"))
            if pid <= 0:
                _err(errors, "profession_base.xlsx", rid, "profession_id", "must be > 0")
            if pid in global_ids:
                _err(errors, "profession_base.xlsx", rid, "profession_id", f"global duplicate with {global_ids[pid]}")
            else:
                global_ids[pid] = "profession_base.xlsx"
        except Exception as ex:
            _err(errors, "profession_base.xlsx", rid, "profession_id", str(ex))

    monster_ids: set[int] = set()
    for row in monster_rows:
        rid = row["__row"]
        try:
            mid = _as_int(row.get("monster_id"))
            monster_ids.add(mid)
            if mid <= 0:
                _err(errors, "monster_base.xlsx", rid, "monster_id", "must be > 0")
            if mid in global_ids:
                _err(errors, "monster_base.xlsx", rid, "monster_id", f"global duplicate with {global_ids[mid]}")
            else:
                global_ids[mid] = "monster_base.xlsx"
        except Exception as ex:
            _err(errors, "monster_base.xlsx", rid, "monster_id", str(ex))

    level_ids: set[int] = set()
    for row in level_base_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            level_ids.add(lid)
            if lid <= 0:
                _err(errors, "level_base.xlsx", rid, "level_id", "must be > 0")
            if lid in global_ids:
                _err(errors, "level_base.xlsx", rid, "level_id", f"global duplicate with {global_ids[lid]}")
            else:
                global_ids[lid] = "level_base.xlsx"
        except Exception as ex:
            _err(errors, "level_base.xlsx", rid, "level_id", str(ex))

    wave_ids: set[int] = set()
    wave_level_links: dict[int, int] = {}
    for row in level_wave_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            wid = _as_int(row.get("wave_id"))
            if lid not in level_ids:
                _err(errors, "level_wave.xlsx", rid, "level_id", "not found in level_base.xlsx")
            if wid in wave_ids:
                _err(errors, "level_wave.xlsx", rid, "wave_id", "duplicate wave_id")
            wave_ids.add(wid)
            wave_level_links[wid] = lid
        except Exception as ex:
            _err(errors, "level_wave.xlsx", rid, "wave_id", str(ex))

    batch_ids: set[int] = set()
    batch_wave_links: dict[int, int] = {}
    for row in level_batch_rows:
        rid = row["__row"]
        try:
            wid = _as_int(row.get("wave_id"))
            bid = _as_int(row.get("batch_id"))
            if wid not in wave_ids:
                _err(errors, "level_batch.xlsx", rid, "wave_id", "not found in level_wave.xlsx")
            if bid in batch_ids:
                _err(errors, "level_batch.xlsx", rid, "batch_id", "duplicate batch_id")
            batch_ids.add(bid)
            batch_wave_links[bid] = wid
        except Exception as ex:
            _err(errors, "level_batch.xlsx", rid, "batch_id", str(ex))

    for row in level_group_rows:
        rid = row["__row"]
        try:
            bid = _as_int(row.get("batch_id"))
            mid = _as_int(row.get("monster_id"))
            if bid not in batch_ids:
                _err(errors, "level_monster_group.xlsx", rid, "batch_id", "not found in level_batch.xlsx")
            if mid not in monster_ids:
                _err(errors, "level_monster_group.xlsx", rid, "monster_id", "not found in monster_base.xlsx")
        except Exception as ex:
            _err(errors, "level_monster_group.xlsx", rid, "group_id", str(ex))

    for row in level_spawn_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            if lid not in level_ids:
                _err(errors, "level_spawn_point.xlsx", rid, "level_id", "not found in level_base.xlsx")
            if _as_str(row.get("point_id")) == "":
                _err(errors, "level_spawn_point.xlsx", rid, "point_id", "cannot be empty")
        except Exception as ex:
            _err(errors, "level_spawn_point.xlsx", rid, "level_id", str(ex))

    if errors:
        print("[ERROR] Stats Excel precheck failed. Please fix following issues:")
        for msg in errors:
            print(msg)
        return 1

    print("[INFO] Stats Excel precheck passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
