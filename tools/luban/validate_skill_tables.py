from __future__ import annotations

import json
import sys
from pathlib import Path
from typing import Any

from openpyxl import load_workbook

_TOOLS_LUBAN_DIR = str(Path(__file__).resolve().parent)
if _TOOLS_LUBAN_DIR not in sys.path:
    sys.path.insert(0, _TOOLS_LUBAN_DIR)

from luban_asset_paths import validate_res_icon_path


REQUIRED_BASE_COLUMNS = [
    "skill_id",
    "level",
    "skill_name",
    "description",
    "skill_type",
    "icon_path",
    "cooldown",
    "windup_duration",
    "active_duration",
    "recovery_duration",
    "can_move_during_recovery",
    "energy_cost",
    "tracking_range",
    "ability_range",
    "range_authority",
    "stats_path",
    "ability_scene_path",
    "damage_strategy_json",
    "parameters_json",
]

REQUIRED_BINDING_COLUMNS = [
    "owner_id",
    "skill_id",
    "skill_name",
    "min_learn_level",
    "default_granted_level",
]

REQUIRED_CONSTANTS_COLUMNS = [
    "upgrade_cost_constant",
    "initial_skill_points",
    "skill_points_per_level",
    "attribute_select_unlock_level",
]

VALID_SKILL_TYPES = {
    "basic_attack",
    "passive_ability",
    "hero_passive_skill",
    "active_skill",
    "passive_skill",
    "sustained_skill",
}

VALID_RANGE_AUTHORITIES = frozenset({"cast", "hitbox"})

REQUIRED_ATTRIBUTE_POOL_COLUMNS = [
    "entry_id",
    "character_id",
    "level_range_min",
    "level_range_max",
    "stat_type",
    "modify_layer",
    "quality",
    "value",
    "weight",
]

VALID_ATTRIBUTE_STAT_TYPES = {
    "MAX_HEALTH",
    "CURRENT_HEALTH",
    "MAX_ENERGY",
    "CURRENT_ENERGY",
    "MOVE_SPEED",
    "ATTACK_POWER",
    "ATTACK_SPEED",
    "DEFENSE",
    "CRIT_RATE",
    "CRIT_DAMAGE",
    "ENERGY_REGEN",
    "ABILITY_RANGE_BONUS",
    "HEALTH_REGEN",
    "ATTACK_RANGE_POINTS",
}

VALID_ATTRIBUTE_QUALITIES = frozenset({"COMMON", "RARE", "EPIC", "LEGENDARY"})
VALID_MODIFY_LAYERS = frozenset({"FLAT_ADD", "PERCENT_ADD", "PERCENT_MULT", "FINAL_ADD"})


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


def _normalize_range_authority_cell(value: Any) -> str:
    """Excel 可能把空列或误填写成数字 0；与导表脚本一致，默认视为 cast。"""
    if value is None:
        return "cast"
    if isinstance(value, (int, float)) and abs(float(value)) < 1e-9:
        return "cast"
    s = str(value).strip().lower()
    if s in ("", "0", "0.0"):
        return "cast"
    return s


