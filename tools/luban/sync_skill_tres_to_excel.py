from __future__ import annotations

import json
import re
import json
import sys
from pathlib import Path

from openpyxl import load_workbook

_luban_dir = Path(__file__).resolve().parent
if str(_luban_dir) not in sys.path:
    sys.path.insert(0, str(_luban_dir))

from skill_row_params import merge_sustained_into_params, parse_parameters_dict


def _safe_float(value, default: float = 0.0) -> float:
    try:
        if value is None or value == "":
            return default
        return float(value)
    except (TypeError, ValueError):
        return default


def _safe_int(value, default: int = 1) -> int:
    try:
        if value is None or value == "":
            return default
        return int(float(value))
    except (TypeError, ValueError):
        return default


def _safe_bool(value, default: bool = False) -> bool:
    if isinstance(value, bool):
        return value
    text = str(value).strip().lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    return default


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def _extract_balanced_braces(text: str, start_idx: int) -> tuple[str, int] | None:
    if start_idx < 0 or start_idx >= len(text) or text[start_idx] != "{":
        return None
    depth = 0
    i = start_idx
    while i < len(text):
        ch = text[i]
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
            if depth == 0:
                return text[start_idx : i + 1], i + 1
        i += 1
    return None


def _parse_parameters_json(text: str) -> str:
    key = "parameters ="
    idx = text.find(key)
    if idx < 0:
        return "{}"
    tail = text[idx + len(key) :].lstrip()
    if not tail:
        return "{}"
    if tail[0] != "{":
        return "{}"
    start = idx + len(key) + (len(text[idx + len(key) :]) - len(tail))
    extracted = _extract_balanced_braces(text, start)
    if not extracted:
        return "{}"
    raw_dict, _ = extracted
    try:
        obj = json.loads(raw_dict)
        return json.dumps(obj, ensure_ascii=False, separators=(",", ":"))
    except Exception:
        return "{}"


def _fallback_base_stats_path_for_level(level_file: Path) -> Path | None:
    """等级 .tres 未内嵌 damage_strategy 时，从对应技能基座 .tres 取伤害（如成长技能主文件）。"""
    abilities_dir = level_file.parent.parent
    if abilities_dir.name != "abilities":
        return None
    name = level_file.name
    m = re.match(r"^(.+)_(\d+)_lv\d+\.tres$", name, re.I)
    if m:
        p = abilities_dir / m.group(1) / f"{m.group(2)}.tres"
        return p if p.exists() else None
    m2 = re.match(r"^(\d+)_lv\d+\.tres$", name, re.I)
    if m2:
        p = abilities_dir / f"{m2.group(1)}.tres"
        return p if p.exists() else None
    return None


def _parse_damage_strategy_json(text: str) -> str:
    value = _pick(text, r'damage_strategy\s*=\s*SubResource\("([^"]+)"\)', "")
    if not value:
        return "{}"

    sub_id = value
    block_pattern = rf'\[sub_resource type="Resource" id="{re.escape(sub_id)}"\]\n(.*?)(?:\n\[|\Z)'
    block_match = re.search(block_pattern, text, re.DOTALL)
    if not block_match:
        return json.dumps({"sub_resource_id": sub_id}, ensure_ascii=False, separators=(",", ":"))
    block = block_match.group(1)

    strategy = {"sub_resource_id": sub_id}
    damage_type_raw = _pick(block, r"damage_type\s*=\s*(\d+)", "")
    if damage_type_raw:
        strategy["damage_type"] = int(damage_type_raw)

    scalings_line_match = re.search(r"scalings\s*=\s*.*", block)
    scalings_line = scalings_line_match.group(0) if scalings_line_match else ""
    scaling_ids: list[str] = re.findall(r'SubResource\("([^"]+)"\)', scalings_line)
    scalings: list[dict] = []
    for sid in scaling_ids:
        s_pattern = rf'\[sub_resource type="Resource" id="{re.escape(sid)}"\]\n(.*?)(?:\n\[|\Z)'
        s_match = re.search(s_pattern, text, re.DOTALL)
        if not s_match:
            continue
        s_block = s_match.group(1)
        one = {"sub_resource_id": sid}
        source_raw = _pick(s_block, r"source\s*=\s*(\d+)", "")
        coef_raw = _pick(s_block, r"coefficient\s*=\s*([-\d.]+)", "")
        if source_raw:
            one["source"] = int(source_raw)
        if coef_raw:
            one["coefficient"] = float(coef_raw)
        scalings.append(one)
    if scalings:
        strategy["scalings"] = scalings
    return json.dumps(strategy, ensure_ascii=False, separators=(",", ":"))


