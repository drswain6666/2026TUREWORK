from __future__ import annotations

import json
import sys
from datetime import datetime, timezone
from pathlib import Path

_luban_dir = Path(__file__).resolve().parent
if str(_luban_dir) not in sys.path:
    sys.path.insert(0, str(_luban_dir))

from skill_row_params import (
    is_passive_skill_type,
    parse_parameters_dict,
    pop_sustained_from_params,
    sustained_from_flat_row,
)


def _load_json(path: Path):
    return json.loads(path.read_text(encoding="utf-8"))


def _json_field(raw: str):
    raw = str(raw or "").strip()
    if not raw:
        return {}
    return json.loads(raw)


def _json_bool(raw, default: bool = False) -> bool:
    if isinstance(raw, bool):
        return raw
    text = str(raw or "").strip().lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    return default


def _normalize_skill_type(raw: str) -> str:
    value = str(raw or "").strip()
    if value in {
        "basic_attack",
        "passive_ability",
        "hero_passive_skill",
        "active_skill",
        "passive_skill",
        "sustained_skill",
    }:
        return value
    return "active_skill"


def _normalize_range_authority(raw) -> str:
    if raw is None:
        return "cast"
    if isinstance(raw, (int, float)) and abs(float(raw)) < 1e-9:
        return "cast"
    value = str(raw).strip().lower()
    if value in ("", "0", "0.0"):
        return "cast"
    if value in {"cast", "hitbox"}:
        return value
    return "cast"


