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

## 与 stats_schema.xml LevelPerformanceDefaultsRow 一致
LEVEL_PERFORMANCE_DEFAULTS_COLUMNS: list[str] = [
    "config_key",
    "max_alive_enemies",
    "max_active_enemies",
    "inactive_enemy_interval",
    "enemy_near_radius",
    "enemy_medium_radius",
    "enemy_near_interval",
    "enemy_medium_interval",
    "enemy_far_interval",
    "enemy_crowd_collision_radius",
    "enemy_visual_range_margin",
    "enemy_full_detail_radius",
    "enemy_max_full_detail_visible",
    "enemy_max_medium_detail_visible",
    "enemy_max_collision_visible",
    "enemy_visual_medium_interval",
    "enemy_visual_crowd_interval",
    "freeze_inactive_enemy_motion",
    "disable_inactive_enemy_sensor",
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
    "corruption_value",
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
        ["level_id", "wave_id", "priority", "pool_id", "draw_count"],
    )
    errors.extend(e)
    level_pool_rows, e = _collect_rows(
        cfg_levels / "level_monster_pool_entry.xlsx",
        ["pool_id", "entry_id", "weight", "group_id"],
    )
    errors.extend(e)
    level_group_rows, e = _collect_rows(
        cfg_levels / "level_monster_group.xlsx",
        ["group_id", "entry_id", "monster_id", "spawn_count"],
    )
    errors.extend(e)
    level_spawn_rows, e = _collect_rows(
        cfg_levels / "level_spawn_point.xlsx",
        ["level_id", "point_id", "x", "y"],
    )
    errors.extend(e)
    level_chest_spawn_rows, e = _collect_rows(
        cfg_levels / "level_chest_spawn_point.xlsx",
        ["level_id", "point_id", "x", "y"],
    )
    errors.extend(e)
    level_chest_schedule_rows, e = _collect_rows(
        cfg_levels / "level_chest_schedule.xlsx",
        [
            "level_id",
            "schedule_id",
            "spawn_point_ids",
            "time_mode",
            "time_value",
            "spawn_mode",
            "probability",
            "chest_scene_path",
        ],
    )
    errors.extend(e)

    _wb_lpd = load_workbook(cfg_levels / "level_performance_defaults.xlsx")
    errors.extend(
        _validate_columns_and_types(
            _wb_lpd.active,
            LEVEL_PERFORMANCE_DEFAULTS_COLUMNS,
            "level_performance_defaults.xlsx",
        )
    )
    _wb_lpd.close()

    level_perf_rows, e = _collect_rows(
        cfg_levels / "level_performance_defaults.xlsx",
        ["config_key", "max_alive_enemies"],
    )
    errors.extend(e)
    monster_drop_rows, e = _collect_rows(
        cfg_enemies / "monster_drop_package.xlsx",
        ["monster_id", "package_id"],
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
    wave_pool_links: dict[int, tuple[int, int]] = {}
    for row in level_wave_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            wid = _as_int(row.get("wave_id"))
            pool_id = _as_int(row.get("pool_id"))
            if lid not in level_ids:
                _err(errors, "level_wave.xlsx", rid, "level_id", "not found in level_base.xlsx")
            if wid in wave_ids:
                _err(errors, "level_wave.xlsx", rid, "wave_id", "duplicate wave_id")
            if pool_id <= 0:
                _err(errors, "level_wave.xlsx", rid, "pool_id", "must be > 0")
            wave_ids.add(wid)
            wave_pool_links[wid] = (pool_id, rid)
        except Exception as ex:
            _err(errors, "level_wave.xlsx", rid, "wave_id", str(ex))

    pool_ids: set[int] = set()
    pool_entry_keys: set[tuple[int, int]] = set()
    for row in level_pool_rows:
        rid = row["__row"]
        try:
            pid = _as_int(row.get("pool_id"))
            eid = _as_int(row.get("entry_id"))
            gid = _as_int(row.get("group_id"))
            if pid <= 0:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "pool_id", "must be > 0")
            if eid <= 0:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "entry_id", "must be > 0")
            if _as_int(row.get("weight", 0)) <= 0:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "weight", "must be > 0")
            if gid <= 0:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "group_id", "must be > 0")
            key = (pid, eid)
            if key in pool_entry_keys:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "entry_id", "duplicate pool_id+entry_id")
            pool_entry_keys.add(key)
            pool_ids.add(pid)
        except Exception as ex:
            _err(errors, "level_monster_pool_entry.xlsx", rid, "pool_id", str(ex))

    for wid, pair in wave_pool_links.items():
        pid, rid = pair
        if pid not in pool_ids:
            _err(
                errors,
                "level_wave.xlsx",
                rid,
                "pool_id",
                "wave_id=%d pool_id=%d not found in pool_entry table" % (wid, pid),
            )

    group_ids: set[int] = set()
    group_entry_keys: set[tuple[int, int]] = set()
    for row in level_group_rows:
        rid = row["__row"]
        try:
            gid = _as_int(row.get("group_id"))
            eid = _as_int(row.get("entry_id"))
            mid = _as_int(row.get("monster_id"))
            if gid <= 0:
                _err(errors, "level_monster_group.xlsx", rid, "group_id", "must be > 0")
            if eid <= 0:
                _err(errors, "level_monster_group.xlsx", rid, "entry_id", "must be > 0")
            gkey = (gid, eid)
            if gkey in group_entry_keys:
                _err(errors, "level_monster_group.xlsx", rid, "entry_id", "duplicate group_id+entry_id")
            group_entry_keys.add(gkey)
            group_ids.add(gid)
            if mid not in monster_ids:
                _err(errors, "level_monster_group.xlsx", rid, "monster_id", "not found in monster_base.xlsx")
        except Exception as ex:
            _err(errors, "level_monster_group.xlsx", rid, "group_id", str(ex))

    for row in level_pool_rows:
        rid = row["__row"]
        try:
            gid = _as_int(row.get("group_id"))
            if gid not in group_ids:
                _err(errors, "level_monster_pool_entry.xlsx", rid, "group_id", "not found in level_monster_group.xlsx")
        except Exception as ex:
            _err(errors, "level_monster_pool_entry.xlsx", rid, "group_id", str(ex))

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

    for row in level_chest_spawn_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            if lid not in level_ids:
                _err(errors, "level_chest_spawn_point.xlsx", rid, "level_id", "not found in level_base.xlsx")
            if _as_str(row.get("point_id")) == "":
                _err(errors, "level_chest_spawn_point.xlsx", rid, "point_id", "cannot be empty")
        except Exception as ex:
            _err(errors, "level_chest_spawn_point.xlsx", rid, "level_id", str(ex))

    for row in level_chest_schedule_rows:
        rid = row["__row"]
        try:
            lid = _as_int(row.get("level_id"))
            if lid not in level_ids:
                _err(errors, "level_chest_schedule.xlsx", rid, "level_id", "not found in level_base.xlsx")
            sid = _as_int(row.get("schedule_id"))
            if sid <= 0:
                _err(errors, "level_chest_schedule.xlsx", rid, "schedule_id", "must be > 0")
            if _as_str(row.get("chest_scene_path")) == "":
                _err(errors, "level_chest_schedule.xlsx", rid, "chest_scene_path", "cannot be empty")
            if _as_str(row.get("spawn_point_ids")) == "":
                _err(errors, "level_chest_schedule.xlsx", rid, "spawn_point_ids", "cannot be empty")
        except Exception as ex:
            _err(errors, "level_chest_schedule.xlsx", rid, "level_id", str(ex))

    if len(level_perf_rows) != 1:
        errors.append(
            "[ERROR] level_performance_defaults.xlsx must have exactly 1 data row (config_key=default)"
        )
    for row in level_perf_rows:
        rid = row["__row"]
        try:
            ck = _as_str(row.get("config_key")).lower()
            if ck != "default":
                _err(errors, "level_performance_defaults.xlsx", rid, "config_key", "must be default")
            if _as_int(row.get("max_alive_enemies")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "max_alive_enemies", "must be > 0")
            if _as_int(row.get("max_active_enemies")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "max_active_enemies", "must be > 0")
            if _as_int(row.get("inactive_enemy_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "inactive_enemy_interval", "must be > 0")
            near = float(row.get("enemy_near_radius"))
            med = float(row.get("enemy_medium_radius"))
            if near < 0.0 or med < near:
                _err(
                    errors,
                    "level_performance_defaults.xlsx",
                    rid,
                    "enemy_medium_radius",
                    "must be >= enemy_near_radius",
                )
            if _as_int(row.get("enemy_near_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_near_interval", "must be > 0")
            if _as_int(row.get("enemy_medium_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_medium_interval", "must be > 0")
            if _as_int(row.get("enemy_far_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_far_interval", "must be > 0")
            if float(row.get("enemy_crowd_collision_radius")) < 0.0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_crowd_collision_radius", "must be >= 0")
            if float(row.get("enemy_visual_range_margin")) < 0.0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_visual_range_margin", "must be >= 0")
            if float(row.get("enemy_full_detail_radius")) < 0.0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_full_detail_radius", "must be >= 0")
            if _as_int(row.get("enemy_max_full_detail_visible")) < 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_max_full_detail_visible", "must be >= 0")
            if _as_int(row.get("enemy_max_medium_detail_visible")) < 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_max_medium_detail_visible", "must be >= 0")
            if _as_int(row.get("enemy_max_collision_visible")) < 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_max_collision_visible", "must be >= 0")
            if _as_int(row.get("enemy_visual_medium_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_visual_medium_interval", "must be > 0")
            if _as_int(row.get("enemy_visual_crowd_interval")) <= 0:
                _err(errors, "level_performance_defaults.xlsx", rid, "enemy_visual_crowd_interval", "must be > 0")
        except Exception as ex:
            _err(errors, "level_performance_defaults.xlsx", rid, "max_alive_enemies", str(ex))

    for row in monster_drop_rows:
        rid = row["__row"]
        try:
            mid = _as_int(row.get("monster_id"))
            if mid not in monster_ids:
                _err(errors, "monster_drop_package.xlsx", rid, "monster_id", "not found in monster_base.xlsx")
            if _as_int(row.get("package_id")) <= 0:
                _err(errors, "monster_drop_package.xlsx", rid, "package_id", "must be > 0 (int)")
        except Exception as ex:
            _err(errors, "monster_drop_package.xlsx", rid, "monster_id", str(ex))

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
