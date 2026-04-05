from __future__ import annotations

import json
from datetime import datetime, timezone
from pathlib import Path


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _load_json_or_default(path: Path, default):
    if not path.exists():
        return default
    return _load_json(path)


def _dump_json_utf8(obj: dict) -> str:
    return json.dumps(obj, ensure_ascii=False, indent=2) + "\n"


def _to_keyed(rows: list[dict], key_field: str) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for row in rows:
        row = _sanitize_row(row)
        key = str(row[key_field])
        out[key] = row
    return out


def _to_composite_keyed(rows: list[dict], first: str, second: str) -> dict[str, dict]:
    out: dict[str, dict] = {}
    for row in rows:
        row = _sanitize_row(row)
        key = f"{row[first]}:{row[second]}"
        out[key] = row
    return out


def _group_rows_by_key(rows: list[dict], key_field: str) -> dict[str, list[dict]]:
    out: dict[str, list[dict]] = {}
    for row in rows:
        key = str(row.get(key_field, "")).strip()
        if key == "":
            continue
        out.setdefault(key, []).append(row)
    return out


def _sanitize_row(row: dict) -> dict:
    clean: dict = {}
    for k, v in row.items():
        key_text = str(k)
        if key_text.startswith("##"):
            continue
        clean[key_text] = v
    return clean


def _fix_level_map_scene_paths(rows: list[dict]) -> list[dict]:
    """Godot 场景为 .tscn；误填 .scn 会导致 PackedScene 加载失败。"""
    out: list[dict] = []
    for row in rows:
        r = dict(row)
        path = str(r.get("map_scene", "")).strip()
        if path.endswith(".scn") and not path.endswith(".tscn"):
            fixed = path[:-4] + ".tscn"
            print(f"[WARN] map_scene 扩展名已自动修正: {path} -> {fixed}")
            r["map_scene"] = fixed
        out.append(r)
    return out


def _group_enemy_skill_priorities(rows: list[dict], all_monster_ids: set[str]) -> dict[str, list[dict]]:
    grouped: dict[str, list[dict]] = {}
    for row in rows:
        row = _sanitize_row(row)
        try:
            mid = str(int(row.get("monster_id", 0)))
        except Exception:
            continue
        if mid == "0":
            continue
        skill_id = str(row.get("skill_id", "")).strip()
        if skill_id == "":
            continue
        try:
            prio = int(row.get("priority", 0))
        except Exception:
            prio = 0
        enabled = row.get("enabled", True)
        if isinstance(enabled, str):
            enabled = str(enabled).strip().lower() in ("1", "true", "yes", "y")
        grouped.setdefault(mid, []).append(
            {"skill_id": skill_id, "priority": prio, "enabled": bool(enabled)}
        )
    for mid in all_monster_ids:
        grouped.setdefault(mid, [])
    for mid, lst in grouped.items():
        lst.sort(key=lambda x: int(x.get("priority", 0)), reverse=True)
    return grouped


