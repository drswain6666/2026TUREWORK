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


BUFF_TYPE_SET = {"BUFF", "DEBUFF", "HIDDEN"}
STACK_BEHAVIOR_SET = {"REFRESH", "EXTEND", "STACK", "INDEPENDENT", "DENY"}

REQUIRED_BASE_COLUMNS = [
    "buff_id",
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
]

REQUIRED_EFFECT_COLUMNS = [
    "buff_id",
    "effect_order",
    "effect_type",
    "enabled",
    "param_key",
    "param_type",
    "param_value",
]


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


def _parse_bool(value: Any) -> bool:
    if isinstance(value, bool):
        return value
    text = _as_str(value).lower()
    if text in {"true", "1", "yes"}:
        return True
    if text in {"false", "0", "no"}:
        return False
    raise ValueError(f"invalid bool value: {value}")


def _parse_int(value: Any) -> int:
    if isinstance(value, int):
        return value
    text = _as_str(value)
    if text == "":
        raise ValueError("cannot be empty")
    return int(float(text))


def _parse_float(value: Any) -> float:
    if isinstance(value, (int, float)):
        return float(value)
    text = _as_str(value)
    if text == "":
        raise ValueError("cannot be empty")
    return float(text)


def _err(errors: list[str], table_name: str, row: int, field: str, message: str) -> None:
    errors.append(f"[ERROR] {table_name} row={row} field=[{field}] {message}")


def validate_base(base_path: Path) -> tuple[set[str], list[str]]:
    wb = load_workbook(base_path)
    ws = wb.active
    cols = _header_map(ws)

    errors: list[str] = []
    for key in REQUIRED_BASE_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] buff_base.xlsx missing column: {key}")

    if errors:
        return set(), errors

    seen_ids: set[str] = set()
    buff_ids: set[str] = set()

    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue

        buff_id = _as_str(ws.cell(row=row, column=cols["buff_id"]).value)
        if buff_id == "":
            _err(errors, "buff_base.xlsx", row, "buff_id", "cannot be empty")
            continue
        if not buff_id.isdigit():
            _err(errors, "buff_base.xlsx", row, "buff_id", "must be numeric string")
        if buff_id in seen_ids:
            _err(errors, "buff_base.xlsx", row, "buff_id", f"duplicate id: {buff_id}")
        seen_ids.add(buff_id)
        buff_ids.add(buff_id)

        buff_type = _as_str(ws.cell(row=row, column=cols["buff_type"]).value)
        if buff_type not in BUFF_TYPE_SET:
            _err(errors, "buff_base.xlsx", row, "buff_type", f"invalid enum: {buff_type}")

        stack_behavior = _as_str(ws.cell(row=row, column=cols["stack_behavior"]).value)
        if stack_behavior not in STACK_BEHAVIOR_SET:
            _err(errors, "buff_base.xlsx", row, "stack_behavior", f"invalid enum: {stack_behavior}")

        icon_path = _as_str(ws.cell(row=row, column=cols["icon_path"]).value)
        for msg in validate_res_icon_path(icon_path, allow_empty=True, field_label="icon_path"):
            _err(errors, "buff_base.xlsx", row, "icon_path", msg)

        try:
            duration = _parse_float(ws.cell(row=row, column=cols["duration"]).value)
            if duration < -1:
                _err(errors, "buff_base.xlsx", row, "duration", "must be >= -1")
        except Exception as exc:
            _err(errors, "buff_base.xlsx", row, "duration", str(exc))

        try:
            max_stacks = _parse_int(ws.cell(row=row, column=cols["max_stacks"]).value)
            if max_stacks < 1:
                _err(errors, "buff_base.xlsx", row, "max_stacks", "must be >= 1")
        except Exception as exc:
            _err(errors, "buff_base.xlsx", row, "max_stacks", str(exc))

        for bool_field in ("is_dispellable", "show_float_text"):
            try:
                _parse_bool(ws.cell(row=row, column=cols[bool_field]).value)
            except Exception as exc:
                _err(errors, "buff_base.xlsx", row, bool_field, str(exc))

    return buff_ids, errors


