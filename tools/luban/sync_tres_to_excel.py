from __future__ import annotations

import json
import re
from pathlib import Path

from openpyxl import load_workbook


def _print_excel_save_hints() -> None:
    print(
        "[HINT] 未开表格也可能失败：资源管理器「预览窗格」、WPS/Office 后台、OneDrive/网盘同步、杀毒实时扫描会锁 .xlsx；"
        "另请确认 buff 回写会连续保存 buff_base.xlsx 与 buff_effects.xlsx 两个文件。"
    )


BUFF_TYPE_INT_TO_NAME = {0: "BUFF", 1: "DEBUFF", 2: "HIDDEN"}
STACK_BEHAVIOR_INT_TO_NAME = {0: "REFRESH", 1: "EXTEND", 2: "STACK", 3: "INDEPENDENT", 4: "DENY"}
STAT_TYPE_INT_TO_NAME = {
    0: "MAX_HEALTH",
    1: "CURRENT_HEALTH",
    2: "MAX_ENERGY",
    3: "CURRENT_ENERGY",
    4: "MOVE_SPEED",
    5: "ATTACK_POWER",
    6: "ATTACK_SPEED",
    7: "DEFENSE",
    8: "CRIT_RATE",
    9: "CRIT_DAMAGE",
    10: "ENERGY_REGEN",
    11: "ABILITY_RANGE_BONUS",
    12: "HEALTH_REGEN",
}
MODIFIER_LAYER_INT_TO_NAME = {
    0: "FLAT_ADD",
    1: "PERCENT_ADD",
    2: "PERCENT_MULT",
    3: "FINAL_ADD",
}


def _safe_float(value, default: float = 0.0) -> float:
    try:
        if value is None or value == "":
            return default
        return float(value)
    except (TypeError, ValueError):
        return default


def _safe_int(value, default: int = 0) -> int:
    try:
        if value is None or value == "":
            return default
        return int(float(value))
    except (TypeError, ValueError):
        return default


def _parse_bool_text(text: str, default: bool) -> bool:
    t = str(text or "").strip().lower()
    if t == "true":
        return True
    if t == "false":
        return False
    return default


def _pick_color_expr(text: str) -> str:
    call_match = re.search(r"float_text_color\s*=\s*(Color\([^)]*\))", text, re.MULTILINE)
    if call_match:
        return call_match.group(1)
    str_match = re.search(r'float_text_color\s*=\s*"([^"]*)"', text, re.MULTILINE)
    if str_match:
        return str_match.group(1)
    return ""


def _parse_ext_resource_paths(text: str) -> dict[str, str]:
    result: dict[str, str] = {}
    for m in re.finditer(r'^\[ext_resource [^\]]* path="([^"]+)" id="([^"]+)"\]\s*$', text, re.MULTILINE):
        result[m.group(2)] = m.group(1)
    return result


def _parse_sub_resource_blocks(text: str) -> dict[str, str]:
    result: dict[str, str] = {}
    pattern = re.compile(
        r'^\[sub_resource type="Resource" id="([^"]+)"\]\s*\n(.*?)(?=^\[(?:sub_resource|resource|ext_resource)\b|\Z)',
        re.MULTILINE | re.DOTALL,
    )
    for m in pattern.finditer(text):
        result[m.group(1)] = m.group(2)
    return result


def _parse_resource_block(text: str) -> str:
    m = re.search(r"^\[resource\]\s*\n(.*)\Z", text, re.MULTILINE | re.DOTALL)
    return m.group(1) if m else ""


def _parse_effect_subresource_ids(resource_block: str) -> list[str]:
    line_match = re.search(r"^\s*effects\s*=.*$", resource_block, re.MULTILINE)
    if not line_match:
        return []
    line = line_match.group(0)
    return re.findall(r'SubResource\("([^"]+)"\)', line)


def _parse_bool_cell(value) -> bool:
    if isinstance(value, bool):
        return value
    text = str(value or "").strip().lower()
    return text in {"true", "1", "yes"}