def _parse_bool(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    text = _as_str(value).lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    raise ValueError(f"invalid bool value: {value}")


def _parse_float(value: Any) -> float:
    if isinstance(value, (int, float)):
        return float(value)
    text = _as_str(value)
    if text == "":
        raise ValueError("cannot be empty")
    return float(text)


def _excel_cell_name(col_index: int, row: int) -> str:
    col_name = ""
    n = col_index
    while n > 0:
        n, rem = divmod(n - 1, 26)
        col_name = chr(ord("A") + rem) + col_name
    return f"{col_name}{row}"


def _err(
    errors: list[str],
    table_name: str,
    row: int,
    field: str,
    message: str,
    *,
    skill_id: str = "",
    value: Any | None = None,
    col_index: int | None = None,
    hint: str = "",
) -> None:
    parts: list[str] = [f"[ERROR] {table_name} row={row} field=[{field}]"]
    if skill_id:
        parts.append(f"skill_id={skill_id}")
    if col_index is not None:
        parts.append(f"cell={_excel_cell_name(col_index, row)}")
    if value is not None:
        parts.append(f"value={value!r}")
    parts.append(message)
    if hint:
        parts.append(f"hint={hint}")
    errors.append(" | ".join(parts))


def validate_skill_base(base_path: Path) -> tuple[set[str], dict[str, str], dict[str, str], list[str]]:
    wb = load_workbook(base_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_BASE_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] skill_base.xlsx missing column: {key}")
    if errors:
        return set(), {}, {}, errors

    seen_level_keys: set[tuple[str, int]] = set()
    levels_by_skill: dict[str, set[int]] = {}
    seen_ids: set[str] = set()
    skill_type_by_id: dict[str, str] = {}
    skill_name_by_id: dict[str, str] = {}
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue

        skill_id = _as_str(ws.cell(row=row, column=cols["skill_id"]).value)
        if not skill_id:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "skill_id",
                "cannot be empty",
                value=ws.cell(row=row, column=cols["skill_id"]).value,
                col_index=cols["skill_id"],
                hint="请填写纯数字字符串，例如 20011",
            )
            continue
        if not skill_id.isdigit():
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "skill_id",
                "must be numeric string",
                skill_id=skill_id,
                value=ws.cell(row=row, column=cols["skill_id"]).value,
                col_index=cols["skill_id"],
                hint="仅允许数字字符，不允许字母与空格",
            )
        seen_ids.add(skill_id)
        try:
            level = int(_parse_float(ws.cell(row=row, column=cols["level"]).value))
        except Exception as exc:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "level",
                str(exc),
                skill_id=skill_id,
                value=ws.cell(row=row, column=cols["level"]).value,
                col_index=cols["level"],
            )
            continue
        if level <= 0:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "level",
                "must be >= 1",
                skill_id=skill_id,
                value=level,
                col_index=cols["level"],
            )
        key = (skill_id, level)
        if key in seen_level_keys:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "level",
                f"duplicate skill_id+level: {skill_id}:{level}",
                skill_id=skill_id,
                value=level,
                col_index=cols["level"],
            )
        seen_level_keys.add(key)
        levels_by_skill.setdefault(skill_id, set()).add(level)

        sn_cell = _as_str(ws.cell(row=row, column=cols["skill_name"]).value)
        if sn_cell == "":
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "skill_name",
                "cannot be empty",
                skill_id=skill_id,
                value=ws.cell(row=row, column=cols["skill_name"]).value,
                col_index=cols["skill_name"],
            )
        if level == 1:
            skill_name_by_id[skill_id] = sn_cell
        skill_type = _as_str(ws.cell(row=row, column=cols["skill_type"]).value)
        if skill_type not in VALID_SKILL_TYPES:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "skill_type",
                f"invalid type: {skill_type}",
                skill_id=skill_id,
                value=skill_type,
                col_index=cols["skill_type"],
                hint="允许值：basic_attack / passive_ability / hero_passive_skill / active_skill / passive_skill / sustained_skill",
            )
        elif skill_id in skill_type_by_id and skill_type_by_id[skill_id] != skill_type:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "skill_type",
                "same skill_id must keep same skill_type across levels",
                skill_id=skill_id,
                value=skill_type,
                col_index=cols["skill_type"],
            )
        else:
            skill_type_by_id[skill_id] = skill_type
        ra = _normalize_range_authority_cell(ws.cell(row=row, column=cols["range_authority"]).value)
        if ra not in VALID_RANGE_AUTHORITIES:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "range_authority",
                f"invalid value: {ra!r} (allowed: cast, hitbox)",
                skill_id=skill_id,
                value=ws.cell(row=row, column=cols["range_authority"]).value,
                col_index=cols["range_authority"],
                hint="cast=表定 ability_range；hitbox=HitboxSpawner 几何推导",
            )
        if _as_str(ws.cell(row=row, column=cols["stats_path"]).value) == "":
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "stats_path",
                "cannot be empty",
                skill_id=skill_id,
                col_index=cols["stats_path"],
            )
        if _as_str(ws.cell(row=row, column=cols["ability_scene_path"]).value) == "":
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "ability_scene_path",
                "cannot be empty",
                skill_id=skill_id,
                col_index=cols["ability_scene_path"],
            )

        icon_path = _as_str(ws.cell(row=row, column=cols["icon_path"]).value)
        for msg in validate_res_icon_path(icon_path, allow_empty=False, field_label="icon_path"):
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "icon_path",
                msg,
                skill_id=skill_id,
                value=icon_path,
                col_index=cols["icon_path"],
            )

        if skill_type == "sustained_skill":
            pj_raw = _as_str(ws.cell(row=row, column=cols["parameters_json"]).value)
            try:
                pj = json.loads(pj_raw) if pj_raw else {}
            except json.JSONDecodeError:
                pj = {}
            if not isinstance(pj, dict):
                pj = {}
            has_en = "sustained_energy_drain_per_second" in pj
            has_st = "sustained_stamina_drain_per_second" in pj
            if not has_en and not has_st:
                _err(
                    errors,
                    "skill_base.xlsx",
                    row,
                    "parameters_json",
                    "sustained_skill 应在 parameters_json 中提供 sustained_energy_drain_per_second 或 sustained_stamina_drain_per_second（持续技参数不入通用列）",
                    skill_id=skill_id,
                    col_index=cols["parameters_json"],
                )

        for field in (
            "cooldown",
            "windup_duration",
            "active_duration",
            "recovery_duration",
            "energy_cost",
            "tracking_range",
            "ability_range",
        ):
            try:
                raw_value = ws.cell(row=row, column=cols[field]).value
                num_value = _parse_float(raw_value)
                if field == "cooldown":
                    # 约定：-1 表示“不受冷却时间影响”（无冷却）。
                    if num_value < 0.0 and abs(num_value + 1.0) > 1e-6:
                        _err(
                            errors,
                            "skill_base.xlsx",
                            row,
                            field,
                            "invalid cooldown value",
                            skill_id=skill_id,
                            value=num_value,
                            col_index=cols[field],
                            hint="cooldown 仅允许 -1（无冷却）或 >= 0（正常冷却秒数）",
                        )
                elif num_value < 0.0:
                    _err(
                        errors,
                        "skill_base.xlsx",
                        row,
                        field,
                        "must be >= 0",
                        skill_id=skill_id,
                        value=num_value,
                        col_index=cols[field],
                    )
            except Exception as exc:
                _err(
                    errors,
                    "skill_base.xlsx",
                    row,
                    field,
                    str(exc),
                    skill_id=skill_id,
                    value=ws.cell(row=row, column=cols[field]).value,
                    col_index=cols[field],
                )
        try:
            _parse_bool(ws.cell(row=row, column=cols["can_move_during_recovery"]).value)
        except Exception as exc:
            _err(
                errors,
                "skill_base.xlsx",
                row,
                "can_move_during_recovery",
                str(exc),
                skill_id=skill_id,
                value=ws.cell(row=row, column=cols["can_move_during_recovery"]).value,
                col_index=cols["can_move_during_recovery"],
                hint="填写 TRUE/FALSE（或 1/0）",
            )

        for json_field in ("damage_strategy_json", "parameters_json"):
            text = _as_str(ws.cell(row=row, column=cols[json_field]).value)
            if not text:
                continue
            try:
                json.loads(text)
            except Exception as exc:
                _err(
                    errors,
                    "skill_base.xlsx",
                    row,
                    json_field,
                    f"json parse failed: {exc}",
                    skill_id=skill_id,
                    value=text,
                    col_index=cols[json_field],
                    hint="请填写合法 JSON，空值可留空",
                )

    for skill_id, levels in levels_by_skill.items():
        if not levels:
            continue
        min_lv = min(levels)
        max_lv = max(levels)
        if min_lv != 1:
            errors.append(f"[ERROR] skill_base.xlsx skill_id={skill_id} level must start from 1 (found {min_lv})")
        expected = set(range(min_lv, max_lv + 1))
        if levels != expected:
            errors.append(
                f"[ERROR] skill_base.xlsx skill_id={skill_id} levels must be continuous ({sorted(levels)})"
            )
    return seen_ids, skill_type_by_id, skill_name_by_id, errors


