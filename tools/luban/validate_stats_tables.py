from __future__ import annotations

import sys
from pathlib import Path
from typing import Any

from openpyxl import load_workbook

_TOOLS_LUBAN_DIR = str(Path(__file__).resolve().parent)
if _TOOLS_LUBAN_DIR not in sys.path:
    sys.path.insert(0, _TOOLS_LUBAN_DIR)

from validate_buff_db_json import validate_buff_db_json

## 与 stats_schema.xml ProfessionBaseRow、sync_stats_json_to_tres 等级行写入字段一致（缺列即失败，尽早暴露）
CHARACTER_LEVEL_STAT_COLUMNS: list[str] = [
    "profession_id",
    "level",
    "profession_name",
    "stats_path",
    "character_scene_path",
    "max_health",
    "speed",
    "attack_power",
    "attack_speed",
    "defense",
    "crit_rate",
    "crit_damage",
    "footstep_interval",
    "shield_max",
    "shield_current",
    "shield_regen_per_second",
    "shield_unbroken_recovery_delay",
    "shield_broken_recovery_delay",
    "shield_type",
    "shield_priority",
    "energy_max",
    "energy_current",
    "energy_regen_per_second",
    "health_regen_per_second",
    "attack_range_points",
]

## 与 stats_schema.xml EnemySkillPriorityRow 一致
ENEMY_SKILL_PRIORITY_COLUMNS: list[str] = [
    "monster_id",
    "skill_id",
    "priority",
    "enabled",
]

## 与 stats_schema.xml MonsterBaseRow、LevelBaseStatsEntry 一致
MONSTER_LEVEL_STAT_COLUMNS: list[str] = [
    "monster_id",
    "monster_level",
    "monster_name",
    "monster_display_name",
    "stats_path",
    "enemy_scene_path",
    "movement_type",
    "max_health",
    "speed",
    "attack_power",
    "attack_speed",
    "defense",
    "crit_rate",
    "crit_damage",
    "shield_max",
    "shield_current",
    "shield_regen_per_second",
    "shield_unbroken_recovery_delay",
    "shield_broken_recovery_delay",
    "shield_type",
    "shield_priority",
    "energy_max",
    "energy_current",
    "energy_regen_per_second",
    "health_regen_per_second",
    "attack_range_points",
    "exp_reward",
]


