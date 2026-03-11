from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook


BUFF_TYPE_INT_TO_NAME = {0: "BUFF", 1: "DEBUFF", 2: "HIDDEN"}


def _safe_float(value, default: float = 0.0) -> float:
    try:
        if value is None or value == "":
            return default
        return float(value)
    except (TypeError, ValueError):
        return default


def parse_tres_buff(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"BuffData\"" not in text:
        return None

    def pick(pattern: str, default: str = "") -> str:
        m = re.search(pattern, text, re.MULTILINE)
        return m.group(1) if m else default

    buff_id = pick(r'buff_id\s*=\s*&"([^"]+)"')
    if not buff_id:
        return None

    buff_type_raw = pick(r"buff_type\s*=\s*(\d+)", "0")
    try:
        buff_type = BUFF_TYPE_INT_TO_NAME.get(int(buff_type_raw), "BUFF")
    except ValueError:
        buff_type = "BUFF"

    return {
        "buff_id": buff_id,
        "buff_name": pick(r'buff_name\s*=\s*"([^"]*)"'),
        "description": pick(r'description\s*=\s*"([^"]*)"'),
        "icon_path": pick(r'icon_path\s*=\s*"([^"]*)"'),
        "buff_type": buff_type,
        "duration": float(pick(r"duration\s*=\s*([-\d.]+)", "0")),
    }


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "config" / "buffs" / "buff_base.xlsx"
    tres_root = repo_root / "resources" / "stats" / "buffs"

    wb = load_workbook(excel_path)
    ws = wb.active

    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}

    row_by_buff_id: dict[str, int] = {}
    for row in range(5, ws.max_row + 1):
        buff_id = ws.cell(row=row, column=col_map["buff_id"]).value
        if buff_id:
            row_by_buff_id[str(buff_id)] = row

    synced = 0
    appended = 0
    changed_rows = 0
    unchanged_rows = 0
    detail_lines: list[str] = []
    next_row = max(ws.max_row + 1, 5)

    for tres_file in sorted(tres_root.rglob("*.tres")):
        data = parse_tres_buff(tres_file)
        if not data:
            continue

        buff_id = data["buff_id"]
        row = row_by_buff_id.get(buff_id)
        was_appended = False
        if row is None:
            row = next_row
            next_row += 1
            appended += 1
            was_appended = True
            ws.cell(row=row, column=col_map["buff_id"], value=buff_id)
            row_by_buff_id[buff_id] = row

        changed_fields: list[str] = []

        old_buff_name = ws.cell(row=row, column=col_map["buff_name"]).value
        old_description = ws.cell(row=row, column=col_map["description"]).value
        old_icon_path = ws.cell(row=row, column=col_map["icon_path"]).value if "icon_path" in col_map else ""
        old_buff_type = ws.cell(row=row, column=col_map["buff_type"]).value
        old_duration = ws.cell(row=row, column=col_map["duration"]).value

        if (old_buff_name or "") != data["buff_name"]:
            changed_fields.append("buff_name")
        if (old_description or "") != data["description"]:
            changed_fields.append("description")
        if (old_icon_path or "") != data["icon_path"]:
            changed_fields.append("icon_path")
        if (old_buff_type or "") != data["buff_type"]:
            changed_fields.append("buff_type")
        old_duration_float = _safe_float(old_duration, 0.0)
        if abs(old_duration_float - float(data["duration"])) > 1e-6:
            changed_fields.append("duration")

        ws.cell(row=row, column=col_map["buff_name"], value=data["buff_name"])
        ws.cell(row=row, column=col_map["description"], value=data["description"])
        if "icon_path" in col_map:
            ws.cell(row=row, column=col_map["icon_path"], value=data["icon_path"])
        ws.cell(row=row, column=col_map["buff_type"], value=data["buff_type"])
        ws.cell(row=row, column=col_map["duration"], value=data["duration"])
        synced += 1

        if changed_fields or was_appended:
            # appended rows are also considered changed
            changed_rows += 1
            detail_lines.append(
                f"[SYNC] {tres_file.as_posix()} -> {excel_path.as_posix()} (buff_id={buff_id}) fields={','.join(changed_fields) if changed_fields else 'new_row'}"
            )
        else:
            unchanged_rows += 1
            detail_lines.append(
                f"[SKIP] {tres_file.as_posix()} -> {excel_path.as_posix()} (buff_id={buff_id}) fields=none"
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
    print("[INFO] .tres -> Excel detailed sync result:")
    for line in detail_lines:
        print(line)
    print(
        "[DONE] synced buffs from .tres to excel: "
        f"total={synced}, changed={changed_rows}, unchanged={unchanged_rows}, appended={appended}"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        print("[ERROR] Unhandled exception during sync.")
        print(f"        {exc}")
        raise SystemExit(1)