def validate_skill_bindings(bindings_path: Path, skill_ids: set[str], skill_name_by_id: dict[str, str]) -> list[str]:
    wb = load_workbook(bindings_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_BINDING_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] skill_bindings.xlsx missing column: {key}")
    if errors:
        return errors

    seen_owner_skill: set[tuple[str, str]] = set()
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue
        owner_id = _as_str(ws.cell(row=row, column=cols["owner_id"]).value)
        skill_id = _as_str(ws.cell(row=row, column=cols["skill_id"]).value)
        skill_name_cell = _as_str(ws.cell(row=row, column=cols["skill_name"]).value)

        if not owner_id:
            _err(errors, "skill_bindings.xlsx", row, "owner_id", "cannot be empty")
        if not skill_id:
            _err(errors, "skill_bindings.xlsx", row, "skill_id", "cannot be empty")
        elif skill_id not in skill_ids:
            _err(errors, "skill_bindings.xlsx", row, "skill_id", f"not found in skill_base.xlsx: {skill_id}")
        else:
            base_nm = skill_name_by_id.get(skill_id, "")
            if skill_name_cell and base_nm and skill_name_cell != base_nm:
                print(
                    f"[WARN] skill_bindings.xlsx row={row} skill_id={skill_id} skill_name mismatch "
                    f"(binding={skill_name_cell!r} skill_base={base_nm!r})"
                )

        mln_raw = ws.cell(row=row, column=cols["min_learn_level"]).value
        dgl_raw = ws.cell(row=row, column=cols["default_granted_level"]).value
        mln_ok = True
        dgl_ok = True
        try:
            mln = int(float(_as_str(mln_raw))) if mln_raw not in (None, "") else 0
        except Exception:
            _err(errors, "skill_bindings.xlsx", row, "min_learn_level", "must be integer")
            mln_ok = False
            mln = 0
        try:
            dgl = int(float(_as_str(dgl_raw))) if dgl_raw not in (None, "") else 0
        except Exception:
            _err(errors, "skill_bindings.xlsx", row, "default_granted_level", "must be integer")
            dgl_ok = False
            dgl = 0
        if mln_ok and mln < 0:
            _err(errors, "skill_bindings.xlsx", row, "min_learn_level", "must be >= 0")
        if dgl_ok and dgl < 0:
            _err(errors, "skill_bindings.xlsx", row, "default_granted_level", "must be >= 0")

        unique_key = (owner_id, skill_id)
        if unique_key in seen_owner_skill:
            _err(errors, "skill_bindings.xlsx", row, "skill_id", "duplicate owner_id+skill_id")
        seen_owner_skill.add(unique_key)

    return errors


