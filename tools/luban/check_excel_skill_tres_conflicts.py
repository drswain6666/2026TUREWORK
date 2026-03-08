from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook


FIELD_KEYS = [
    "skill_name",
    "description",
    "is_passive",
    "cooldown",
    "energy_cost",
    "tracking_range",
    "ability_range",
]


def _pick(text: str, pattern: str, default: str = "") -> str:
    m = re.search(pattern, text, re.MULTILINE)
    return m.group(1) if m else default


def parse_stats_tres(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"AbilityStats\"" not in text:
        return None
    skill_id = _pick(text, r'skill_id\s*=\s*&"([^"]+)"', "")
    return {
        "skill_id": skill_id,
        "skill_name": _pick(text, r'ability_name\s*=\s*"([^"]*)"', ""),
        "description": _pick(text, r'description\s*=\s*"([^"]*)"', ""),
        "is_passive": _pick(text, r"is_passive\s*=\s*(true|false)", "false").lower() == "true",
        "cooldown": float(_pick(text, r"cooldown\s*=\s*([-\d.]+)", "1")),
        "energy_cost": float(_pick(text, r"energy_cost\s*=\s*([-\d.]+)", "0")),
        "tracking_range": float(_pick(text, r"tracking_range\s*=\s*([-\d.]+)", "300")),
        "ability_range": float(_pick(text, r"ability_range\s*=\s*([-\d.]+)", "100")),
    }


def load_excel_base(path: Path) -> dict[str, dict]:
    wb = load_workbook(path)
    ws = wb.active
    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}

    rows: dict[str, dict] = {}
    for row in range(5, ws.max_row + 1):
        skill_id = ws.cell(row=row, column=col_map["skill_id"]).value
        if not skill_id:
            continue
        rows[str(skill_id)] = {
            "skill_name": str(ws.cell(row=row, column=col_map["skill_name"]).value or ""),
            "description": str(ws.cell(row=row, column=col_map["description"]).value or ""),
            "is_passive": bool(ws.cell(row=row, column=col_map["is_passive"]).value),
            "cooldown": float(ws.cell(row=row, column=col_map["cooldown"]).value or 0.0),
            "energy_cost": float(ws.cell(row=row, column=col_map["energy_cost"]).value or 0.0),
            "tracking_range": float(ws.cell(row=row, column=col_map["tracking_range"]).value or 0.0),
            "ability_range": float(ws.cell(row=row, column=col_map["ability_range"]).value or 0.0),
            "stats_path": str(ws.cell(row=row, column=col_map["stats_path"]).value or ""),
        }
    return rows


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "config" / "abilities" / "skill_base.xlsx"
    excel_rows = load_excel_base(excel_path)
    conflicts: list[str] = []

    for skill_id, excel in excel_rows.items():
        stats_path_text = excel.get("stats_path", "")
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
                f"[CONFLICT] skill_id={skill_id} field={field} excel={excel_val} tres={tres_val} file={stats_path.as_posix()}"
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
