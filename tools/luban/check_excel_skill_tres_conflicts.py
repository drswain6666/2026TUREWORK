from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook


FIELD_KEYS = [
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
]


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def _passive_from_skill_type(st: str) -> bool:
    return str(st or "").strip() in {"passive_ability", "passive_skill", "hero_passive_skill"}


def _parse_bool(value, default: bool = False) -> bool:
    if isinstance(value, bool):
        return value
    text = str(value or "").strip().lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    return default


def parse_stats_tres(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"AbilityStats\"" not in text:
        return None
    skill_id = _pick(text, r'skill_id\s*=\s*&"([^"]+)"', "")
    return {
        "skill_id": skill_id,
        "skill_name": _pick(text, r'ability_name\s*=\s*"([^"]*)"', ""),
        "description": _pick(text, r'description\s*=\s*"([^"]*)"', ""),
        "skill_type": _pick(text, r'skill_type\s*=\s*&"([^"]+)"', "active_skill"),
        "cooldown": float(_pick(text, r"cooldown\s*=\s*([-\d.]+)", "1")),
        "windup_duration": float(_pick(text, r"windup_duration\s*=\s*([-\d.]+)", "0")),
        "active_duration": float(_pick(text, r"active_duration\s*=\s*([-\d.]+)", "0")),
        "recovery_duration": float(_pick(text, r"recovery_duration\s*=\s*([-\d.]+)", "0")),
        "can_move_during_recovery": _pick(text, r"can_move_during_recovery\s*=\s*(true|false)", "true").lower() == "true",
        "energy_cost": float(_pick(text, r"energy_cost\s*=\s*([-\d.]+)", "0")),
        "tracking_range": float(_pick(text, r"tracking_range\s*=\s*([-\d.]+)", "300")),
        "ability_range": float(_pick(text, r"ability_range\s*=\s*([-\d.]+)", "100")),
    }


def _derive_level_stats_res_path(base_stats_res_path: str, skill_id: str, level: int) -> str:
    m = re.search(rf"^res://resources/stats/abilities/([^/]+)/{re.escape(skill_id)}\.tres$", base_stats_res_path)
    if m:
        owner = m.group(1)
        return f"res://resources/stats/abilities/levels/{owner}_{skill_id}_lv{level}.tres"
    return f"res://resources/stats/abilities/levels/{skill_id}_lv{level}.tres"


def load_excel_base(path: Path) -> dict[str, dict]:
    wb = load_workbook(path)
    ws = wb.active
    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}

    rows: dict[str, dict] = {}
    level_col = col_map.get("level", None)
    skill_type_col = col_map.get("skill_type", None)
    is_passive_col = col_map.get("is_passive", None)
    windup_col = col_map.get("windup_duration", None)
    active_col = col_map.get("active_duration", None)
    recovery_col = col_map.get("recovery_duration", None)
    can_move_col = col_map.get("can_move_during_recovery", None)
    for row in range(5, ws.max_row + 1):
        skill_id = str(ws.cell(row=row, column=col_map["skill_id"]).value or "").strip()
        level = 1
        if level_col is not None:
            level = int(float(ws.cell(row=row, column=level_col).value or 1))
        stats_path = str(ws.cell(row=row, column=col_map["stats_path"]).value or "").strip()
        if not stats_path or not skill_id:
            continue
        compare_stats_path = stats_path
        if level == 1:
            compare_stats_path = _derive_level_stats_res_path(stats_path, skill_id, 1)
        rows[compare_stats_path] = {
            "skill_id": skill_id,
            "skill_name": str(ws.cell(row=row, column=col_map["skill_name"]).value or ""),
            "description": str(ws.cell(row=row, column=col_map["description"]).value or ""),
            "skill_type": str(ws.cell(row=row, column=skill_type_col).value or "active_skill")
            if skill_type_col
            else "active_skill",
            "is_passive": (
                _parse_bool(ws.cell(row=row, column=is_passive_col).value, False)
                if is_passive_col
                else _passive_from_skill_type(
                    str(ws.cell(row=row, column=skill_type_col).value or "") if skill_type_col else ""
                )
            ),
            "cooldown": float(ws.cell(row=row, column=col_map["cooldown"]).value or 0.0),
            "windup_duration": float(ws.cell(row=row, column=windup_col).value or 0.0) if windup_col else 0.0,
            "active_duration": float(ws.cell(row=row, column=active_col).value or 0.0) if active_col else 0.0,
            "recovery_duration": float(ws.cell(row=row, column=recovery_col).value or 0.0) if recovery_col else 0.0,
            "can_move_during_recovery": _parse_bool(ws.cell(row=row, column=can_move_col).value, True) if can_move_col else True,
            "energy_cost": float(ws.cell(row=row, column=col_map["energy_cost"]).value or 0.0),
            "tracking_range": float(ws.cell(row=row, column=col_map["tracking_range"]).value or 0.0),
            "ability_range": float(ws.cell(row=row, column=col_map["ability_range"]).value or 0.0),
            "stats_path": compare_stats_path,
        }
    return rows


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "tables" / "abilities" / "skill_base.xlsx"
    excel_rows = load_excel_base(excel_path)
    conflicts: list[str] = []

    for stats_path_text, excel in excel_rows.items():
        if not stats_path_text.startswith("res://"):
            continue
        stats_path = repo_root / stats_path_text.replace("res://", "")
        if not stats_path.exists():
            continue
        tres_data = parse_stats_tres(stats_path)
        if not tres_data:
            continue

        for field in FIELD_KEYS:
            excel_val = excel[field]
            tres_val = tres_data[field]
            if isinstance(excel_val, float):
                if abs(float(excel_val) - float(tres_val)) < 1e-6:
                    continue
            elif str(excel_val) == str(tres_val):
                continue
            conflicts.append(
                f"[CONFLICT] skill_id={excel.get('skill_id', '')} field={field} excel={excel_val} tres={tres_val} file={stats_path.as_posix()}"
            )

    if conflicts:
        print("[WARN] Skill Excel/.tres mismatch detected. Excel takes precedence.")
        for line in conflicts:
            print(line)
    else:
        print("[INFO] no Skill Excel/.tres conflicts")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