def validate_skill_progression_constants(constants_path: Path) -> list[str]:
    wb = load_workbook(constants_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_CONSTANTS_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] skill_progression_constants.xlsx missing column: {key}")
    if errors:
        return errors

    non_empty_rows: list[int] = []
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue
        non_empty_rows.append(row)
        for key in REQUIRED_CONSTANTS_COLUMNS:
            value = ws.cell(row=row, column=cols[key]).value
            try:
                iv = int(float(_as_str(value)))
            except Exception:
                _err(errors, "skill_progression_constants.xlsx", row, key, "must be integer")
                continue
            if iv < 0:
                _err(errors, "skill_progression_constants.xlsx", row, key, "must be >= 0")

    if len(non_empty_rows) == 0:
        errors.append("[ERROR] skill_progression_constants.xlsx requires exactly 1 data row, found 0")
    elif len(non_empty_rows) > 1:
        errors.append(
            f"[ERROR] skill_progression_constants.xlsx requires exactly 1 data row, found {len(non_empty_rows)}"
        )
    return errors


def validate_attribute_pool(pool_path: Path) -> list[str]:
    if not pool_path.exists():
        return []
    wb = load_workbook(pool_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_ATTRIBUTE_POOL_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] attribute_pool.xlsx missing column: {key}")
    if errors:
        return errors

    seen_ids: set[str] = set()
    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue
        eid = _as_str(ws.cell(row=row, column=cols["entry_id"]).value)
        if not eid:
            _err(errors, "attribute_pool.xlsx", row, "entry_id", "cannot be empty")
            continue
        if eid in seen_ids:
            _err(errors, "attribute_pool.xlsx", row, "entry_id", f"duplicate entry_id: {eid}")
        seen_ids.add(eid)

        st = _as_str(ws.cell(row=row, column=cols["stat_type"]).value).upper()
        if st not in VALID_ATTRIBUTE_STAT_TYPES:
            _err(errors, "attribute_pool.xlsx", row, "stat_type", f"unknown stat_type: {st}")

        layer = _as_str(ws.cell(row=row, column=cols["modify_layer"]).value).upper()
        if layer not in VALID_MODIFY_LAYERS:
            _err(errors, "attribute_pool.xlsx", row, "modify_layer", f"invalid modify_layer: {layer}")

        qual = _as_str(ws.cell(row=row, column=cols["quality"]).value).upper()
        if qual not in VALID_ATTRIBUTE_QUALITIES:
            _err(errors, "attribute_pool.xlsx", row, "quality", f"invalid quality: {qual}")

        try:
            _parse_float(ws.cell(row=row, column=cols["value"]).value)
        except Exception:
            _err(errors, "attribute_pool.xlsx", row, "value", "must be numeric")

        try:
            w = int(float(_as_str(ws.cell(row=row, column=cols["weight"]).value)))
            if w < 0:
                _err(errors, "attribute_pool.xlsx", row, "weight", "must be >= 0")
        except Exception:
            _err(errors, "attribute_pool.xlsx", row, "weight", "must be integer >= 0")

        try:
            mn = int(float(_as_str(ws.cell(row=row, column=cols["level_range_min"]).value)))
            mx_raw = ws.cell(row=row, column=cols["level_range_max"]).value
            mx = int(float(_as_str(mx_raw))) if mx_raw not in (None, "") else -1
            if mx >= 0 and mn > mx:
                _err(errors, "attribute_pool.xlsx", row, "level_range_max", "max < min")
        except Exception:
            _err(errors, "attribute_pool.xlsx", row, "level_range_min", "level range must be integer")

    return errors


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    base_path = repo_root / "tables" / "abilities" / "skill_base.xlsx"
    bindings_path = repo_root / "tables" / "abilities" / "skill_bindings.xlsx"
    constants_path = repo_root / "tables" / "abilities" / "skill_progression_constants.xlsx"
    attribute_pool_path = repo_root / "tables" / "attribute" / "attribute_pool.xlsx"

    if not base_path.exists():
        print(f"[ERROR] missing file: {base_path.as_posix()}")
        return 1
    if not bindings_path.exists():
        print(f"[ERROR] missing file: {bindings_path.as_posix()}")
        return 1
    if not constants_path.exists():
        print(f"[ERROR] missing file: {constants_path.as_posix()}")
        return 1

    skill_ids, _skill_type_by_id, skill_name_by_id, base_errors = validate_skill_base(base_path)
    binding_errors = validate_skill_bindings(bindings_path, skill_ids, skill_name_by_id)
    constants_errors = validate_skill_progression_constants(constants_path)
    pool_errors = validate_attribute_pool(attribute_pool_path)
    all_errors = [*base_errors, *binding_errors, *constants_errors, *pool_errors]
    if all_errors:
        print("[ERROR] Skill Excel precheck failed. Please fix following issues:")
        print(
            "[INFO] 说明：每条错误包含 table / row / field / skill_id / cell / value / hint，"
            "可直接定位到 Excel 单元格修复。"
        )
        print(
            "[INFO] cooldown 规则：允许 -1（无冷却）或 >= 0（正常冷却秒数）。"
        )
        for err in all_errors:
            print(err)
        return 1
    print(
        "[INFO] Skill Excel precheck passed: skill_base / skill_bindings / skill_progression_constants"
        + (" / attribute_pool.xlsx" if attribute_pool_path.exists() else "")
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