def _read_existing_effect_rows(ws, col_map: dict[str, int]) -> dict[tuple[str, int, str], list[dict]]:
    existing: dict[tuple[str, int, str], list[dict]] = {}
    for row in range(5, ws.max_row + 1):
        buff_id = str(ws.cell(row=row, column=col_map["buff_id"]).value or "").strip()
        effect_type = str(ws.cell(row=row, column=col_map["effect_type"]).value or "").strip()
        if not buff_id or not effect_type:
            continue
        try:
            effect_order = int(float(ws.cell(row=row, column=col_map["effect_order"]).value or 0))
        except (TypeError, ValueError):
            continue
        if effect_order <= 0:
            continue
        item = {
            "buff_id": buff_id,
            "effect_order": effect_order,
            "effect_type": effect_type,
            "enabled": _parse_bool_cell(ws.cell(row=row, column=col_map["enabled"]).value),
            "param_key": str(ws.cell(row=row, column=col_map["param_key"]).value or "").strip(),
            "param_type": str(ws.cell(row=row, column=col_map["param_type"]).value or "").strip(),
            "param_value": str(ws.cell(row=row, column=col_map["param_value"]).value or ""),
        }
        existing.setdefault((buff_id, effect_order, effect_type), []).append(item)
    return existing


def _parse_stat_modifier_param(
    effect_block: str,
    sub_blocks: dict[str, str],
) -> list[dict]:
    modifiers_line = re.search(r'^\s*modifiers\s*=.*$', effect_block, re.MULTILINE)
    if not modifiers_line:
        return []
    modifier_ids = re.findall(r'SubResource\("([^"]+)"\)', modifiers_line.group(0))
    modifiers_payload: list[dict] = []
    for modifier_id in modifier_ids:
        block = sub_blocks.get(modifier_id, "")
        if not block:
            continue
        stat_type_raw = re.search(r"^\s*stat_type\s*=\s*(\d+)\s*$", block, re.MULTILINE)
        layer_raw = re.search(r"^\s*layer\s*=\s*(\d+)\s*$", block, re.MULTILINE)
        value_raw = re.search(r"^\s*value\s*=\s*([-\d.]+)\s*$", block, re.MULTILINE)
        if not stat_type_raw or not value_raw:
            continue
        stat_type_name = STAT_TYPE_INT_TO_NAME.get(int(stat_type_raw.group(1)), "MAX_HEALTH")
        layer_name = MODIFIER_LAYER_INT_TO_NAME.get(int(layer_raw.group(1)) if layer_raw else 0, "FLAT_ADD")
        modifiers_payload.append(
            {
                "stat_type": stat_type_name,
                "layer": layer_name,
                "value": float(value_raw.group(1)),
            }
        )
    if not modifiers_payload:
        return []
    return [
        {
            "param_key": "modifiers",
            "param_type": "json",
            "param_value": json.dumps(modifiers_payload, ensure_ascii=False),
        }
    ]


def _unescape_gd_string(text: str) -> str:
    # 与 _escape_gd_string 的最小对称处理。
    return text.replace('\\"', '"').replace("\\\\", "\\")


def _parse_param_value_expr(raw_value: str, ext_paths: dict[str, str]) -> tuple[str, str]:
    value = raw_value.strip()
    ext_ref = re.fullmatch(r'ExtResource\("([^"]+)"\)', value)
    if ext_ref:
        return "string", ext_paths.get(ext_ref.group(1), "")

    quoted = re.fullmatch(r'"([^"]*)"', value)
    if quoted:
        return "string", _unescape_gd_string(quoted.group(1))

    if value in {"true", "false"}:
        return "bool", value

    if re.fullmatch(r"-?\d+", value):
        return "int", value
    if re.fullmatch(r"-?(?:\d+\.\d*|\d*\.\d+)(?:[eE][+-]?\d+)?", value):
        return "float", value

    # Color(...) / Vector2(...) / 其它表达式统一按 string 回写，避免语义丢失。
    return "string", value


def _parse_generic_effect_params(effect_block: str, ext_paths: dict[str, str]) -> list[dict]:
    params: list[dict] = []
    for line in effect_block.splitlines():
        raw = line.strip()
        if raw == "" or raw.startswith("script = "):
            continue
        m = re.match(r"^([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+)$", raw)
        if not m:
            continue
        key = m.group(1)
        value_expr = m.group(2)
        param_type, param_value = _parse_param_value_expr(value_expr, ext_paths)
        params.append(
            {
                "param_key": key,
                "param_type": param_type,
                "param_value": param_value,
            }
        )
    return params


