from __future__ import annotations

import re
from pathlib import Path

from openpyxl import load_workbook


FIELD_KEYS = [
    "buff_name",
    "description",
    "icon_path",
    "buff_type",
    "duration",
    "max_stacks",
    "stack_behavior",
    "is_dispellable",
    "show_float_text",
    "float_text_content",
    "float_text_animation",
    "float_text_color",
    "vfx_scene",
    "vfx_offset_x",
    "vfx_offset_y",
    "vfx_scale_x",
    "vfx_scale_y",
    "sfx_apply",
    "sfx_remove",
]
BUFF_TYPE_INT_TO_NAME = {0: "BUFF", 1: "DEBUFF", 2: "HIDDEN"}
STACK_BEHAVIOR_INT_TO_NAME = {0: "REFRESH", 1: "EXTEND", 2: "STACK", 3: "INDEPENDENT", 4: "DENY"}


def _pick_color_expr(text: str) -> str:
    # 支持：
    # 1) float_text_color = "red"
    # 2) float_text_color = Color(1, 1, 1, 1)
    color_call = re.search(r"float_text_color\s*=\s*(Color\([^)]*\))", text, re.MULTILINE)
    if color_call:
        return color_call.group(1)
    quoted = re.search(r'float_text_color\s*=\s*"([^"]*)"', text, re.MULTILINE)
    if quoted:
        return quoted.group(1)
    return ""


def parse_tres_buff(path: Path) -> dict | None:
    text = path.read_text(encoding="utf-8", errors="ignore")
    if "script_class=\"BuffData\"" not in text:
        return None

    present_fields: set[str] = set()

    def pick(pattern: str, default: str = "") -> str:
        m = re.search(pattern, text, re.MULTILINE)
        if not m:
            return default
        return m.group(1)

    buff_id = pick(r'buff_id\s*=\s*&"([^"]+)"')
    if not buff_id:
        return None

    buff_type_raw = pick(r"buff_type\s*=\s*(\d+)", "0")
    try:
        buff_type = BUFF_TYPE_INT_TO_NAME.get(int(buff_type_raw), "BUFF")
    except ValueError:
        buff_type = "BUFF"

    stack_behavior_raw = pick(r"stack_behavior\s*=\s*(\d+)", "0")
    try:
        stack_behavior = STACK_BEHAVIOR_INT_TO_NAME.get(int(stack_behavior_raw), "REFRESH")
    except ValueError:
        stack_behavior = "REFRESH"

    result = {
        "buff_id": buff_id,
        "buff_name": pick(r'buff_name\s*=\s*"([^"]*)"'),
        "description": pick(r'description\s*=\s*"([^"]*)"'),
        "icon_path": pick(r'icon_path\s*=\s*"([^"]*)"'),
        "buff_type": buff_type,
        "duration": float(pick(r"duration\s*=\s*([-\d.]+)", "0")),
        "max_stacks": int(pick(r"max_stacks\s*=\s*(\d+)", "1")),
        "stack_behavior": stack_behavior,
        "is_dispellable": pick(r"is_dispellable\s*=\s*(true|false)", "true").lower() == "true",
        "show_float_text": pick(r"show_float_text\s*=\s*(true|false)", "true").lower() == "true",
        "float_text_content": pick(r'float_text_content\s*=\s*"([^"]*)"'),
        "float_text_animation": pick(r'float_text_animation\s*=\s*"([^"]*)"'),
        "float_text_color": _pick_color_expr(text),
        "vfx_scene": pick(r'vfx_scene\s*=\s*"([^"]*)"'),
        "vfx_offset_x": float(pick(r"vfx_offset_x\s*=\s*([-\d.]+)", "0")),
        "vfx_offset_y": float(pick(r"vfx_offset_y\s*=\s*([-\d.]+)", "0")),
        "vfx_scale_x": float(pick(r"vfx_scale_x\s*=\s*([-\d.]+)", "1")),
        "vfx_scale_y": float(pick(r"vfx_scale_y\s*=\s*([-\d.]+)", "1")),
        "sfx_apply": pick(r'sfx_apply\s*=\s*"([^"]*)"'),
        "sfx_remove": pick(r'sfx_remove\s*=\s*"([^"]*)"'),
    }
    for field in FIELD_KEYS:
        if re.search(rf"^\s*{re.escape(field)}\s*=", text, re.MULTILINE):
            present_fields.add(field)

    # 兼容写法1：vfx_offset = Vector2(x, y)
    offset_vec_match = re.search(
        r"^\s*vfx_offset\s*=\s*Vector2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)\s*$",
        text,
        re.MULTILINE,
    )
    if offset_vec_match:
        result["vfx_offset_x"] = float(offset_vec_match.group(1))
        result["vfx_offset_y"] = float(offset_vec_match.group(2))
        present_fields.add("vfx_offset_x")
        present_fields.add("vfx_offset_y")

    # 兼容写法2：vfx_scale = Vector2(x, y)
    scale_vec_match = re.search(
        r"^\s*vfx_scale\s*=\s*Vector2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)\s*$",
        text,
        re.MULTILINE,
    )
    if scale_vec_match:
        result["vfx_scale_x"] = float(scale_vec_match.group(1))
        result["vfx_scale_y"] = float(scale_vec_match.group(2))
        present_fields.add("vfx_scale_x")
        present_fields.add("vfx_scale_y")

    result["__present_fields"] = present_fields
    return result