def _validate_columns_and_types(ws, required_vars: list[str], table_label: str) -> list[str]:
    cols = _header_map(ws)
    out: list[str] = []
    for key in required_vars:
        if key not in cols:
            out.append(f"[ERROR] {table_label} missing column: {key}")
            continue
        c = cols[key]
        t = ws.cell(row=2, column=c).value
        if t is None or str(t).strip() == "":
            out.append(f"[ERROR] {table_label} column [{key}] missing ##type (row 2)")
    return out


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
    cfg_characters = repo / "tables" / "characters"
    cfg_enemies = repo / "tables" / "enemies"
    cfg_levels = repo / "tables" / "levels"
    errors: list[str] = []

    _wb_c = load_workbook(cfg_characters / "characters_base.xlsx")
    errors.extend(_validate_columns_and_types(_wb_c.active, CHARACTER_LEVEL_STAT_COLUMNS, "characters_base.xlsx"))
    _wb_c.close()

    _wb_m = load_workbook(cfg_enemies / "monster_base.xlsx")
    errors.extend(_validate_columns_and_types(_wb_m.active, MONSTER_LEVEL_STAT_COLUMNS, "monster_base.xlsx"))
    _wb_m.close()

    _wb_esp = load_workbook(cfg_enemies / "enemy_skill_priority.xlsx")
    errors.extend(_validate_columns_and_types(_wb_esp.active, ENEMY_SKILL_PRIORITY_COLUMNS, "enemy_skill_priority.xlsx"))
    _wb_esp.close()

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
    enemy_skill_priority_rows, e = _collect_rows(
        cfg_enemies / "enemy_skill_priority.xlsx",
        ["monster_id", "skill_id", "priority", "enabled"],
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
    gameplay_const_rows, e = _collect_rows(
        cfg_characters / "character_gameplay_constants.xlsx",
        ["config_key", "pickup_range", "move_target_tolerance"],
    )
    errors.extend(e)

    _string_stat_keys: frozenset[str] = frozenset(
        {"profession_name", "stats_path", "character_scene_path", "monster_name", "enemy_scene_path"}
    )

    for row in profession_rows:
        rid = row["__row"]
        for key in CHARACTER_LEVEL_STAT_COLUMNS:
            v = row.get(key)
            if key in _string_stat_keys:
                if v is None or str(v).strip() == "":
                    _err(errors, "characters_base.xlsx", rid, key, "cannot be empty")
            elif v is None:
                _err(errors, "characters_base.xlsx", rid, key, "cannot be empty (sync requires cell value)")

    for row in monster_rows:
        rid = row["__row"]
        for key in MONSTER_LEVEL_STAT_COLUMNS:
            v = row.get(key)
            if key in _string_stat_keys:
                if key == "monster_display_name":
                    continue
                if v is None or str(v).strip() == "":
                    _err(errors, "monster_base.xlsx", rid, key, "cannot be empty")
            elif v is None:
                _err(errors, "monster_base.xlsx", rid, key, "cannot be empty (sync requires cell value)")

    profession_keys: set[tuple[int, int]] = set()
    profession_ids: set[int] = set()
    for row in profession_rows:
        rid = row["__row"]
        try:
            pid = _as_int(row.get("profession_id"))
            level = _as_int(row.get("level"))
            if pid <= 0:
                _err(errors, "profession_base.xlsx", rid, "profession_id", "must be > 0")
            if level <= 0:
                _err(errors, "profession_base.xlsx", rid, "level", "must be > 0")
            key = (pid, level)
            if key in profession_keys:
                _err(errors, "profession_base.xlsx", rid, "level", "duplicate profession_id+level")
            profession_keys.add(key)
            profession_ids.add(pid)
        except Exception as ex:
            _err(errors, "profession_base.xlsx", rid, "profession_id", str(ex))

    monster_keys: set[tuple[int, int]] = set()
    monster_ids: set[int] = set()
    for row in monster_rows:
        rid = row["__row"]
        try:
            mid = _as_int(row.get("monster_id"))
            mlevel = _as_int(row.get("monster_level"))
            if mid <= 0:
                _err(errors, "monster_base.xlsx", rid, "monster_id", "must be > 0")
            if mlevel <= 0:
                _err(errors, "monster_base.xlsx", rid, "monster_level", "must be > 0")
            key = (mid, mlevel)
            if key in monster_keys:
                _err(errors, "monster_base.xlsx", rid, "monster_level", "duplicate monster_id+monster_level")
            monster_keys.add(key)
            monster_ids.add(mid)
        except Exception as ex:
            _err(errors, "monster_base.xlsx", rid, "monster_id", str(ex))

    for row in enemy_skill_priority_rows:
        rid = row["__row"]
        try:
            mid = _as_int(row.get("monster_id"))
            if mid not in monster_ids:
                _err(errors, "enemy_skill_priority.xlsx", rid, "monster_id", "not found in monster_base.xlsx")
            if _as_str(row.get("skill_id")) == "":
                _err(errors, "enemy_skill_priority.xlsx", rid, "skill_id", "cannot be empty")
            _as_int(row.get("priority"))
        except Exception as ex:
            _err(errors, "enemy_skill_priority.xlsx", rid, "monster_id", str(ex))

    level_ids: set[int] = set()
    for row in level_base_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            if lid <= 0:
                _err(errors, "level_base.xlsx", rid, "level_id", "must be > 0")
            if lid in level_ids:
                _err(errors, "level_base.xlsx", rid, "level_id", "duplicate level_id")
            level_ids.add(lid)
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

    if len(gameplay_const_rows) != 1:
        errors.append(
            "[ERROR] character_gameplay_constants.xlsx must have exactly 1 data row (config_key=default)"
        )
    for row in gameplay_const_rows:
        rid = row["__row"]
        try:
            ck = _as_str(row.get("config_key")).lower()
            if ck != "default":
                _err(errors, "character_gameplay_constants.xlsx", rid, "config_key", "must be default")
            pr = float(row.get("pickup_range"))
            mt = float(row.get("move_target_tolerance"))
            if pr <= 0:
                _err(errors, "character_gameplay_constants.xlsx", rid, "pickup_range", "must be > 0")
            if mt <= 0:
                _err(errors, "character_gameplay_constants.xlsx", rid, "move_target_tolerance", "must be > 0")
        except Exception as ex:
            _err(errors, "character_gameplay_constants.xlsx", rid, "pickup_range", str(ex))

    if errors:
        print("[ERROR] Stats Excel precheck failed. Please fix following issues:")
        for msg in errors:
            print(msg)
        return 1

    buff_errs = validate_buff_db_json(repo / "resources" / "luban_json" / "buff_db.json")
    if buff_errs:
        print("[ERROR] Merged buff_db.json validation failed:")
        for msg in buff_errs:
            print(msg)
        return 1

    print("[INFO] Stats Excel precheck passed.")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
