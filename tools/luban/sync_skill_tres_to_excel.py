from __future__ import annotations

import json
import re
from pathlib import Path

from openpyxl import load_workbook


def _safe_float(value, default: float = 0.0) -> float:
    try:
        if value is None or value == "":
            return default
        return float(value)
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


def parse_tres_skill(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"AbilityStats\"" not in text:
        return None
    skill_id = _pick(text, r'skill_id\s*=\s*&"([^"]+)"', path.stem)
    if not skill_id:
        return None
    return {
        "skill_id": str(skill_id),
        "skill_name": _pick(text, r'ability_name\s*=\s*"([^"]*)"', ""),
        "description": _pick(text, r'description\s*=\s*"([^"]*)"', ""),
        "is_passive": _pick(text, r"is_passive\s*=\s*(true|false)", "false").lower() == "true",
        "cooldown": float(_pick(text, r"cooldown\s*=\s*([-\d.]+)", "0")),
        "energy_cost": float(_pick(text, r"energy_cost\s*=\s*([-\d.]+)", "0")),
        "tracking_range": float(_pick(text, r"tracking_range\s*=\s*([-\d.]+)", "300")),
        "ability_range": float(_pick(text, r"ability_range\s*=\s*([-\d.]+)", "100")),
        "parameters_json": _parse_parameters_json(text),
        "damage_strategy_json": _parse_damage_strategy_json(text),
    }


def _ensure_column(ws, col_map: dict[str, int], column_name: str) -> None:
    if column_name in col_map:
        return
    col_idx = ws.max_column + 1
    ws.cell(row=1, column=col_idx, value=column_name)
    ws.cell(row=2, column=col_idx, value="float")
    ws.cell(row=3, column=col_idx, value="")
    ws.cell(row=4, column=col_idx, value="技能能量消耗。")
    col_map[column_name] = col_idx


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "config" / "abilities" / "skill_base.xlsx"
    tres_root = repo_root / "resources" / "stats" / "abilities"

    wb = load_workbook(excel_path)
    ws = wb.active

    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}
    _ensure_column(ws, col_map, "energy_cost")

    row_by_skill_id: dict[str, int] = {}
    for row in range(5, ws.max_row + 1):
        skill_id = ws.cell(row=row, column=col_map["skill_id"]).value
        if skill_id:
            row_by_skill_id[str(skill_id)] = row

    synced = 0
    appended = 0
    changed_rows = 0
    unchanged_rows = 0
    detail_lines: list[str] = []
    next_row = max(ws.max_row + 1, 5)

    fields = [
        "skill_name",
        "description",
        "is_passive",
        "cooldown",
        "energy_cost",
        "tracking_range",
        "ability_range",
        "parameters_json",
        "damage_strategy_json",
    ]

    for tres_file in sorted(tres_root.rglob("*.tres")):
        data = parse_tres_skill(tres_file)
        if not data:
            continue
        skill_id = data["skill_id"]
        row = row_by_skill_id.get(skill_id)
        was_appended = False
        if row is None:
            row = next_row
            next_row += 1
            appended += 1
            was_appended = True
            ws.cell(row=row, column=col_map["skill_id"], value=skill_id)
            row_by_skill_id[skill_id] = row

        changed_fields: list[str] = []
        for field in fields:
            old_val = ws.cell(row=row, column=col_map[field]).value
            new_val = data[field]
            if field in {"cooldown", "energy_cost", "tracking_range", "ability_range"}:
                if abs(_safe_float(old_val, 0.0) - float(new_val)) > 1e-6:
                    changed_fields.append(field)
            elif field == "is_passive":
                if _safe_bool(old_val, False) != bool(new_val):
                    changed_fields.append(field)
            else:
                if str(old_val or "") != str(new_val):
                    changed_fields.append(field)
            ws.cell(row=row, column=col_map[field], value=new_val)

        synced += 1
        if changed_fields or was_appended:
            changed_rows += 1
            detail_lines.append(
                f"[SYNC] {tres_file.as_posix()} -> {excel_path.as_posix()} (skill_id={skill_id}) fields={','.join(changed_fields) if changed_fields else 'new_row'}"
            )
        else:
            unchanged_rows += 1
            detail_lines.append(
                f"[SKIP] {tres_file.as_posix()} -> {excel_path.as_posix()} (skill_id={skill_id}) fields=none"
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