def _infer_level_from_path(stats_path: str) -> int:
    m = re.search(r"_lv(\d+)\.tres$", stats_path, re.IGNORECASE)
    if m:
        return max(1, int(m.group(1)))
    return 1


def parse_tres_skill(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if 'script_class="AbilityStats"' not in text:
        return None
    skill_id = _pick(text, r'skill_id\s*=\s*&"([^"]+)"', path.stem)
    if not skill_id:
        return None
    dmg_json = _parse_damage_strategy_json(text)
    try:
        _dj = json.loads(dmg_json)
        need_damage_fallback = not _dj.get("scalings")
    except json.JSONDecodeError:
        need_damage_fallback = True
    if need_damage_fallback:
        base_p = _fallback_base_stats_path_for_level(path)
        if base_p is not None:
            base_text = base_p.read_text(encoding="utf-8", errors="ignore")
            dmg_json = _parse_damage_strategy_json(base_text)
    return {
        "skill_id": str(skill_id),
        "skill_name": _pick(text, r'ability_name\s*=\s*"([^"]*)"', ""),
        "description": _pick(text, r'description\s*=\s*"([^"]*)"', ""),
        "skill_type": _pick(text, r'skill_type\s*=\s*&"([^"]+)"', "active_skill"),
        "is_passive": _pick(text, r"is_passive\s*=\s*(true|false)", "false").lower() == "true",
        "cooldown": float(_pick(text, r"cooldown\s*=\s*([-\d.]+)", "0")),
        "windup_duration": float(_pick(text, r"windup_duration\s*=\s*([-\d.]+)", "0")),
        "active_duration": float(_pick(text, r"active_duration\s*=\s*([-\d.]+)", "0")),
        "recovery_duration": float(_pick(text, r"recovery_duration\s*=\s*([-\d.]+)", "0")),
        "can_move_during_recovery": _pick(text, r"can_move_during_recovery\s*=\s*(true|false)", "true").lower() == "true",
        "energy_cost": float(_pick(text, r"energy_cost\s*=\s*([-\d.]+)", "0")),
        "sustained_energy_drain_per_second": float(
            _pick(text, r"sustained_energy_drain_per_second\s*=\s*([-\d.]+)", "0")
        ),
        "sustained_energy_drain_per_basic_attack": float(
            _pick(text, r"sustained_energy_drain_per_basic_attack\s*=\s*([-\d.]+)", "0")
        ),
        "sustained_stamina_drain_per_second": float(
            _pick(text, r"sustained_stamina_drain_per_second\s*=\s*([-\d.]+)", "0")
        ),
        "tracking_range": float(_pick(text, r"tracking_range\s*=\s*([-\d.]+)", "300")),
        "ability_range": float(_pick(text, r"ability_range\s*=\s*([-\d.]+)", "100")),
        "range_authority": _pick(text, r'range_authority\s*=\s*&"([^"]+)"', "cast"),
        "parameters_json": _parse_parameters_json(text),
        "damage_strategy_json": dmg_json,
        "inspector_growth_mode": _pick(text, r"inspector_growth_mode\s*=\s*(true|false)", "false").lower() == "true",
    }


def _excel_row_dict_from_tres(data: dict) -> dict:
    """回写 Excel：持续技字段并入 parameters_json，不再使用独立列。"""
    out = dict(data)
    pj = parse_parameters_dict(out.get("parameters_json", ""))
    s1 = float(out.get("sustained_energy_drain_per_second", 0.0))
    s2 = float(out.get("sustained_energy_drain_per_basic_attack", 0.0))
    s3 = float(out.get("sustained_stamina_drain_per_second", 0.0))
    st = str(out.get("skill_type") or "").strip()
    # 避免非持续技在回写时把 sustained_*=0 写满整张 parameters_json（与 Excel 导表噪音）
    if st == "sustained_skill" or abs(s1) > 1e-9 or abs(s2) > 1e-9 or abs(s3) > 1e-9:
        merge_sustained_into_params(pj, s1, s2, s3)
    else:
        for k in (
            "sustained_energy_drain_per_second",
            "sustained_energy_drain_per_basic_attack",
            "sustained_stamina_drain_per_second",
            "sustained_open_min_energy",
        ):
            pj.pop(k, None)
    out["parameters_json"] = json.dumps(pj, ensure_ascii=False, separators=(",", ":")) if pj else "{}"
    for k in (
        "sustained_energy_drain_per_second",
        "sustained_energy_drain_per_basic_attack",
        "sustained_stamina_drain_per_second",
        "is_passive",
    ):
        out.pop(k, None)
    return out


def _ensure_column(ws, col_map: dict[str, int], column_name: str, type_name: str = "string", comment: str = "") -> None:
    if column_name in col_map:
        return
    col_idx = ws.max_column + 1
    ws.cell(row=1, column=col_idx, value=column_name)
    ws.cell(row=2, column=col_idx, value=type_name)
    ws.cell(row=3, column=col_idx, value="")
    ws.cell(row=4, column=col_idx, value=comment)
    col_map[column_name] = col_idx


def _set_if_diff(ws, row: int, col: int, value, changed_fields: list[str], field: str) -> None:
    old_val = ws.cell(row=row, column=col).value
    diff = False
    if isinstance(value, float):
        diff = abs(_safe_float(old_val, 0.0) - value) > 1e-6
    elif isinstance(value, bool):
        diff = _safe_bool(old_val, False) != value
    elif isinstance(value, int):
        diff = _safe_int(old_val, 0) != value
    else:
        diff = str(old_val or "") != str(value)
    if diff:
        changed_fields.append(field)
    ws.cell(row=row, column=col, value=value)


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "tables" / "abilities" / "skill_base.xlsx"

    wb = load_workbook(excel_path)
    ws = wb.active

    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}
    _ensure_column(ws, col_map, "level", "int", "技能等级。")
    _ensure_column(
        ws,
        col_map,
        "skill_type",
        "string",
        "技能类型：basic_attack / passive_ability / hero_passive_skill / active_skill / passive_skill / sustained_skill",
    )
    _ensure_column(ws, col_map, "windup_duration", "float", "前摇时长（秒）。")
    _ensure_column(ws, col_map, "active_duration", "float", "触发伤害时长（秒）。")
    _ensure_column(ws, col_map, "recovery_duration", "float", "后摇时长（秒）。")
    _ensure_column(ws, col_map, "can_move_during_recovery", "bool", "后摇期间是否可移动。")
    _ensure_column(ws, col_map, "energy_cost", "float", "技能能量消耗。")
    _ensure_column(
        ws,
        col_map,
        "range_authority",
        "string",
        "施法距离语义：cast=表定 ability_range；hitbox=HitboxSpawner 几何（近战触发盒为准）。",
    )

    row_by_stats_path: dict[str, int] = {}
    row_by_skill_level: dict[tuple[str, int], int] = {}
    for row in range(5, ws.max_row + 1):
        skill_id = str(ws.cell(row=row, column=col_map["skill_id"]).value or "").strip()
        stats_path = str(ws.cell(row=row, column=col_map["stats_path"]).value or "").strip()
        level = _safe_int(ws.cell(row=row, column=col_map["level"]).value, 1)
        if skill_id:
            row_by_skill_level[(skill_id, level)] = row
        if stats_path:
            row_by_stats_path[stats_path] = row

    synced = 0
    appended = 0
    changed_rows = 0
    unchanged_rows = 0
    detail_lines: list[str] = []
    next_row = max(ws.max_row + 1, 5)

    fields = [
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
        "range_authority",
        "parameters_json",
        "damage_strategy_json",
    ]

    for stats_file in sorted((repo_root / "resources" / "stats" / "abilities").rglob("*.tres")):
        stats_path_res = "res://" + stats_file.resolve().relative_to(repo_root.resolve()).as_posix()
        raw_data = parse_tres_skill(stats_file)
        if not raw_data:
            continue
        if bool(raw_data.get("inspector_growth_mode", False)):
            # 基础容器资源：仅保存成长映射，不回写为具体等级数值行。
            continue
        data = _excel_row_dict_from_tres(raw_data)
        skill_id = data["skill_id"]
        level = _infer_level_from_path(stats_path_res)

        matched_by_stats_path = False
        row = row_by_stats_path.get(stats_path_res)
        if row is None:
            row = row_by_skill_level.get((skill_id, level))
        else:
            matched_by_stats_path = True

        was_appended = False
        if row is None:
            row = next_row
            next_row += 1
            appended += 1
            was_appended = True
            ws.cell(row=row, column=col_map["skill_id"], value=skill_id)
            ws.cell(row=row, column=col_map["stats_path"], value=stats_path_res)
            ws.cell(row=row, column=col_map["level"], value=level)
            row_by_stats_path[stats_path_res] = row
            row_by_skill_level[(skill_id, level)] = row
            ## 新追加的等级行：从同 skill_id 的 1 级行复制 icon / 场景路径，避免导表校验缺列。
            tmpl_row = row_by_skill_level.get((skill_id, 1))
            if tmpl_row is not None and tmpl_row != row:
                for field in ("icon_path", "ability_scene_path"):
                    if field not in col_map:
                        continue
                    col = col_map[field]
                    if ws.cell(row=row, column=col).value not in (None, ""):
                        continue
                    val = ws.cell(row=tmpl_row, column=col).value
                    if val not in (None, ""):
                        ws.cell(row=row, column=col, value=val)

        changed_fields: list[str] = []
        _set_if_diff(ws, row, col_map["skill_id"], skill_id, changed_fields, "skill_id")
        _set_if_diff(ws, row, col_map["level"], level, changed_fields, "level")
        if was_appended or matched_by_stats_path:
            _set_if_diff(ws, row, col_map["stats_path"], stats_path_res, changed_fields, "stats_path")
        for field in fields:
            _set_if_diff(ws, row, col_map[field], data[field], changed_fields, field)

        synced += 1
        if changed_fields or was_appended:
            changed_rows += 1
            detail_lines.append(
                f"[SYNC] {stats_file.as_posix()} -> {excel_path.as_posix()} (skill_id={skill_id}, level={level}) "
                f"fields={','.join(changed_fields) if changed_fields else 'new_row'}"
            )
        else:
            unchanged_rows += 1
            detail_lines.append(
                f"[SKIP] {stats_file.as_posix()} -> {excel_path.as_posix()} (skill_id={skill_id}, level={level}) fields=none"
            )

    try:
        wb.save(excel_path)
    except PermissionError:
        print("[ERROR] Cannot write Excel file (file is locked):")
        print(f"        {excel_path.as_posix()}")
        print("[HINT] Close this file in Excel/WPS/File Explorer, then retry.")
        return 1
    except OSError as exc:
        print("[ERROR] Failed to save Excel file:")
        print(f"        {excel_path.as_posix()}")
        print(f"        {exc}")
        return 1

    print("[INFO] Skill .tres -> Excel detailed sync result:")
    for line in detail_lines:
        print(line)
    print(
        "[DONE] synced skills from .tres to excel: "
        f"total={synced}, changed={changed_rows}, unchanged={unchanged_rows}, appended={appended}"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] Unhandled exception during skill sync.")
        print(f"        {exc}")
        raise SystemExit(1)