def _pick_default_config_row(rows: list, key_field: str = "config_key") -> dict:
    clean_rows: list[dict] = [_sanitize_row(r) for r in rows]
    for row in clean_rows:
        if str(row.get(key_field, "")).strip().lower() == "default":
            out = dict(row)
            out.pop(key_field, None)
            return out
    if clean_rows:
        out = dict(clean_rows[0])
        out.pop(key_field, None)
        return out
    return {}


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_dir = repo_root / "tools" / "luban" / "generated_stats"
    config_dir = repo_root / "resources" / "luban_json"
    characters_output_path = config_dir / "characters_db.json"
    enemies_output_path = config_dir / "enemies_db.json"
    levels_output_path = config_dir / "levels_db.json"
    tasks_output_path = config_dir / "tasks_db.json"
    legacy_output_path = config_dir / "stats_db.json"

    profession_rows = _load_json(generated_dir / "tb_profession_base.json")
    monster_rows = _load_json(generated_dir / "tb_monster_base.json")
    enemy_skill_priority_rows = _load_json_or_default(generated_dir / "tb_enemy_skill_priority.json", [])
    level_exp_rows = _load_json_or_default(generated_dir / "tb_character_level_exp.json", [])
    level_base_rows = _load_json(generated_dir / "tb_level_base.json")
    level_wave_rows = _load_json(generated_dir / "tb_level_wave.json")
    level_pool_entry_rows = _load_json_or_default(
        generated_dir / "tb_level_monster_pool_entry.json", []
    )
    level_monster_group_rows = _load_json(generated_dir / "tb_level_monster_group.json")
    level_spawn_point_rows = _load_json(generated_dir / "tb_level_spawn_point.json")
    level_chest_spawn_point_rows = _load_json_or_default(
        generated_dir / "tb_level_chest_spawn_point.json", []
    )
    level_chest_schedule_rows = _load_json_or_default(
        generated_dir / "tb_level_chest_schedule.json", []
    )
    level_performance_defaults_rows = _load_json_or_default(
        generated_dir / "tb_level_performance_defaults.json", []
    )
    monster_drop_package_rows = _load_json_or_default(
        generated_dir / "tb_monster_drop_package.json", []
    )
    gameplay_const_rows = _load_json_or_default(generated_dir / "tb_character_gameplay_constants.json", [])
    task_base_rows = _load_json_or_default(generated_dir / "tb_task_base.json", [])
    task_objective_rows = _load_json_or_default(generated_dir / "tb_task_objective.json", [])
    level_task_chain_rows = _load_json_or_default(generated_dir / "tb_level_task_chain.json", [])

    generated_at = datetime.now(timezone.utc).isoformat()
    clean_profession_rows = [_sanitize_row(r) for r in profession_rows]
    clean_monster_rows = [_sanitize_row(r) for r in monster_rows]
    all_monster_ids: set[str] = set()
    for r in clean_monster_rows:
        try:
            mid = int(r.get("monster_id", 0))
            if mid > 0:
                all_monster_ids.add(str(mid))
        except Exception:
            continue
    clean_enemy_skill_rows = [_sanitize_row(r) for r in enemy_skill_priority_rows]
    enemy_skill_priorities = _group_enemy_skill_priorities(clean_enemy_skill_rows, all_monster_ids)
    clean_level_exp_rows = [_sanitize_row(r) for r in level_exp_rows]
    clean_level_base_rows = _fix_level_map_scene_paths([_sanitize_row(r) for r in level_base_rows])
    clean_level_wave_rows = [_sanitize_row(r) for r in level_wave_rows]
    clean_level_pool_entry_rows = [_sanitize_row(r) for r in level_pool_entry_rows]
    clean_level_monster_group_rows = [_sanitize_row(r) for r in level_monster_group_rows]
    clean_level_spawn_point_rows = [_sanitize_row(r) for r in level_spawn_point_rows]
    clean_level_chest_spawn_point_rows = [_sanitize_row(r) for r in level_chest_spawn_point_rows]
    clean_level_chest_schedule_rows = [_sanitize_row(r) for r in level_chest_schedule_rows]
    clean_monster_drop_package_rows = [_sanitize_row(r) for r in monster_drop_package_rows]
    clean_task_base_rows = [_sanitize_row(r) for r in task_base_rows]
    clean_task_objective_rows = [_sanitize_row(r) for r in task_objective_rows]
    clean_level_task_chain_rows = [_sanitize_row(r) for r in level_task_chain_rows]

    characters_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "professions": _to_keyed(clean_profession_rows, "profession_id"),
        "professions_by_level": _to_composite_keyed(clean_profession_rows, "profession_id", "level"),
        "level_exp_relations": clean_level_exp_rows,
        "gameplay_constants": _pick_default_config_row(gameplay_const_rows),
    }
    enemies_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "monsters": _to_keyed(clean_monster_rows, "monster_id"),
        "monsters_by_level": _to_composite_keyed(clean_monster_rows, "monster_id", "monster_level"),
        "enemy_skill_priorities": enemy_skill_priorities,
        "monster_drop_packages": clean_monster_drop_package_rows,
    }
    levels_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "levels": _to_keyed(clean_level_base_rows, "level_id"),
        "level_performance_defaults": _pick_default_config_row(level_performance_defaults_rows),
        "level_waves": clean_level_wave_rows,
        "level_monster_pool_entries": clean_level_pool_entry_rows,
        "level_monster_groups": clean_level_monster_group_rows,
        "level_spawn_points": clean_level_spawn_point_rows,
        "level_chest_spawn_points": clean_level_chest_spawn_point_rows,
        "level_chest_schedules": clean_level_chest_schedule_rows,
    }
    tasks_obj = {
        "schema_version": "1.0.0",
        "generated_at": generated_at,
        "tasks": _to_keyed(clean_task_base_rows, "task_id"),
        "task_objectives": clean_task_objective_rows,
        "task_objectives_by_task": _group_rows_by_key(clean_task_objective_rows, "task_id"),
        "level_task_chains": clean_level_task_chain_rows,
        "level_task_chains_by_level": _group_rows_by_key(clean_level_task_chain_rows, "level_id"),
    }

    config_dir.mkdir(parents=True, exist_ok=True)
    characters_output_path.write_text(_dump_json_utf8(characters_obj), encoding="utf-8")
    enemies_output_path.write_text(_dump_json_utf8(enemies_obj), encoding="utf-8")
    levels_output_path.write_text(_dump_json_utf8(levels_obj), encoding="utf-8")
    tasks_output_path.write_text(_dump_json_utf8(tasks_obj), encoding="utf-8")
    if legacy_output_path.exists():
        legacy_output_path.unlink()

    print(f"[DONE] generated characters db: {characters_output_path.as_posix()}")
    print(f"[DONE] generated enemies db: {enemies_output_path.as_posix()}")
    print(f"[DONE] generated levels db: {levels_output_path.as_posix()}")
    print(f"[DONE] generated tasks db: {tasks_output_path.as_posix()}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] failed to merge Luban JSON to split db files")
        print(f"        {exc}")
        raise SystemExit(1)