def load_excel_base(path: Path) -> dict[str, dict]:
    wb = load_workbook(path)
    ws = wb.active

    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}

    row_map: dict[str, dict] = {}
    for row in range(5, ws.max_row + 1):
        buff_id = ws.cell(row=row, column=col_map["buff_id"]).value
        if not buff_id:
            continue
        row_data: dict = {}
        for field in FIELD_KEYS:
            if field not in col_map:
                continue
            value = ws.cell(row=row, column=col_map[field]).value
            if field in {"duration", "vfx_offset_x", "vfx_offset_y", "vfx_scale_x", "vfx_scale_y"}:
                row_data[field] = float(value or 0.0)
            elif field in {"max_stacks"}:
                row_data[field] = int(value or 0)
            elif field in {"is_dispellable", "show_float_text"}:
                row_data[field] = bool(value)
            else:
                row_data[field] = str(value or "")
        row_map[str(buff_id)] = row_data
    return row_map


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "tables" / "buffs" / "buff_base.xlsx"
    tres_root = repo_root / "resources" / "stats" / "buffs"

    excel_rows = load_excel_base(excel_path)
    conflicts: list[str] = []

    for tres_file in tres_root.rglob("*.tres"):
        tres_data = parse_tres_buff(tres_file)
        if not tres_data:
            continue
        buff_id = tres_data["buff_id"]
        excel_data = excel_rows.get(buff_id)
        if not excel_data:
            continue

        for field in FIELD_KEYS:
            if field not in excel_data:
                continue
            present_fields = tres_data.get("__present_fields", set())
            if field not in present_fields:
                # Skip fields not explicitly stored in this .tres format.
                continue
            excel_val = excel_data[field]
            tres_val = tres_data[field]
            if field in {"duration", "vfx_offset_x", "vfx_offset_y", "vfx_scale_x", "vfx_scale_y"}:
                if abs(float(excel_val) - float(tres_val)) < 1e-6:
                    continue
            elif str(excel_val) == str(tres_val):
                continue
            conflicts.append(
                f"[CONFLICT] buff_id={buff_id} field={field} excel={excel_val} tres={tres_val} file={tres_file.as_posix()}"
            )

    if conflicts:
        print("[WARN] Excel/.tres mismatch detected. Excel takes precedence.")
        for line in conflicts:
            print(line)
    else:
        print("[INFO] no Excel/.tres conflicts")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