def _parse_effect_rows_from_tres(path: Path, buff_id: str) -> list[dict]:
    text = path.read_text(encoding="utf-8", errors="ignore")
    ext_paths = _parse_ext_resource_paths(text)
    sub_blocks = _parse_sub_resource_blocks(text)
    resource_block = _parse_resource_block(text)
    effect_ids = _parse_effect_subresource_ids(resource_block)
    rows: list[dict] = []
    for idx, effect_sub_id in enumerate(effect_ids, start=1):
        block = sub_blocks.get(effect_sub_id, "")
        if not block:
            continue
        script_ref = re.search(r'^\s*script\s*=\s*ExtResource\("([^"]+)"\)\s*$', block, re.MULTILINE)
        if not script_ref:
            continue
        script_path = ext_paths.get(script_ref.group(1), "")
        effect_type = Path(script_path).stem if script_path else ""
        if effect_type == "":
            continue
        parsed_params: list[dict] | None = None
        if effect_type == "stat_modifier_effect":
            parsed_params = _parse_stat_modifier_param(block, sub_blocks)
        else:
            parsed_params = _parse_generic_effect_params(block, ext_paths)
        rows.append(
            {
                "buff_id": buff_id,
                "effect_order": idx,
                "effect_type": effect_type,
                "enabled": True,
                # None 表示未知参数格式，回写时优先复用 Excel 现有行，避免误覆盖。
                "params": parsed_params,
            }
        )
    return rows