def validate_effects(effects_path: Path, base_buff_ids: set[str]) -> list[str]:
    wb = load_workbook(effects_path)
    ws = wb.active
    cols = _header_map(ws)
    errors: list[str] = []

    for key in REQUIRED_EFFECT_COLUMNS:
        if key not in cols:
            errors.append(f"[ERROR] buff_effects.xlsx missing column: {key}")
    if errors:
        return errors

    effect_index: dict[tuple[str, int, str], dict[str, Any]] = {}
    order_set_by_buff: dict[str, set[int]] = {}

    for row in range(5, ws.max_row + 1):
        if _is_empty_row(ws, row, cols):
            continue

        buff_id = _as_str(ws.cell(row=row, column=cols["buff_id"]).value)
        effect_type = _as_str(ws.cell(row=row, column=cols["effect_type"]).value)
        param_key = _as_str(ws.cell(row=row, column=cols["param_key"]).value)
        param_type = _as_str(ws.cell(row=row, column=cols["param_type"]).value)
        param_value = _as_str(ws.cell(row=row, column=cols["param_value"]).value)

        if buff_id == "":
            _err(errors, "buff_effects.xlsx", row, "buff_id", "cannot be empty")
            continue
        if buff_id not in base_buff_ids:
            _err(errors, "buff_effects.xlsx", row, "buff_id", f"not found in buff_base.xlsx: {buff_id}")
        if effect_type == "":
            _err(errors, "buff_effects.xlsx", row, "effect_type", "cannot be empty")

        try:
            effect_order = _parse_int(ws.cell(row=row, column=cols["effect_order"]).value)
            if effect_order < 1:
                _err(errors, "buff_effects.xlsx", row, "effect_order", "must be >= 1")
                continue
        except Exception as exc:
            _err(errors, "buff_effects.xlsx", row, "effect_order", str(exc))
            continue

        try:
            enabled = _parse_bool(ws.cell(row=row, column=cols["enabled"]).value)
        except Exception as exc:
            _err(errors, "buff_effects.xlsx", row, "enabled", str(exc))
            enabled = True

        if param_key == "" and (param_type != "" or param_value != ""):
            _err(errors, "buff_effects.xlsx", row, "param_key", "if empty, param_type/param_value must be empty")
        if param_key != "" and param_type == "":
            _err(errors, "buff_effects.xlsx", row, "param_type", "cannot be empty when param_key is set")
        if param_type == "json" and param_value != "":
            try:
                json.loads(param_value)
            except Exception as exc:
                _err(errors, "buff_effects.xlsx", row, "param_value", f"json parse failed: {exc}")

        key = (buff_id, effect_order, effect_type)
        order_set_by_buff.setdefault(buff_id, set()).add(effect_order)
        item = effect_index.setdefault(key, {"enabled": enabled, "param_keys": {}})

        if item["enabled"] != enabled:
            _err(errors, "buff_effects.xlsx", row, "enabled", "inconsistent enabled within same effect")

        if param_key:
            first_row = item["param_keys"].get(param_key)
            if first_row is not None:
                _err(
                    errors,
                    "buff_effects.xlsx",
                    row,
                    "param_key",
                    f"duplicate param_key={param_key} within same effect (first at row {first_row})",
                )
            else:
                item["param_keys"][param_key] = row

    for buff_id, orders in order_set_by_buff.items():
        if not orders:
            continue
        max_order = max(orders)
        missing = [str(i) for i in range(1, max_order + 1) if i not in orders]
        if missing:
            errors.append(
                f"[ERROR] buff_effects.xlsx buff_id={buff_id} effect_order has gaps, missing: {','.join(missing)}"
            )

    return errors


def main() -> int:
    repo_root = Path(__file__).resolve().parents[2]
    base_path = repo_root / "tables" / "buffs" / "buff_base.xlsx"
    effects_path = repo_root / "tables" / "buffs" / "buff_effects.xlsx"

    if not base_path.exists():
        print(f"[ERROR] missing file: {base_path.as_posix()}")
        return 1
    if not effects_path.exists():
        print(f"[ERROR] missing file: {effects_path.as_posix()}")
        return 1

    base_buff_ids, base_errors = validate_base(base_path)
    effect_errors = validate_effects(effects_path, base_buff_ids)
    all_errors = [*base_errors, *effect_errors]

    if all_errors:
        print("[ERROR] Excel precheck failed. Please fix following issues:")
        for msg in all_errors:
            print(msg)
        return 1

    print("[INFO] Excel precheck passed: buff_base.xlsx / buff_effects.xlsx")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