def _derive_level_stats_res_path(base_stats_res_path: str, skill_id: str, level: int) -> str:
    import re

    m = re.search(rf"^res://resources/stats/abilities/([^/]+)/{re.escape(skill_id)}\.tres$", base_stats_res_path)
    if m:
        owner = m.group(1)
        return f"res://resources/stats/abilities/levels/{owner}_{skill_id}_lv{level}.tres"
    return f"res://resources/stats/abilities/levels/{skill_id}_lv{level}.tres"


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    generated_dir = repo_root / "tools" / "luban" / "generated_skill"
    output_path = repo_root / "resources" / "luban_json" / "skill_db.json"

    base_rows = _load_json(generated_dir / "tb_skill_base.json")
    binding_rows = _load_json(generated_dir / "tb_skill_bindings.json")
    constants_rows = _load_json(generated_dir / "tb_skill_progression_constants.json")
    attribute_pool_rows: list = []
    attr_pool_path = generated_dir / "tb_attribute_pool.json"
    if attr_pool_path.exists():
        attribute_pool_rows = _load_json(attr_pool_path)
        if not isinstance(attribute_pool_rows, list):
            attribute_pool_rows = []

    rows_by_skill: dict[str, list[dict]] = {}
    for row in base_rows:
        skill_id = str(row.get("skill_id", ""))
        if skill_id == "":
            continue
        rows_by_skill.setdefault(skill_id, []).append(row)

    skills: dict[str, dict] = {}
    for skill_id, rows in rows_by_skill.items():
        rows_sorted = sorted(rows, key=lambda x: int(x.get("level", 1)))
        base_row = rows_sorted[0]
        initial_level = int(base_row.get("level", 1))
        max_level = int(rows_sorted[-1].get("level", initial_level))
        level_stats_paths: dict[str, str] = {}
        for row in rows_sorted:
            level = int(row.get("level", 1))
            row_stats_path = str(row.get("stats_path", ""))
            if level == 1:
                row_stats_path = _derive_level_stats_res_path(str(base_row.get("stats_path", "")), skill_id, 1)
            level_stats_paths[str(level)] = row_stats_path

        energy_cost: float = float(base_row.get("energy_cost", 0.0))
        skill_type: str = _normalize_skill_type(base_row.get("skill_type", "active_skill"))
        params: dict = parse_parameters_dict(base_row.get("parameters_json", ""))
        params = dict(params)
        s1, s2, s3 = pop_sustained_from_params(params)
        # 兼容旧版 Excel/Luban 行内顶栏 sustained_*（迁移前中间 JSON）
        os1, os2, os3 = sustained_from_flat_row(base_row)
        s1, s2, s3 = max(s1, os1), max(s2, os2), max(s3, os3)
        skills[skill_id] = {
            "skill_id": skill_id,
            "initial_level": initial_level,
            "max_level": max_level,
            "level_stats_paths": level_stats_paths,
            "skill_type": skill_type,
            "skill_name": str(base_row.get("skill_name", "")),
            "description": str(base_row.get("description", "")),
            "is_passive": is_passive_skill_type(skill_type),
            "cooldown": float(base_row.get("cooldown", 0.0)),
            "windup_duration": float(base_row.get("windup_duration", 0.0)),
            "active_duration": float(base_row.get("active_duration", 0.0)),
            "recovery_duration": float(base_row.get("recovery_duration", 0.0)),
            "can_move_during_recovery": _json_bool(base_row.get("can_move_during_recovery", True), True),
            "energy_cost": energy_cost,
            "sustained_energy_drain_per_second": s1,
            "sustained_energy_drain_per_basic_attack": s2,
            "sustained_stamina_drain_per_second": s3,
            "tracking_range": float(base_row.get("tracking_range", 0.0)),
            "ability_range": float(base_row.get("ability_range", 0.0)),
            "range_authority": _normalize_range_authority(base_row.get("range_authority", "cast")),
            "icon_path": str(base_row.get("icon_path", "")),
            "stats_path": str(base_row.get("stats_path", "")),
            "ability_scene_path": str(base_row.get("ability_scene_path", "")),
            "damage_strategy": _json_field(base_row.get("damage_strategy_json", "")),
            "parameters": params,
        }

    bindings: list[dict] = []
    for row in binding_rows:
        bindings.append(
            {
                "owner_id": str(row.get("owner_id", "")),
                "owner_scene_path": str(row.get("owner_scene_path", "")),
                "slot_name": str(row.get("slot_name", "")),
                "skill_id": str(row.get("skill_id", "")),
                "skill_scene_path": str(row.get("skill_scene_path", "")),
                "min_learn_level": int(row.get("min_learn_level", 0)),
            }
        )

    progression_constants: dict[str, int] = {
        "upgrade_cost_constant": 1,
        "initial_skill_points": 0,
        "skill_points_per_level": 0,
        "attribute_select_unlock_level": 0,
    }
    if isinstance(constants_rows, list) and len(constants_rows) > 0 and isinstance(constants_rows[0], dict):
        row = constants_rows[0]
        progression_constants = {
            "upgrade_cost_constant": int(row.get("upgrade_cost_constant", 1)),
            "initial_skill_points": int(row.get("initial_skill_points", 0)),
            "skill_points_per_level": int(row.get("skill_points_per_level", 0)),
            "attribute_select_unlock_level": int(row.get("attribute_select_unlock_level", 0)),
        }

    attribute_entries: list[dict] = []
    for row in attribute_pool_rows:
        if not isinstance(row, dict):
            continue
        attribute_entries.append(
            {
                "entry_id": str(row.get("entry_id", "")),
                "character_id": str(row.get("character_id", "")),
                "level_range_min": int(row.get("level_range_min", 1)),
                "level_range_max": int(row.get("level_range_max", -1)),
                "stat_type": str(row.get("stat_type", "")),
                "modify_layer": str(row.get("modify_layer", "FLAT_ADD")),
                "quality": str(row.get("quality", "COMMON")),
                "value": float(row.get("value", 0.0)),
                "weight": int(row.get("weight", 1)),
            }
        )

    output_obj = {
        "schema_version": "1.0.0",
        "generated_at": datetime.now(timezone.utc).isoformat(),
        "progression_constants": progression_constants,
        "skills": skills,
        "bindings": bindings,
        "attribute_pool": attribute_entries,
    }
    output_path.write_text(json.dumps(output_obj, ensure_ascii=False, indent=2), encoding="utf-8")

    pool_db_path = repo_root / "resources" / "luban_json" / "attribute_pool_db.json"
    pool_db_path.parent.mkdir(parents=True, exist_ok=True)
    pool_db_path.write_text(
        json.dumps(
            {
                "schema_version": "1.0.0",
                "generated_at": datetime.now(timezone.utc).isoformat(),
                "entries": attribute_entries,
            },
            ensure_ascii=False,
            indent=2,
        ),
        encoding="utf-8",
    )
    print(f"[DONE] generated attribute pool db: {pool_db_path.as_posix()}")
    print(f"[DONE] generated skill db: {output_path.as_posix()}")
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] failed to merge Luban JSON to skill_db.json")
        print(f"        {exc}")
        raise SystemExit(1)