def _sync_effects_excel(effect_excel_path: Path, tres_root: Path) -> tuple[int, int]:
    wb = load_workbook(effect_excel_path)
    ws = wb.active
    headers = [ws.cell(row=1, column=col).value for col in range(2, ws.max_column + 1)]
    col_map = {str(name): idx + 2 for idx, name in enumerate(headers) if name}
    required = ["buff_id", "effect_order", "effect_type", "enabled", "param_key", "param_type", "param_value"]
    for key in required:
        if key not in col_map:
            raise RuntimeError(f"buff_effects.xlsx missing column: {key}")

    existing_map = _read_existing_effect_rows(ws, col_map)
    parsed_effect_entries: list[dict] = []
    for tres_file in sorted(tres_root.rglob("*.tres")):
        data = parse_tres_buff(tres_file)
        if not data:
            continue
        parsed_effect_entries.extend(_parse_effect_rows_from_tres(tres_file, data["buff_id"]))

    new_rows: list[dict] = []
    used_keys: set[tuple[str, int, str]] = set()
    for entry in parsed_effect_entries:
        key = (entry["buff_id"], int(entry["effect_order"]), entry["effect_type"])
        used_keys.add(key)
        params = entry["params"]
        if params is not None:
            if len(params) == 0:
                new_rows.append(
                    {
                        "buff_id": entry["buff_id"],
                        "effect_order": entry["effect_order"],
                        "effect_type": entry["effect_type"],
                        "enabled": entry["enabled"],
                        "param_key": "",
                        "param_type": "",
                        "param_value": "",
                    }
                )
            else:
                for param in params:
                    new_rows.append(
                        {
                            "buff_id": entry["buff_id"],
                            "effect_order": entry["effect_order"],
                            "effect_type": entry["effect_type"],
                            "enabled": entry["enabled"],
                            "param_key": str(param.get("param_key", "")),
                            "param_type": str(param.get("param_type", "")),
                            "param_value": str(param.get("param_value", "")),
                        }
                    )
        else:
            # 未实现解析的效果类型：优先保留 Excel 中已有参数行，避免数据被清空。
            old_rows = existing_map.get(key, [])
            if old_rows:
                new_rows.extend(old_rows)
            else:
                new_rows.append(
                    {
                        "buff_id": entry["buff_id"],
                        "effect_order": entry["effect_order"],
                        "effect_type": entry["effect_type"],
                        "enabled": entry["enabled"],
                        "param_key": "",
                        "param_type": "",
                        "param_value": "",
                    }
                )

    # 追加 Excel 中未出现在当前 .tres 的历史行，避免误删。
    for key, old_rows in existing_map.items():
        if key in used_keys:
            continue
        new_rows.extend(old_rows)

    # 清空旧数据区
    for row in range(5, ws.max_row + 1):
        for key in required:
            ws.cell(row=row, column=col_map[key], value=None)

    # 写入新数据
    out_row = 5
    for item in new_rows:
        ws.cell(row=out_row, column=col_map["buff_id"], value=item["buff_id"])
        ws.cell(row=out_row, column=col_map["effect_order"], value=int(item["effect_order"]))
        ws.cell(row=out_row, column=col_map["effect_type"], value=item["effect_type"])
        ws.cell(row=out_row, column=col_map["enabled"], value=bool(item["enabled"]))
        ws.cell(row=out_row, column=col_map["param_key"], value=item["param_key"])
        ws.cell(row=out_row, column=col_map["param_type"], value=item["param_type"])
        ws.cell(row=out_row, column=col_map["param_value"], value=item["param_value"])
        out_row += 1

    wb.save(effect_excel_path)
    return len(parsed_effect_entries), len(new_rows)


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

    stack_behavior_raw = pick(r"stack_behavior\s*=\s*(\d+)", "0")
    try:
        stack_behavior = STACK_BEHAVIOR_INT_TO_NAME.get(int(stack_behavior_raw), "REFRESH")
    except ValueError:
        stack_behavior = "REFRESH"

    # 优先解析新格式 Vector2；若没有则回退旧字段 vfx_offset_x/y, vfx_scale_x/y。
    offset_vec = re.search(r"vfx_offset\s*=\s*Vector2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", text, re.MULTILINE)
    scale_vec = re.search(r"vfx_scale\s*=\s*Vector2\(\s*([-\d.]+)\s*,\s*([-\d.]+)\s*\)", text, re.MULTILINE)
    if offset_vec:
        vfx_offset_x = float(offset_vec.group(1))
        vfx_offset_y = float(offset_vec.group(2))
    else:
        vfx_offset_x = float(pick(r"vfx_offset_x\s*=\s*([-\d.]+)", "0"))
        vfx_offset_y = float(pick(r"vfx_offset_y\s*=\s*([-\d.]+)", "0"))
    if scale_vec:
        vfx_scale_x = float(scale_vec.group(1))
        vfx_scale_y = float(scale_vec.group(2))
    else:
        vfx_scale_x = float(pick(r"vfx_scale_x\s*=\s*([-\d.]+)", "1"))
        vfx_scale_y = float(pick(r"vfx_scale_y\s*=\s*([-\d.]+)", "1"))

    return {
        "buff_id": buff_id,
        "buff_name": pick(r'buff_name\s*=\s*"([^"]*)"'),
        "description": pick(r'description\s*=\s*"([^"]*)"'),
        "icon_path": pick(r'icon_path\s*=\s*"([^"]*)"'),
        "buff_type": buff_type,
        "duration": float(pick(r"duration\s*=\s*([-\d.]+)", "0")),
        "max_stacks": int(pick(r"max_stacks\s*=\s*(\d+)", "1")),
        "stack_behavior": stack_behavior,
        "is_dispellable": _parse_bool_text(pick(r"is_dispellable\s*=\s*(true|false)", "true"), True),
        "show_float_text": _parse_bool_text(pick(r"show_float_text\s*=\s*(true|false)", "true"), True),
        "float_text_content": pick(r'float_text_content\s*=\s*"([^"]*)"'),
        "float_text_animation": pick(r'float_text_animation\s*=\s*"([^"]*)"'),
        "float_text_color": _pick_color_expr(text),
        "vfx_scene": (
            pick(r'vfx_scene\s*=\s*"([^"]*)"')
            or pick(r'vfx_scene_path\s*=\s*"([^"]*)"')
        ),
        "vfx_offset_x": vfx_offset_x,
        "vfx_offset_y": vfx_offset_y,
        "vfx_scale_x": vfx_scale_x,
        "vfx_scale_y": vfx_scale_y,
        "sfx_apply": pick(r'sfx_apply\s*=\s*"([^"]*)"'),
        "sfx_remove": pick(r'sfx_remove\s*=\s*"([^"]*)"'),
    }


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    excel_path = repo_root / "tables" / "buffs" / "buff_base.xlsx"
    effect_excel_path = repo_root / "tables" / "buffs" / "buff_effects.xlsx"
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

        # 逐字段比较+回写（仅列存在时处理，兼容历史表头）。
        def _sync_str(field: str) -> None:
            if field not in col_map:
                return
            old_val = ws.cell(row=row, column=col_map[field]).value
            new_val = str(data.get(field, "") or "")
            if str(old_val or "") != new_val:
                changed_fields.append(field)
            ws.cell(row=row, column=col_map[field], value=new_val)

        def _sync_float(field: str, default_value: float = 0.0) -> None:
            if field not in col_map:
                return
            old_val = ws.cell(row=row, column=col_map[field]).value
            old_float = _safe_float(old_val, default_value)
            new_float = float(data.get(field, default_value))
            if abs(old_float - new_float) > 1e-6:
                changed_fields.append(field)
            ws.cell(row=row, column=col_map[field], value=new_float)

        def _sync_int(field: str, default_value: int = 0) -> None:
            if field not in col_map:
                return
            old_val = ws.cell(row=row, column=col_map[field]).value
            old_int = _safe_int(old_val, default_value)
            new_int = int(data.get(field, default_value))
            if old_int != new_int:
                changed_fields.append(field)
            ws.cell(row=row, column=col_map[field], value=new_int)

        def _sync_bool(field: str, default_value: bool = False) -> None:
            if field not in col_map:
                return
            old_val = ws.cell(row=row, column=col_map[field]).value
            old_bool = bool(old_val) if old_val is not None else default_value
            new_bool = bool(data.get(field, default_value))
            if old_bool != new_bool:
                changed_fields.append(field)
            ws.cell(row=row, column=col_map[field], value=new_bool)

        _sync_str("buff_name")
        _sync_str("description")
        _sync_str("icon_path")
        _sync_str("buff_type")
        _sync_float("duration", 0.0)
        _sync_int("max_stacks", 1)
        _sync_str("stack_behavior")
        _sync_bool("is_dispellable", True)
        _sync_bool("show_float_text", True)
        _sync_str("float_text_content")
        _sync_str("float_text_animation")
        _sync_str("float_text_color")
        _sync_str("vfx_scene")
        _sync_float("vfx_offset_x", 0.0)
        _sync_float("vfx_offset_y", 0.0)
        _sync_float("vfx_scale_x", 1.0)
        _sync_float("vfx_scale_y", 1.0)
        _sync_str("sfx_apply")
        _sync_str("sfx_remove")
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
        print("[ERROR] 无法写入（多为占用或只读）:")
        print(f"        {excel_path.as_posix()}")
        _print_excel_save_hints()
        return 1
    except OSError as exc:
        print("[ERROR] 保存失败:")
        print(f"        {excel_path.as_posix()}")
        print(f"        {exc}")
        return 1

    try:
        parsed_effect_count, effect_row_count = _sync_effects_excel(effect_excel_path, tres_root)
    except PermissionError:
        print("[ERROR] 无法写入（多为占用或只读）:")
        print(f"        {effect_excel_path.as_posix()}")
        _print_excel_save_hints()
        return 1
    except OSError as exc:
        print("[ERROR] 保存失败:")
        print(f"        {effect_excel_path.as_posix()}")
        print(f"        {exc}")
        return 1
    print("[INFO] .tres -> Excel detailed sync result:")
    for line in detail_lines:
        print(line)
    print(
        "[DONE] synced buffs from .tres to excel: "
        f"total={synced}, changed={changed_rows}, unchanged={unchanged_rows}, appended={appended}"
    )
    print(
        "[DONE] synced buff effects from .tres to excel: "
        f"parsed_effects={parsed_effect_count}, written_rows={effect_row_count}"
    )
    return 0


if __name__ == "__main__":
    try:
        raise SystemExit(main())
    except Exception as exc:
        import traceback

        print("[ERROR] Unhandled exception during sync.")
        print(f"        {exc}")
        traceback.print_exc()
        raise SystemExit(1)
